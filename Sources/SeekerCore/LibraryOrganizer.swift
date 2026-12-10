import Foundation

/// Custom user folder / collection for organizing ebooks in the Library.
public struct BookFolder: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public var name: String
    public let dateCreated: Date

    public init(id: String = UUID().uuidString, name: String, dateCreated: Date = Date()) {
        self.id = id
        self.name = name
        self.dateCreated = dateCreated
    }
}

public enum LibrarySortOrder: String, CaseIterable, Identifiable, Sendable {
    case recent = "Recent"
    case author = "Author"
    case title = "Title"
    case progress = "Progress"
    case dateAdded = "Date Added"

    public var id: String { rawValue }

    /// Natural default sort direction when switching to this sort order.
    public var defaultAscending: Bool {
        switch self {
        case .author, .title: return true
        case .recent, .progress, .dateAdded: return false
        }
    }
}

/// Pure-Swift organizer for Library sorting, smart author/title keys, folder CRUD, and persistence.
public enum LibraryOrganizer {
    /// Smart author sort key: sorts by last name for "First Last" names, respects "Last, First",
    /// and pushes missing / "Unknown Author" entries to the end.
    public static func authorSortKey(for rawAuthor: String) -> String {
        let trimmed = rawAuthor.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed.caseInsensitiveCompare("Unknown Author") == .orderedSame {
            return "\u{FFFF}"
        }
        if let comma = trimmed.firstIndex(of: ",") {
            let last = trimmed[..<comma].trimmingCharacters(in: .whitespaces)
            let first = trimmed[trimmed.index(after: comma)...].trimmingCharacters(in: .whitespaces)
            return "\(last.lowercased()), \(first.lowercased())"
        }
        let parts = trimmed.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        guard parts.count >= 2, let last = parts.last else {
            return trimmed.lowercased()
        }
        let rest = parts.dropLast().joined(separator: " ")
        return "\(last.lowercased()), \(rest.lowercased())"
    }

    /// Smart title sort key: strips leading English articles ("The ", "A ", "An ").
    public static func titleSortKey(for rawTitle: String) -> String {
        let trimmed = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = trimmed.lowercased()
        for prefix in ["the ", "an ", "a "] {
            if lower.hasPrefix(prefix) && trimmed.count > prefix.count {
                return String(lower.dropFirst(prefix.count))
            }
        }
        return lower
    }

    public static func sort(
        _ books: [BookRecord],
        by order: LibrarySortOrder,
        ascending: Bool
    ) -> [BookRecord] {
        books.sorted { lhs, rhs in
            let primary: ComparisonResult
            switch order {
            case .recent:
                let lDate = lhs.lastOpened ?? lhs.dateAdded
                let rDate = rhs.lastOpened ?? rhs.dateAdded
                primary = compareValues(lDate, rDate)
            case .author:
                let lKey = authorSortKey(for: lhs.author)
                let rKey = authorSortKey(for: rhs.author)
                primary = lKey.localizedStandardCompare(rKey)
            case .title:
                let lKey = titleSortKey(for: lhs.title)
                let rKey = titleSortKey(for: rhs.title)
                primary = lKey.localizedStandardCompare(rKey)
            case .progress:
                primary = compareValues(lhs.progressPercent, rhs.progressPercent)
            case .dateAdded:
                primary = compareValues(lhs.dateAdded, rhs.dateAdded)
            }

            if primary != .orderedSame {
                return ascending ? (primary == .orderedAscending) : (primary == .orderedDescending)
            }

            // Deterministic tie-breaker: smart title A–Z
            let tie = titleSortKey(for: lhs.title).localizedStandardCompare(titleSortKey(for: rhs.title))
            if tie != .orderedSame { return tie == .orderedAscending }
            return lhs.id < rhs.id
        }
    }

    public static func filter(
        _ books: [BookRecord],
        folderID: String?,
        searchQuery: String = ""
    ) -> [BookRecord] {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return books.filter { book in
            if let folderID, book.folderID != folderID {
                return false
            }
            if !q.isEmpty {
                return book.title.lowercased().contains(q) || book.author.lowercased().contains(q)
            }
            return true
        }
    }

    // MARK: - Folder Operations

    @discardableResult
    public static func createFolder(named rawName: String, in folders: inout [BookFolder]) -> BookFolder? {
        let cleaned = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return nil }
        if let existing = folders.first(where: { $0.name.caseInsensitiveCompare(cleaned) == .orderedSame }) {
            return existing
        }
        let folder = BookFolder(name: cleaned)
        folders.append(folder)
        folders.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        return folder
    }

    @discardableResult
    public static func renameFolder(id: String, to rawName: String, in folders: inout [BookFolder]) -> Bool {
        let cleaned = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty, let idx = folders.firstIndex(where: { $0.id == id }) else { return false }
        folders[idx].name = cleaned
        folders.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        return true
    }

    public static func deleteFolder(
        id: String,
        from folders: inout [BookFolder],
        clearingBooks books: inout [BookRecord]
    ) {
        folders.removeAll { $0.id == id }
        for i in books.indices where books[i].folderID == id {
            books[i].folderID = nil
        }
    }

    public static func assignBook(
        id bookID: String,
        toFolderID folderID: String?,
        in books: inout [BookRecord]
    ) {
        guard let idx = books.firstIndex(where: { $0.id == bookID }) else { return }
        books[idx].folderID = folderID
    }

    // MARK: - Folder Persistence

    public static func loadFolders(from url: URL, fileManager: FileManager = .default) -> [BookFolder] {
        guard fileManager.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([BookFolder].self, from: data) else {
            return []
        }
        return decoded.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    public static func saveFolders(_ folders: [BookFolder], to url: URL) throws {
        let dir = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(folders)
        try data.write(to: url, options: .atomic)
    }

    private static func compareValues<T: Comparable>(_ lhs: T, _ rhs: T) -> ComparisonResult {
        if lhs < rhs { return .orderedAscending }
        if lhs > rhs { return .orderedDescending }
        return .orderedSame
    }
}
