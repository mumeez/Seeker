import Foundation
import AppKit
import PDFKit
import ImageIO
import UniformTypeIdentifiers

// MARK: - EPUB / PDF Data Models

public struct BookBookmark: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let chapterIndex: Int
    public let pageIndex: Int
    public let chapterTitle: String
    public let snippet: String
    public let dateCreated: Date

    public init(
        id: String,
        chapterIndex: Int,
        pageIndex: Int,
        chapterTitle: String,
        snippet: String,
        dateCreated: Date
    ) {
        self.id = id
        self.chapterIndex = chapterIndex
        self.pageIndex = pageIndex
        self.chapterTitle = chapterTitle
        self.snippet = snippet
        self.dateCreated = dateCreated
    }
}

public struct BookHighlight: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let chapterIndex: Int
    public let pageIndex: Int
    public let chapterTitle: String
    public let quote: String
    public var note: String
    public let dateCreated: Date

    public init(
        id: String,
        chapterIndex: Int,
        pageIndex: Int,
        chapterTitle: String,
        quote: String,
        note: String,
        dateCreated: Date
    ) {
        self.id = id
        self.chapterIndex = chapterIndex
        self.pageIndex = pageIndex
        self.chapterTitle = chapterTitle
        self.quote = quote
        self.note = note
        self.dateCreated = dateCreated
    }
}

public struct BookSearchResult: Identifiable, Hashable, Sendable {
    public let id: String
    public let chapterIndex: Int
    public let pageIndex: Int
    public let chapterTitle: String
    public let snippet: String

    public init(
        id: String,
        chapterIndex: Int,
        pageIndex: Int,
        chapterTitle: String,
        snippet: String
    ) {
        self.id = id
        self.chapterIndex = chapterIndex
        self.pageIndex = pageIndex
        self.chapterTitle = chapterTitle
        self.snippet = snippet
    }
}

public struct BookRecord: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public var title: String
    public var author: String
    public var epubFileName: String
    public var externalFilePath: String?
    public var sourceFilePath: String?
    public var coverFileName: String?
    public var dateAdded: Date
    public var lastOpened: Date?
    public var currentChapterIndex: Int
    public var currentPageIndex: Int
    public var totalChapters: Int
    public var scrollFraction: Double
    public var bookmarks: [BookBookmark]
    public var highlights: [BookHighlight]
    public var folderID: String?

    public init(
        id: String,
        title: String,
        author: String,
        epubFileName: String,
        externalFilePath: String? = nil,
        coverFileName: String?,
        dateAdded: Date,
        lastOpened: Date?,
        currentChapterIndex: Int,
        currentPageIndex: Int = 0,
        totalChapters: Int,
        scrollFraction: Double,
        bookmarks: [BookBookmark] = [],
        highlights: [BookHighlight] = [],
        sourceFilePath: String? = nil,
        folderID: String? = nil
    ) {
        self.id = id
        self.title = title
        self.author = author
        self.epubFileName = epubFileName
        self.externalFilePath = externalFilePath
        self.sourceFilePath = sourceFilePath
        self.coverFileName = coverFileName
        self.dateAdded = dateAdded
        self.lastOpened = lastOpened
        self.currentChapterIndex = currentChapterIndex
        self.currentPageIndex = currentPageIndex
        self.totalChapters = totalChapters
        self.scrollFraction = scrollFraction
        self.bookmarks = bookmarks
        self.highlights = highlights
        self.folderID = folderID
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        author = try c.decode(String.self, forKey: .author)
        epubFileName = try c.decode(String.self, forKey: .epubFileName)
        externalFilePath = try c.decodeIfPresent(String.self, forKey: .externalFilePath)
        sourceFilePath = try c.decodeIfPresent(String.self, forKey: .sourceFilePath)
        coverFileName = try c.decodeIfPresent(String.self, forKey: .coverFileName)
        dateAdded = try c.decode(Date.self, forKey: .dateAdded)
        lastOpened = try c.decodeIfPresent(Date.self, forKey: .lastOpened)
        currentChapterIndex = try c.decodeIfPresent(Int.self, forKey: .currentChapterIndex) ?? 0
        currentPageIndex = try c.decodeIfPresent(Int.self, forKey: .currentPageIndex) ?? 0
        totalChapters = try c.decodeIfPresent(Int.self, forKey: .totalChapters) ?? 1
        scrollFraction = try c.decodeIfPresent(Double.self, forKey: .scrollFraction) ?? 0.0
        bookmarks = try c.decodeIfPresent([BookBookmark].self, forKey: .bookmarks) ?? []
        highlights = try c.decodeIfPresent([BookHighlight].self, forKey: .highlights) ?? []
        folderID = try c.decodeIfPresent(String.self, forKey: .folderID)
    }

    public var progressPercent: Int {
        guard totalChapters > 0 else { return 0 }
        let raw = (Double(currentChapterIndex) + scrollFraction) / Double(totalChapters)
        return min(max(Int((raw * 100.0).rounded()), 0), 100)
    }

    public var fileExtension: String {
        if let extPath = externalFilePath, !extPath.isEmpty {
            let ext = URL(fileURLWithPath: extPath).pathExtension.lowercased()
            if !ext.isEmpty { return ext }
        }
        return URL(fileURLWithPath: epubFileName).pathExtension.lowercased()
    }
}

public struct EPUBChapter: Identifiable, Hashable, Sendable {
    public let id: String
    public let index: Int
    public let title: String
    public let href: String
    public let blocks: [EPUBBlock]

    public init(
        id: String,
        index: Int,
        title: String,
        href: String,
        blocks: [EPUBBlock]
    ) {
        self.id = id
        self.index = index
        self.title = title
        self.href = href
        self.blocks = blocks
    }
}

public struct EPUBInlineSpan: Hashable, Sendable {
    public let text: String
    public let isItalic: Bool
    public let isBold: Bool
    public let linkURL: String?

    public init(
        text: String,
        isItalic: Bool = false,
        isBold: Bool = false,
        linkURL: String? = nil
    ) {
        self.text = text
        self.isItalic = isItalic
        self.isBold = isBold
        self.linkURL = linkURL
    }
}

public enum EPUBBlock: Identifiable, Hashable, Sendable {
    case heading(id: String, level: Int, text: String, spans: [EPUBInlineSpan] = [])
    case paragraph(id: String, text: String, spans: [EPUBInlineSpan] = [])
    case quote(id: String, text: String, spans: [EPUBInlineSpan] = [])
    case divider(id: String)

    public var id: String {
        switch self {
        case .heading(let id, _, _, _): return id
        case .paragraph(let id, _, _): return id
        case .quote(let id, _, _): return id
        case .divider(let id): return id
        }
    }

    public var plainText: String {
        switch self {
        case .heading(_, _, let text, _),
             .paragraph(_, let text, _),
             .quote(_, let text, _):
            return text
        case .divider:
            return ""
        }
    }

    public var resolvedSpans: [EPUBInlineSpan] {
        switch self {
        case .heading(_, _, let text, let spans),
             .paragraph(_, let text, let spans),
             .quote(_, let text, let spans):
            if !spans.isEmpty { return spans }
            return text.isEmpty ? [] : [EPUBInlineSpan(text: text)]
        case .divider:
            return []
        }
    }
}

public struct ParsedEPUB: Sendable {
    public let title: String
    public let author: String
    public let coverImageData: Data?
    public let chapters: [EPUBChapter]

    public init(
        title: String,
        author: String,
        coverImageData: Data?,
        chapters: [EPUBChapter]
    ) {
        self.title = title
        self.author = author
        self.coverImageData = coverImageData
        self.chapters = chapters
    }
}

public struct BookMetadata: Sendable, Hashable {
    public let title: String
    public let author: String
    public let coverImageData: Data?
    public let totalChapters: Int

    public init(
        title: String,
        author: String,
        coverImageData: Data?,
        totalChapters: Int
    ) {
        self.title = title
        self.author = author
        self.coverImageData = coverImageData
        self.totalChapters = totalChapters
    }
}

// MARK: - Thread-Safe Cover Downsampling

enum CoverImageProcessor {
    static func downsample(_ data: Data, maxPixelSize: Int = 520) -> Data? {
        autoreleasepool {
            guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
                return data
            }
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
                kCGImageSourceShouldCacheImmediately: true
            ]
            guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
                return data
            }
            let outData = NSMutableData()
            guard let dest = CGImageDestinationCreateWithData(
                outData,
                UTType.jpeg.identifier as CFString,
                1,
                nil
            ) else {
                return data
            }
            CGImageDestinationAddImage(dest, cgImage, [
                kCGImageDestinationLossyCompressionQuality: 0.82
            ] as CFDictionary)
            guard CGImageDestinationFinalize(dest) else {
                return data
            }
            return outData as Data
        }
    }
}

// MARK: - Pure Swift EPUB 2 & 3 Parser

public enum EPUBParser {

    public static func safeChildURL(base: URL, relativePath: String) -> URL? {
        safeResolve(relativePath: relativePath, relativeTo: base, containedIn: base)
    }

    /// Returns true when `url` is an unzipped directory-package `.epub` bundle
    /// (a directory ending in `.epub` that contains a `META-INF/container.xml` file,
    /// as used by Apple Books).
    public static func isDirectoryPackageEPUB(at url: URL, fileManager: FileManager = .default) -> Bool {
        let resolved = url.standardizedFileURL.resolvingSymlinksInPath()
        let rawExt = url.pathExtension.lowercased()
        let resolvedExt = resolved.pathExtension.lowercased()
        guard rawExt == "epub" || resolvedExt == "epub" else {
            return false
        }
        var isDir: ObjCBool = false
        guard fileManager.fileExists(atPath: resolved.path, isDirectory: &isDir), isDir.boolValue else {
            return false
        }
        return directoryContainerXMLURL(in: resolved, fileManager: fileManager) != nil
    }

    private static func directoryContainerXMLURL(in root: URL, fileManager: FileManager = .default) -> URL? {
        guard let safeURL = safeChildURL(base: root, relativePath: "META-INF/container.xml") else {
            return nil
        }
        var isDir: ObjCBool = false
        guard fileManager.fileExists(atPath: safeURL.path, isDirectory: &isDir), !isDir.boolValue else {
            return nil
        }
        return safeURL
    }

    private static func safeResolve(relativePath: String, relativeTo anchor: URL, containedIn root: URL) -> URL? {
        let decoded = (relativePath.removingPercentEncoding ?? relativePath)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !decoded.isEmpty,
              !decoded.hasPrefix("/"),
              !decoded.contains("\0") else {
            return nil
        }

        let normalizedRoot = root.standardizedFileURL.resolvingSymlinksInPath()
        let normalizedAnchor = anchor.standardizedFileURL.resolvingSymlinksInPath()
        let candidate = normalizedAnchor.appendingPathComponent(decoded)
            .standardizedFileURL
            .resolvingSymlinksInPath()

        let rootPath = normalizedRoot.path
        let candidatePath = candidate.path
        guard candidatePath == rootPath || candidatePath.hasPrefix(rootPath + "/") else {
            return nil
        }
        return candidate
    }

    @discardableResult
    private static func validateArchiveEntries(epubURL: URL) throws -> [String] {
        let listProc = Process()
        listProc.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        listProc.arguments = ["-Z1", epubURL.path]
        let outPipe = Pipe()
        listProc.standardInput = FileHandle.nullDevice
        listProc.standardOutput = outPipe
        listProc.standardError = FileHandle.nullDevice
        try listProc.run()
        // Drain stdout to EOF before waitUntilExit() so the child cannot deadlock on full pipe buffers.
        let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
        listProc.waitUntilExit()

        guard listProc.terminationStatus == 0 || listProc.terminationStatus == 1 else {
            throw NSError(domain: "SeekerEPUB", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "Could not inspect EPUB archive."
            ])
        }

        let listing = String(data: outData, encoding: .utf8)
            ?? String(data: outData, encoding: .isoLatin1)
            ?? ""
        var entries: [String] = []
        for rawEntry in listing.components(separatedBy: .newlines) {
            let entry = rawEntry.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !entry.isEmpty else { continue }
            let normalized = entry.replacingOccurrences(of: "\\", with: "/")
            if normalized.hasPrefix("/") || normalized.split(separator: "/").contains("..") {
                throw NSError(domain: "SeekerEPUB", code: 3, userInfo: [
                    NSLocalizedDescriptionKey: "EPUB archive contains unsafe path entry: \(entry)"
                ])
            }
            entries.append(entry)
        }
        return entries
    }

    private static func escapeUnzipGlob(_ entry: String) -> String {
        var escaped = ""
        escaped.reserveCapacity(entry.count + 4)
        for ch in entry {
            switch ch {
            case "[", "]", "*", "?", "\\":
                escaped.append("\\")
                escaped.append(ch)
            default:
                escaped.append(ch)
            }
        }
        return escaped
    }

    private static func extractEntryData(epubURL: URL, entryPath: String) -> Data? {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        proc.arguments = ["-p", "-P", "", epubURL.path, escapeUnzipGlob(entryPath)]
        let outPipe = Pipe()
        proc.standardInput = FileHandle.nullDevice
        proc.standardOutput = outPipe
        proc.standardError = FileHandle.nullDevice
        do {
            try proc.run()
        } catch {
            return nil
        }
        let data = outPipe.fileHandleForReading.readDataToEndOfFile()
        proc.waitUntilExit()
        guard proc.terminationStatus == 0 || proc.terminationStatus == 1, !data.isEmpty else {
            return nil
        }
        return data
    }

    private static func resolveArchiveEntryPath(
        relativePath: String,
        relativeToDir dirPath: String,
        availableEntries: [String]
    ) -> String? {
        let trimmed = relativePath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains("\0") else { return nil }
        let decoded = trimmed.removingPercentEncoding ?? trimmed
        let normalizedRaw = decoded.replacingOccurrences(of: "\\", with: "/")
        guard !normalizedRaw.hasPrefix("/") else { return nil }

        var stack: [String] = dirPath.isEmpty
            ? []
            : dirPath.split(separator: "/").map(String.init)

        for comp in normalizedRaw.split(separator: "/").map(String.init) {
            if comp.isEmpty || comp == "." {
                continue
            } else if comp == ".." {
                guard !stack.isEmpty else { return nil }
                stack.removeLast()
            } else {
                stack.append(comp)
            }
        }
        guard !stack.isEmpty else { return nil }
        let joined = stack.joined(separator: "/")

        if availableEntries.contains(joined) {
            return joined
        }
        let lowerTarget = joined.lowercased()
        if let match = availableEntries.first(where: { $0.lowercased() == lowerTarget }) {
            return match
        }
        return nil
    }

    /// Lightweight metadata-only EPUB parser for fast library import.
    /// Reads only META-INF/container.xml, the OPF package document, and (if present) the cover image
    /// without extracting the entire archive or parsing XHTML chapters.
    /// Supports both standard zipped `.epub` archives and Apple Books unzipped directory-package `.epub` bundles.
    public static func parseMetadata(epubURL: URL) throws -> BookMetadata {
        try autoreleasepool {
            let resolved = epubURL.standardizedFileURL.resolvingSymlinksInPath()
            var isDir: ObjCBool = false
            if FileManager.default.fileExists(atPath: resolved.path, isDirectory: &isDir), isDir.boolValue {
                return try parseDirectoryMetadata(epubDir: resolved, originalURL: epubURL)
            }

            let entries = try validateArchiveEntries(epubURL: epubURL)

            // 1. Locate OPF via META-INF/container.xml or fallback to first .opf entry
            let opfEntryPath: String
            if let containerEntry = entries.first(where: { $0.lowercased() == "meta-inf/container.xml" }),
               let containerData = extractEntryData(epubURL: epubURL, entryPath: containerEntry),
               let parsedPath = ContainerXMLDelegate.parse(data: containerData),
               let resolvedOPF = resolveArchiveEntryPath(
                   relativePath: parsedPath,
                   relativeToDir: "",
                   availableEntries: entries
               ) {
                opfEntryPath = resolvedOPF
            } else if let fallbackOPF = entries.first(where: { $0.lowercased().hasSuffix(".opf") }) {
                opfEntryPath = fallbackOPF
            } else {
                throw NSError(domain: "SeekerEPUB", code: 2, userInfo: [
                    NSLocalizedDescriptionKey: "No OPF package document found inside EPUB."
                ])
            }

            guard let opfData = extractEntryData(epubURL: epubURL, entryPath: opfEntryPath) else {
                throw NSError(domain: "SeekerEPUB", code: 2, userInfo: [
                    NSLocalizedDescriptionKey: "Could not read OPF package document inside EPUB."
                ])
            }

            let opf = OPFParserDelegate.parse(data: opfData)
            let bookTitle = opf.title?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
                ?? epubURL.deletingPathExtension().lastPathComponent
            let bookAuthor = opf.author?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
                ?? "Unknown Author"

            let opfDir: String
            if let slashIdx = opfEntryPath.lastIndex(of: "/") {
                opfDir = String(opfEntryPath[..<slashIdx])
            } else {
                opfDir = ""
            }

            // 2. Extract only the cover image (if present) and downsample to thumbnail size
            var rawCoverData: Data? = nil
            if let coverHref = opf.coverHref,
               let coverEntry = resolveArchiveEntryPath(
                   relativePath: coverHref,
                   relativeToDir: opfDir,
                   availableEntries: entries
               ) {
                rawCoverData = extractEntryData(epubURL: epubURL, entryPath: coverEntry)
            }
            if rawCoverData == nil {
                for item in opf.manifest.values {
                    if item.mediaType.hasPrefix("image/"),
                       (item.id.lowercased().contains("cover") || item.href.lowercased().contains("cover")),
                       let coverEntry = resolveArchiveEntryPath(
                           relativePath: item.href,
                           relativeToDir: opfDir,
                           availableEntries: entries
                       ),
                       let data = extractEntryData(epubURL: epubURL, entryPath: coverEntry) {
                        rawCoverData = data
                        break
                    }
                }
            }

            let coverData = rawCoverData.flatMap { CoverImageProcessor.downsample($0) }
            let chapterCount = max(1, opf.spineIDRefs.count)

            return BookMetadata(
                title: bookTitle,
                author: bookAuthor,
                coverImageData: coverData,
                totalChapters: chapterCount
            )
        }
    }

    private static func parseDirectoryMetadata(epubDir: URL, originalURL: URL) throws -> BookMetadata {
        guard let containerURL = directoryContainerXMLURL(in: epubDir) else {
            throw NSError(domain: "SeekerEPUB", code: 2, userInfo: [
                NSLocalizedDescriptionKey: "Directory EPUB is missing META-INF/container.xml."
            ])
        }

        let opfRelativePath: String
        if let containerData = try? Data(contentsOf: containerURL),
           let parsedPath = ContainerXMLDelegate.parse(data: containerData) {
            opfRelativePath = parsedPath
        } else if let fallbackOPF = findFirstOPF(in: epubDir) {
            let normalizedRootPath = epubDir.standardizedFileURL.resolvingSymlinksInPath().path
            let normalizedOPFPath = fallbackOPF.standardizedFileURL.resolvingSymlinksInPath().path
            if normalizedOPFPath.hasPrefix(normalizedRootPath + "/") {
                opfRelativePath = String(normalizedOPFPath.dropFirst(normalizedRootPath.count + 1))
            } else {
                opfRelativePath = fallbackOPF.lastPathComponent
            }
        } else {
            throw NSError(domain: "SeekerEPUB", code: 2, userInfo: [
                NSLocalizedDescriptionKey: "No OPF package document found inside EPUB."
            ])
        }

        guard let opfURL = safeChildURL(base: epubDir, relativePath: opfRelativePath) else {
            throw NSError(domain: "SeekerEPUB", code: 3, userInfo: [
                NSLocalizedDescriptionKey: "Unsafe OPF path inside EPUB."
            ])
        }
        let opfDir = opfURL.deletingLastPathComponent()
        let opfData = try Data(contentsOf: opfURL)
        let opf = OPFParserDelegate.parse(data: opfData)

        let bookTitle = opf.title?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
            ?? originalURL.deletingPathExtension().lastPathComponent
        let bookAuthor = opf.author?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
            ?? "Unknown Author"

        var rawCoverData: Data? = nil
        if let coverHref = opf.coverHref,
           let url = safeResolve(relativePath: coverHref, relativeTo: opfDir, containedIn: epubDir) {
            rawCoverData = try? Data(contentsOf: url)
        }
        if rawCoverData == nil {
            for item in opf.manifest.values {
                if item.mediaType.hasPrefix("image/"),
                   (item.id.lowercased().contains("cover") || item.href.lowercased().contains("cover")),
                   let url = safeResolve(relativePath: item.href, relativeTo: opfDir, containedIn: epubDir),
                   let data = try? Data(contentsOf: url) {
                    rawCoverData = data
                    break
                }
            }
        }

        let coverData = rawCoverData.flatMap { CoverImageProcessor.downsample($0) }
        let chapterCount = max(1, opf.spineIDRefs.count)

        return BookMetadata(
            title: bookTitle,
            author: bookAuthor,
            coverImageData: coverData,
            totalChapters: chapterCount
        )
    }

    public static func parse(epubURL: URL) throws -> ParsedEPUB {
        let resolved = epubURL.standardizedFileURL.resolvingSymlinksInPath()
        var isDir: ObjCBool = false
        if FileManager.default.fileExists(atPath: resolved.path, isDirectory: &isDir), isDir.boolValue {
            return try parseExtractedDirectory(rootDir: resolved, originalURL: epubURL, requireContainerXML: true)
        }

        try validateArchiveEntries(epubURL: epubURL)

        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("seeker-epub-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        // Unzip using macOS built-in /usr/bin/unzip with nullDevice I/O and empty password so it never hangs.
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        proc.arguments = ["-q", "-o", "-P", "", epubURL.path, "-d", tempDir.path]
        proc.standardInput = FileHandle.nullDevice
        proc.standardOutput = FileHandle.nullDevice
        proc.standardError = FileHandle.nullDevice
        try proc.run()
        proc.waitUntilExit()

        guard proc.terminationStatus == 0 || proc.terminationStatus == 1 else {
            throw NSError(domain: "SeekerEPUB", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "Could not extract EPUB archive."
            ])
        }

        return try parseExtractedDirectory(rootDir: tempDir, originalURL: epubURL, requireContainerXML: false)
    }

    private static func parseExtractedDirectory(
        rootDir: URL,
        originalURL: URL,
        requireContainerXML: Bool
    ) throws -> ParsedEPUB {
        // 1. Locate OPF via META-INF/container.xml
        let containerURL = directoryContainerXMLURL(in: rootDir)
        if requireContainerXML && containerURL == nil {
            throw NSError(domain: "SeekerEPUB", code: 2, userInfo: [
                NSLocalizedDescriptionKey: "Directory EPUB is missing META-INF/container.xml."
            ])
        }

        let opfRelativePath: String
        if let containerURL,
           let containerData = try? Data(contentsOf: containerURL),
           let parsedPath = ContainerXMLDelegate.parse(data: containerData) {
            opfRelativePath = parsedPath
        } else if let fallbackOPF = findFirstOPF(in: rootDir) {
            let normalizedRootPath = rootDir.standardizedFileURL.resolvingSymlinksInPath().path
            let normalizedOPFPath = fallbackOPF.standardizedFileURL.resolvingSymlinksInPath().path
            if normalizedOPFPath.hasPrefix(normalizedRootPath + "/") {
                opfRelativePath = String(normalizedOPFPath.dropFirst(normalizedRootPath.count + 1))
            } else {
                opfRelativePath = fallbackOPF.lastPathComponent
            }
        } else {
            throw NSError(domain: "SeekerEPUB", code: 2, userInfo: [
                NSLocalizedDescriptionKey: "No OPF package document found inside EPUB."
            ])
        }

        guard let opfURL = safeChildURL(base: rootDir, relativePath: opfRelativePath) else {
            throw NSError(domain: "SeekerEPUB", code: 3, userInfo: [
                NSLocalizedDescriptionKey: "Unsafe OPF path inside EPUB."
            ])
        }
        let opfDir = opfURL.deletingLastPathComponent()
        let opfData = try Data(contentsOf: opfURL)
        let opf = OPFParserDelegate.parse(data: opfData)

        let bookTitle = opf.title?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
            ?? originalURL.deletingPathExtension().lastPathComponent
        let bookAuthor = opf.author?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
            ?? "Unknown Author"

        // 2. Resolve cover image
        var coverData: Data? = nil
        if let coverHref = opf.coverHref,
           let url = safeResolve(relativePath: coverHref, relativeTo: opfDir, containedIn: rootDir) {
            coverData = try? Data(contentsOf: url)
        }
        if coverData == nil {
            // Fallback: find any image manifest item with "cover" in id or href
            for item in opf.manifest.values {
                if item.mediaType.hasPrefix("image/"),
                   (item.id.lowercased().contains("cover") || item.href.lowercased().contains("cover")),
                   let url = safeResolve(relativePath: item.href, relativeTo: opfDir, containedIn: rootDir),
                   let d = try? Data(contentsOf: url) {
                    coverData = d
                    break
                }
            }
        }

        // 3. Parse Table of Contents titles (NCX or EPUB 3 Nav)
        var tocTitlesByHref: [String: String] = [:]
        if let ncxHref = opf.ncxHref,
           let url = safeResolve(relativePath: ncxHref, relativeTo: opfDir, containedIn: rootDir),
           let data = try? Data(contentsOf: url) {
            tocTitlesByHref = NCXParserDelegate.parse(data: data)
        }
        if tocTitlesByHref.isEmpty,
           let navHref = opf.navHref,
           let url = safeResolve(relativePath: navHref, relativeTo: opfDir, containedIn: rootDir),
           let html = try? String(contentsOf: url, encoding: .utf8) {
            tocTitlesByHref = parseNavLinks(html: html)
        }

        // 4. Parse spine chapters
        var chapters: [EPUBChapter] = []
        for (idx, itemID) in opf.spineIDRefs.enumerated() {
            guard let item = opf.manifest[itemID] else { continue }
            let lowerType = item.mediaType.lowercased()
            guard lowerType.contains("html") || lowerType.contains("xml") else { continue }

            let decodedHref = item.href.removingPercentEncoding ?? item.href
            guard let fileURL = safeResolve(relativePath: item.href, relativeTo: opfDir, containedIn: rootDir) else {
                continue
            }
            guard let rawHTML = (try? String(contentsOf: fileURL, encoding: .utf8))
                ?? (try? String(contentsOf: fileURL, encoding: .isoLatin1)) else {
                continue
            }

            let (extractedTitle, blocks) = extractBlocks(from: rawHTML, chapterIndex: idx)
            guard !blocks.isEmpty else { continue }

            let normalizedHref = normalizeHref(decodedHref)
            let chapterTitle = tocTitlesByHref[normalizedHref]
                ?? tocTitlesByHref[URL(fileURLWithPath: decodedHref).lastPathComponent]
                ?? extractedTitle
                ?? "Chapter \(chapters.count + 1)"

            chapters.append(EPUBChapter(
                id: "\(idx)-\(itemID)",
                index: chapters.count,
                title: chapterTitle,
                href: decodedHref,
                blocks: blocks
            ))
        }

        if chapters.isEmpty {
            chapters.append(EPUBChapter(
                id: "empty-0",
                index: 0,
                title: bookTitle,
                href: "",
                blocks: [.paragraph(id: "empty-p", text: "This book did not contain readable XHTML text chapters (it may be DRM-protected or image-only).")]
            ))
        }

        return ParsedEPUB(
            title: bookTitle,
            author: bookAuthor,
            coverImageData: coverData,
            chapters: chapters
        )
    }

    private static func findFirstOPF(in dir: URL) -> URL? {
        guard let enumerator = FileManager.default.enumerator(at: dir, includingPropertiesForKeys: nil) else { return nil }
        for case let url as URL in enumerator {
            if url.pathExtension.lowercased() == "opf" { return url }
        }
        return nil
    }

    private static func normalizeHref(_ href: String) -> String {
        let noFragment = href.components(separatedBy: "#").first ?? href
        return (noFragment.removingPercentEncoding ?? noFragment).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }

    private static func parseNavLinks(html: String) -> [String: String] {
        var result: [String: String] = [:]
        let pattern = #"<a[^>]*href\s*=\s*["']([^"']+)["'][^>]*>([\s\S]*?)</a>"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return result }
        let ns = html as NSString
        for match in regex.matches(in: html, range: NSRange(location: 0, length: ns.length)) {
            let href = normalizeHref(ns.substring(with: match.range(at: 1)))
            let rawText = ns.substring(with: match.range(at: 2))
            let cleanText = cleanHTMLText(rawText)
            if !href.isEmpty && !cleanText.isEmpty && result[href] == nil {
                result[href] = cleanText
                let lastComp = URL(fileURLWithPath: href).lastPathComponent
                if result[lastComp] == nil { result[lastComp] = cleanText }
            }
        }
        return result
    }

    // MARK: - Clean XHTML -> E-Ink Typography Blocks

    public static func extractBlocks(from html: String, chapterIndex: Int = 0) -> (String?, [EPUBBlock]) {
        // Extract body if present
        var working = html
        if let bodyRange = working.range(of: #"<body[^>]*>([\s\S]*?)</body>"#, options: [.regularExpression, .caseInsensitive]) {
            working = String(working[bodyRange])
        }

        // Remove scripts, styles, svg, head
        for tag in ["script", "style", "head", "nav"] {
            working = working.replacingOccurrences(
                of: "<\(tag)[^>]*>[\\s\\S]*?</\(tag)>",
                with: "",
                options: [.regularExpression, .caseInsensitive]
            )
        }

        // Extract block-level elements in document order
        let blockPattern = #"<(h1|h2|h3|h4|p|blockquote|li|hr|div)(?:\s[^>]*)?>([\s\S]*?)</\1>|<hr\s*/?>"#
        guard let regex = try? NSRegularExpression(pattern: blockPattern, options: [.caseInsensitive]) else {
            let spans = parseInlineSpans(from: working)
            let fallback = spans.map(\.text).joined()
            return (nil, fallback.isEmpty ? [] : [.paragraph(id: "c\(chapterIndex)-0", text: fallback, spans: spans)])
        }

        let ns = working as NSString
        let matches = regex.matches(in: working, range: NSRange(location: 0, length: ns.length))
        var blocks: [EPUBBlock] = []
        var firstHeading: String? = nil

        for (i, match) in matches.enumerated() {
            let fullMatch = ns.substring(with: match.range)
            if fullMatch.lowercased().hasPrefix("<hr") {
                blocks.append(.divider(id: "c\(chapterIndex)-d\(i)"))
                continue
            }

            let tag = ns.substring(with: match.range(at: 1)).lowercased()
            let inner = ns.substring(with: match.range(at: 2))

            // Skip wrapper divs that contain nested block tags
            if tag == "div" && inner.range(of: #"<(p|h1|h2|h3|h4|div|blockquote)\b"#, options: [.regularExpression, .caseInsensitive]) != nil {
                continue
            }

            let spans = parseInlineSpans(from: inner)
            let text = spans.map(\.text).joined()
            guard !text.isEmpty else { continue }

            switch tag {
            case "h1":
                if firstHeading == nil { firstHeading = text }
                blocks.append(.heading(id: "c\(chapterIndex)-h\(i)", level: 1, text: text, spans: spans))
            case "h2":
                if firstHeading == nil { firstHeading = text }
                blocks.append(.heading(id: "c\(chapterIndex)-h\(i)", level: 2, text: text, spans: spans))
            case "h3", "h4":
                if firstHeading == nil { firstHeading = text }
                blocks.append(.heading(id: "c\(chapterIndex)-h\(i)", level: 3, text: text, spans: spans))
            case "blockquote":
                blocks.append(.quote(id: "c\(chapterIndex)-q\(i)", text: text, spans: spans))
            case "li":
                let bulletSpans = [EPUBInlineSpan(text: "• ")] + spans
                blocks.append(.paragraph(id: "c\(chapterIndex)-li\(i)", text: "• " + text, spans: bulletSpans))
            default:
                blocks.append(.paragraph(id: "c\(chapterIndex)-p\(i)", text: text, spans: spans))
            }
        }

        // Fallback if chapter used non-standard tags
        if blocks.isEmpty {
            let plain = cleanHTMLText(working)
            if !plain.isEmpty {
                let paras = plain.components(separatedBy: "\n\n").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
                for (i, p) in paras.enumerated() {
                    blocks.append(.paragraph(id: "c\(chapterIndex)-fp\(i)", text: p, spans: [EPUBInlineSpan(text: p)]))
                }
            }
        }

        return (firstHeading, blocks)
    }

    /// Parses inline HTML tags (`<em>`/`<i>`, `<strong>`/`<b>`, `<a href="...">`, `<br>`) into styled spans.
    public static func parseInlineSpans(from rawHTML: String) -> [EPUBInlineSpan] {
        guard let tagRegex = try? NSRegularExpression(pattern: #"<[^>]+>"#) else {
            let plain = cleanHTMLText(rawHTML)
            return plain.isEmpty ? [] : [EPUBInlineSpan(text: plain)]
        }

        let ns = rawHTML as NSString
        let matches = tagRegex.matches(in: rawHTML, range: NSRange(location: 0, length: ns.length))

        var rawSpans: [EPUBInlineSpan] = []
        var italicDepth = 0
        var boldDepth = 0
        var linkStack: [String?] = []
        var cursor = 0

        func appendRawText(_ slice: String) {
            guard !slice.isEmpty else { return }
            var decoded = decodeHTMLEntities(slice)
            decoded = decoded.replacingOccurrences(of: #"[ \t\r]+"#, with: " ", options: .regularExpression)
            decoded = decoded.replacingOccurrences(of: #"\n[ \t]+"#, with: "\n", options: .regularExpression)
            decoded = decoded.replacingOccurrences(of: #"[ \t]+\n"#, with: "\n", options: .regularExpression)
            decoded = decoded.replacingOccurrences(of: #"\n{2,}"#, with: "\n", options: .regularExpression)
            guard !decoded.isEmpty else { return }

            let activeLink = linkStack.last.flatMap { $0 }
            let span = EPUBInlineSpan(
                text: decoded,
                isItalic: italicDepth > 0,
                isBold: boldDepth > 0,
                linkURL: activeLink
            )
            if let last = rawSpans.last,
               last.isItalic == span.isItalic,
               last.isBold == span.isBold,
               last.linkURL == span.linkURL {
                var mergedText = last.text + span.text
                mergedText = mergedText.replacingOccurrences(of: #" {2,}"#, with: " ", options: .regularExpression)
                rawSpans[rawSpans.count - 1] = EPUBInlineSpan(
                    text: mergedText,
                    isItalic: last.isItalic,
                    isBold: last.isBold,
                    linkURL: last.linkURL
                )
            } else {
                // Avoid double space across adjacent differently-styled spans
                if let last = rawSpans.last, last.text.hasSuffix(" "), span.text.hasPrefix(" ") {
                    let trimmed = String(span.text.dropFirst())
                    if !trimmed.isEmpty {
                        rawSpans.append(EPUBInlineSpan(
                            text: trimmed,
                            isItalic: span.isItalic,
                            isBold: span.isBold,
                            linkURL: span.linkURL
                        ))
                    }
                } else {
                    rawSpans.append(span)
                }
            }
        }

        for match in matches {
            if match.range.location > cursor {
                let textRange = NSRange(location: cursor, length: match.range.location - cursor)
                appendRawText(ns.substring(with: textRange))
            }
            let tagText = ns.substring(with: match.range)
            cursor = match.range.location + match.range.length

            let inner = tagText
                .dropFirst()
                .dropLast()
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !inner.isEmpty, !inner.hasPrefix("!"), !inner.hasPrefix("?") else { continue }

            let isClosing = inner.hasPrefix("/")
            let isSelfClosing = inner.hasSuffix("/")
            let nameSource = isClosing ? String(inner.dropFirst()) : inner
            let tagName = nameSource
                .split(whereSeparator: { $0.isWhitespace || $0 == "/" })
                .first
                .map { String($0).lowercased() } ?? ""

            switch tagName {
            case "br":
                appendRawText("\n")
            case "em", "i":
                if isClosing {
                    italicDepth = max(0, italicDepth - 1)
                } else if !isSelfClosing {
                    italicDepth += 1
                }
            case "strong", "b":
                if isClosing {
                    boldDepth = max(0, boldDepth - 1)
                } else if !isSelfClosing {
                    boldDepth += 1
                }
            case "a":
                if isClosing {
                    if !linkStack.isEmpty { linkStack.removeLast() }
                } else if !isSelfClosing {
                    linkStack.append(extractHref(from: inner))
                }
            default:
                break
            }
        }

        if cursor < ns.length {
            let tailRange = NSRange(location: cursor, length: ns.length - cursor)
            appendRawText(ns.substring(with: tailRange))
        }

        // Trim leading whitespace from first span and trailing whitespace from last span
        while let first = rawSpans.first {
            let trimmed = first.text.replacingOccurrences(of: #"^\s+"#, with: "", options: .regularExpression)
            if trimmed.isEmpty {
                rawSpans.removeFirst()
            } else {
                rawSpans[0] = EPUBInlineSpan(text: trimmed, isItalic: first.isItalic, isBold: first.isBold, linkURL: first.linkURL)
                break
            }
        }
        while let last = rawSpans.last {
            let trimmed = last.text.replacingOccurrences(of: #"\s+$"#, with: "", options: .regularExpression)
            if trimmed.isEmpty {
                rawSpans.removeLast()
            } else {
                rawSpans[rawSpans.count - 1] = EPUBInlineSpan(text: trimmed, isItalic: last.isItalic, isBold: last.isBold, linkURL: last.linkURL)
                break
            }
        }

        return rawSpans
    }

    private static func extractHref(from tagInner: String) -> String? {
        let pattern = #"href\s*=\s*(?:"([^"]*)"|'([^']*)')"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return nil
        }
        let ns = tagInner as NSString
        guard let match = regex.firstMatch(in: tagInner, range: NSRange(location: 0, length: ns.length)) else {
            return nil
        }
        let raw: String
        if match.range(at: 1).location != NSNotFound {
            raw = ns.substring(with: match.range(at: 1))
        } else if match.range(at: 2).location != NSNotFound {
            raw = ns.substring(with: match.range(at: 2))
        } else {
            return nil
        }
        let cleaned = decodeHTMLEntities(raw).trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? nil : cleaned
    }

    private static func cleanHTMLText(_ raw: String) -> String {
        var s = raw
        s = s.replacingOccurrences(of: #"<br\s*/?>"#, with: "\n", options: [.regularExpression, .caseInsensitive])
        s = s.replacingOccurrences(of: #"<[^>]+>"#, with: "", options: .regularExpression)
        s = decodeHTMLEntities(s)
        // Collapse horizontal whitespace while keeping deliberate line breaks
        s = s.replacingOccurrences(of: #"[ \t\r]+"#, with: " ", options: .regularExpression)
        s = s.replacingOccurrences(of: #"\n\s*\n+"#, with: "\n", options: .regularExpression)
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func decodeHTMLEntities(_ str: String) -> String {
        var s = str
        let map: [(String, String)] = [
            ("&nbsp;", " "),
            ("&amp;", "&"),
            ("&lt;", "<"),
            ("&gt;", ">"),
            ("&quot;", "\""),
            ("&apos;", "'"),
            ("&#39;", "'"),
            ("&mdash;", "—"),
            ("&ndash;", "–"),
            ("&hellip;", "…"),
            ("&lsquo;", "‘"),
            ("&rsquo;", "’"),
            ("&ldquo;", "“"),
            ("&rdquo;", "”"),
            ("&copy;", "©"),
            ("&times;", "×")
        ]
        for (entity, rep) in map {
            if s.contains(entity) { s = s.replacingOccurrences(of: entity, with: rep) }
        }
        // Numeric entities &#NNN; and &#xHHH;
        if s.contains("&#"), let regex = try? NSRegularExpression(pattern: #"&#(x?[0-9A-Fa-f]+);"#) {
            let ns = s as NSString
            let matches = regex.matches(in: s, range: NSRange(location: 0, length: ns.length)).reversed()
            for m in matches {
                let codeStr = ns.substring(with: m.range(at: 1))
                let val: UInt32?
                if codeStr.lowercased().hasPrefix("x") {
                    val = UInt32(codeStr.dropFirst(), radix: 16)
                } else {
                    val = UInt32(codeStr, radix: 10)
                }
                if let v = val, let scalar = UnicodeScalar(v) {
                    s = (s as NSString).replacingCharacters(in: m.range, with: String(scalar))
                }
            }
        }
        return s
    }
}

// MARK: - XML Delegates

private final class ContainerXMLDelegate: NSObject, XMLParserDelegate {
    var fullPath: String?

    static func parse(data: Data) -> String? {
        let d = ContainerXMLDelegate()
        let p = XMLParser(data: data)
        p.delegate = d
        p.parse()
        return d.fullPath
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        if elementName.lowercased().hasSuffix("rootfile"), let path = attributeDict["full-path"] {
            fullPath = path
        }
    }
}

private struct OPFManifestItem {
    let id: String
    let href: String
    let mediaType: String
    let properties: String
}

private final class OPFParserDelegate: NSObject, XMLParserDelegate {
    var title: String?
    var author: String?
    var coverMetaID: String?
    var manifest: [String: OPFManifestItem] = [:]
    var spineIDRefs: [String] = []
    var spineTOCAttr: String?

    private var currentElement = ""
    private var currentText = ""

    var coverHref: String? {
        // EPUB 3 cover-image property
        if let item = manifest.values.first(where: { $0.properties.contains("cover-image") }) {
            return item.href
        }
        // EPUB 2 <meta name="cover" content="id">
        if let id = coverMetaID, let item = manifest[id] {
            return item.href
        }
        return nil
    }

    var ncxHref: String? {
        if let tocID = spineTOCAttr, let item = manifest[tocID] {
            return item.href
        }
        return manifest.values.first(where: { $0.mediaType.contains("dtbncx") })?.href
    }

    var navHref: String? {
        manifest.values.first(where: { $0.properties.split(separator: " ").contains("nav") })?.href
    }

    static func parse(data: Data) -> OPFParserDelegate {
        let d = OPFParserDelegate()
        let p = XMLParser(data: data)
        p.delegate = d
        p.parse()
        return d
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        let local = elementName.components(separatedBy: ":").last?.lowercased() ?? elementName.lowercased()
        currentElement = local
        currentText = ""

        switch local {
        case "meta":
            if attributeDict["name"]?.lowercased() == "cover", let content = attributeDict["content"] {
                coverMetaID = content
            }
        case "item":
            if let id = attributeDict["id"], let href = attributeDict["href"] {
                manifest[id] = OPFManifestItem(
                    id: id,
                    href: href,
                    mediaType: attributeDict["media-type"] ?? "",
                    properties: attributeDict["properties"] ?? ""
                )
            }
        case "spine":
            spineTOCAttr = attributeDict["toc"]
        case "itemref":
            if let idref = attributeDict["idref"], attributeDict["linear"]?.lowercased() != "no" {
                spineIDRefs.append(idref)
            }
        default:
            break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        currentText += string
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        let local = elementName.components(separatedBy: ":").last?.lowercased() ?? elementName.lowercased()
        let trimmed = currentText.trimmingCharacters(in: .whitespacesAndNewlines)
        if local == "title" && title == nil && !trimmed.isEmpty {
            title = trimmed
        } else if local == "creator" && author == nil && !trimmed.isEmpty {
            author = trimmed
        }
        currentElement = ""
        currentText = ""
    }
}

private final class NCXParserDelegate: NSObject, XMLParserDelegate {
    var titlesByHref: [String: String] = [:]
    private var inNavLabel = false
    private var inText = false
    private var currentLabel = ""

    static func parse(data: Data) -> [String: String] {
        let d = NCXParserDelegate()
        let p = XMLParser(data: data)
        p.delegate = d
        p.parse()
        return d.titlesByHref
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        let local = elementName.components(separatedBy: ":").last?.lowercased() ?? elementName.lowercased()
        if local == "navlabel" {
            inNavLabel = true
            currentLabel = ""
        } else if local == "text" && inNavLabel {
            inText = true
        } else if local == "content", let src = attributeDict["src"] {
            let noFrag = (src.components(separatedBy: "#").first ?? src).removingPercentEncoding ?? src
            let clean = currentLabel.trimmingCharacters(in: .whitespacesAndNewlines)
            if !clean.isEmpty {
                if titlesByHref[noFrag] == nil { titlesByHref[noFrag] = clean }
                let file = URL(fileURLWithPath: noFrag).lastPathComponent
                if titlesByHref[file] == nil { titlesByHref[file] = clean }
            }
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if inText { currentLabel += string }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        let local = elementName.components(separatedBy: ":").last?.lowercased() ?? elementName.lowercased()
        if local == "text" { inText = false }
        if local == "navlabel" { inNavLabel = false }
    }
}

private extension String {
    var nonEmpty: String? {
        let t = trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : t
    }
}

// MARK: - Native PDF Book Parser (PDFKit)

public enum PDFBookParser {
    /// Lightweight metadata-only PDF parser for fast library import.
    /// Reads document attributes, page count, and renders only the first page thumbnail
    /// without extracting text from all pages.
    public static func parseMetadata(pdfURL: URL) throws -> BookMetadata {
        try autoreleasepool {
            guard let doc = PDFDocument(url: pdfURL) else {
                throw NSError(
                    domain: "SeekerPDF",
                    code: 1,
                    userInfo: [NSLocalizedDescriptionKey: "Unable to open PDF file"]
                )
            }

            let attrs = doc.documentAttributes ?? [:]
            let rawTitle = (attrs[PDFDocumentAttribute.titleAttribute] as? String)?.nonEmpty
            let title = rawTitle ?? pdfURL.deletingPathExtension().lastPathComponent
            let author = (attrs[PDFDocumentAttribute.authorAttribute] as? String)?.nonEmpty ?? "PDF Document"

            let pageCount = doc.pageCount
            let groupSize = pageCount <= 20 ? 1 : 8
            let totalChapters = max(1, Int(ceil(Double(max(1, pageCount)) / Double(groupSize))))

            var coverData: Data? = nil
            if !doc.isLocked, pageCount > 0, let firstPage = doc.page(at: 0) {
                let thumb = firstPage.thumbnail(of: NSSize(width: 360, height: 520), for: .cropBox)
                if let tiff = thumb.tiffRepresentation,
                   let rep = NSBitmapImageRep(data: tiff) {
                    coverData = rep.representation(
                        using: .jpeg,
                        properties: [.compressionFactor: 0.82]
                    ) ?? rep.representation(using: .png, properties: [:])
                }
            }

            return BookMetadata(
                title: title,
                author: author,
                coverImageData: coverData,
                totalChapters: totalChapters
            )
        }
    }

    public static func parse(pdfURL: URL) throws -> ParsedEPUB {
        guard let doc = PDFDocument(url: pdfURL) else {
            throw NSError(domain: "SeekerPDF", code: 1, userInfo: [NSLocalizedDescriptionKey: "Unable to open PDF file"])
        }

        let attrs = doc.documentAttributes ?? [:]
        let rawTitle = (attrs[PDFDocumentAttribute.titleAttribute] as? String)?.nonEmpty
        let title = rawTitle ?? pdfURL.deletingPathExtension().lastPathComponent
        let author = (attrs[PDFDocumentAttribute.authorAttribute] as? String)?.nonEmpty ?? "PDF Document"

        // Render first page as a crisp e-ink book cover thumbnail
        var coverData: Data? = nil
        if !doc.isLocked, let firstPage = doc.page(at: 0) {
            autoreleasepool {
                let thumb = firstPage.thumbnail(of: NSSize(width: 420, height: 600), for: .cropBox)
                if let tiff = thumb.tiffRepresentation,
                   let rep = NSBitmapImageRep(data: tiff) {
                    coverData = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.82])
                        ?? rep.representation(using: .png, properties: [:])
                }
            }
        }

        // Group PDF pages into readable chapters (10 pages per section or per outline item if small)
        let pageCount = doc.pageCount
        let groupSize = pageCount <= 20 ? 1 : 8
        var chapters: [EPUBChapter] = []

        var p = 0
        var chIdx = 0
        while p < pageCount {
            let end = min(p + groupSize, pageCount)
            var blocks: [EPUBBlock] = []
            autoreleasepool {
                for pageIdx in p..<end {
                    guard let page = doc.page(at: pageIdx),
                          let raw = page.string?.trimmingCharacters(in: .whitespacesAndNewlines),
                          !raw.isEmpty else { continue }

                    if groupSize > 1 {
                        blocks.append(.heading(id: "pdf-\(pageIdx)-h", level: 3, text: "Page \(pageIdx + 1)"))
                    }
                    let paragraphs = raw.components(separatedBy: "\n\n")
                    for (pi, para) in paragraphs.enumerated() {
                        let cleaned = para
                            .replacingOccurrences(of: "\n", with: " ")
                            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
                            .trimmingCharacters(in: .whitespacesAndNewlines)
                        if !cleaned.isEmpty {
                            blocks.append(.paragraph(id: "pdf-\(pageIdx)-\(pi)", text: cleaned))
                        }
                    }
                }
            }
            if !blocks.isEmpty {
                let chTitle = groupSize == 1 ? "Page \(p + 1)" : "Pages \(p + 1)–\(end)"
                chapters.append(EPUBChapter(
                    id: "pdf-ch-\(chIdx)",
                    index: chIdx,
                    title: chTitle,
                    href: "",
                    blocks: blocks
                ))
                chIdx += 1
            }
            p = end
        }

        if chapters.isEmpty {
            chapters = [EPUBChapter(
                id: "pdf-empty",
                index: 0,
                title: title,
                href: "",
                blocks: [.paragraph(id: "pdf-empty-p", text: "This PDF appears to contain scanned images without embedded selectable text.")]
            )]
        }

        return ParsedEPUB(title: title, author: author, coverImageData: coverData, chapters: chapters)
    }
}
