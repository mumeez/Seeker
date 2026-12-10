import Foundation

public enum LibraryIndexCodec {
    public enum LoadResult {
        case loaded([BookRecord])
        case missing
        case corrupted(backupURL: URL?, error: Error)
    }

    public static func load(from url: URL, fileManager: FileManager = .default) -> LoadResult {
        guard fileManager.fileExists(atPath: url.path) else {
            return .missing
        }

        do {
            let data = try Data(contentsOf: url)
            let decoded = try JSONDecoder().decode([BookRecord].self, from: data)
            return .loaded(decoded)
        } catch {
            let backupURL = makeCorruptBackup(for: url, fileManager: fileManager)
            return .corrupted(backupURL: backupURL, error: error)
        }
    }

    public static func save(_ books: [BookRecord], to url: URL) throws {
        let dir = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(books)
        try data.write(to: url, options: .atomic)
    }

    public static func sanitizeFilename(_ raw: String) -> String {
        let invalid = CharacterSet(charactersIn: "/:\\?%*|\"<>")
        let cleaned = raw.components(separatedBy: invalid).joined(separator: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return String(cleaned.prefix(64))
    }

    private static func makeCorruptBackup(for url: URL, fileManager: FileManager) -> URL? {
        let dir = url.deletingLastPathComponent()
        let stem = url.deletingPathExtension().lastPathComponent
        let ext = url.pathExtension.isEmpty ? "json" : url.pathExtension
        let stamp = backupDateFormatter.string(from: Date())
        var candidate = dir.appendingPathComponent("\(stem).corrupt-\(stamp).\(ext)")
        var suffix = 2
        while fileManager.fileExists(atPath: candidate.path) {
            candidate = dir.appendingPathComponent("\(stem).corrupt-\(stamp)-\(suffix).\(ext)")
            suffix += 1
        }
        do {
            try fileManager.copyItem(at: url, to: candidate)
            return candidate
        } catch {
            return nil
        }
    }

    private static let backupDateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.dateFormat = "yyyyMMdd-HHmmss"
        return df
    }()
}

// MARK: - Scalable Folder Discovery & Bounded-Concurrency Batch Importer

public struct LibraryImportProgress: Sendable, Equatable {
    public let processed: Int
    public let total: Int
    public let importedCount: Int
    public let failedCount: Int

    public init(processed: Int, total: Int, importedCount: Int, failedCount: Int) {
        self.processed = processed
        self.total = total
        self.importedCount = importedCount
        self.failedCount = failedCount
    }
}

public struct LibraryImportResult: Sendable, Equatable {
    public let importedCount: Int
    public let failedCount: Int
    public let wasCancelled: Bool

    public init(importedCount: Int, failedCount: Int, wasCancelled: Bool) {
        self.importedCount = importedCount
        self.failedCount = failedCount
        self.wasCancelled = wasCancelled
    }
}

public enum BookImportOutcome: Sendable {
    case imported(BookRecord)
    case failed(url: URL, reason: String)
}

public enum LibraryImporter {
    public static let supportedExtensions: Set<String> = ["epub", "pdf", "txt", "md"]

    public static func canonicalPath(for url: URL) -> String {
        url.standardizedFileURL.resolvingSymlinksInPath().path
    }

    /// Recursively discovers supported book files under `roots`.
    /// Safe to run off the main thread. Handles nested subdirectories, symlinked folders/files
    /// with cycle detection, hidden files, case-insensitive extensions, and skips non-regular files.
    public static func discoverBookURLs(
        from roots: [URL],
        fileManager: FileManager = .default
    ) -> [URL] {
        var discovered: [URL] = []
        var seenFiles: Set<String> = []
        var visitedDirs: Set<String> = []
        var dirStack: [URL] = []

        func considerItem(_ rawURL: URL, isRoot: Bool) {
            let name = rawURL.lastPathComponent
            if !isRoot && name.hasPrefix(".") { return }

            let resolved = rawURL.standardizedFileURL.resolvingSymlinksInPath()
            var isDir: ObjCBool = false
            guard fileManager.fileExists(atPath: resolved.path, isDirectory: &isDir) else {
                return
            }

            if isDir.boolValue {
                // Support Apple Books unzipped directory-package .epub bundles (must contain META-INF/container.xml),
                // while skipping random non-EPUB directories named *.epub.
                let ext = resolved.pathExtension.lowercased()
                let rawExt = rawURL.pathExtension.lowercased()
                if ext == "epub" || rawExt == "epub" {
                    if EPUBParser.isDirectoryPackageEPUB(at: resolved, fileManager: fileManager) {
                        let canonical = resolved.path
                        if seenFiles.insert(canonical).inserted {
                            discovered.append(rawURL.standardizedFileURL)
                        }
                    }
                    return
                }

                // Skip other macOS packages (e.g. .app, .rtfd) unless explicitly chosen as root
                if !isRoot {
                    let vals = try? resolved.resourceValues(forKeys: [.isPackageKey, .isHiddenKey])
                    if vals?.isHidden == true || vals?.isPackage == true {
                        return
                    }
                }
                let canonicalDir = resolved.path
                if visitedDirs.insert(canonicalDir).inserted {
                    dirStack.append(resolved)
                }
            } else {
                let vals = try? resolved.resourceValues(forKeys: [.isRegularFileKey, .isHiddenKey])
                if !isRoot && vals?.isHidden == true { return }
                guard vals?.isRegularFile != false else { return }

                let ext = resolved.pathExtension.lowercased()
                let rawExt = rawURL.pathExtension.lowercased()
                guard supportedExtensions.contains(ext) || supportedExtensions.contains(rawExt) else {
                    return
                }

                let canonical = resolved.path
                if seenFiles.insert(canonical).inserted {
                    discovered.append(rawURL.standardizedFileURL)
                }
            }
        }

        for root in roots {
            considerItem(root, isRoot: true)
        }

        while let dir = dirStack.popLast() {
            guard let children = try? fileManager.contentsOfDirectory(
                at: dir,
                includingPropertiesForKeys: [.isDirectoryKey, .isRegularFileKey, .isPackageKey, .isHiddenKey],
                options: [.skipsHiddenFiles]
            ) else {
                continue
            }

            // Sort deterministically (reverse before pushing onto LIFO stack so traversal is alphabetical)
            let sorted = children.sorted {
                $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedDescending
            }
            for child in sorted {
                considerItem(child, isRoot: false)
            }
        }

        return discovered
    }

    /// Filters out book URLs that are already present in `existingBooks` (by canonical external or source path)
    /// and deduplicates within `urls`.
    public static func filterNewURLs(
        _ urls: [URL],
        existingBooks: [BookRecord]
    ) -> [URL] {
        var existingCanonical: Set<String> = []
        existingCanonical.reserveCapacity(existingBooks.count * 2)
        for book in existingBooks {
            if let ext = book.externalFilePath, !ext.isEmpty {
                existingCanonical.insert(canonicalPath(for: URL(fileURLWithPath: ext)))
            }
            if let src = book.sourceFilePath, !src.isEmpty {
                existingCanonical.insert(canonicalPath(for: URL(fileURLWithPath: src)))
            }
        }

        var result: [URL] = []
        result.reserveCapacity(urls.count)
        for url in urls {
            let canonical = canonicalPath(for: url)
            if existingCanonical.insert(canonical).inserted {
                result.append(url)
            }
        }
        return result
    }

    /// Detects linked books (records with a non-empty `externalFilePath`) whose backing file
    /// no longer exists on disk. When `linkedFolderPath` is provided and non-empty, only inspects
    /// linked books inside that folder (and returns an empty list if the linked folder itself
    /// is currently unavailable, e.g. an unmounted external volume).
    public static func findMissingLinkedBooks(
        in books: [BookRecord],
        linkedFolderPath: String? = nil,
        fileManager: FileManager = .default
    ) -> [BookRecord] {
        var stdFolderPrefix: String? = nil
        var resolvedFolderPrefix: String? = nil

        if let folder = linkedFolderPath, !folder.isEmpty {
            let expanded = (folder as NSString).expandingTildeInPath
            let folderURL = URL(fileURLWithPath: expanded, isDirectory: true)
            guard fileManager.fileExists(atPath: folderURL.path) else {
                return []
            }
            let stdPath = folderURL.standardizedFileURL.path
            let resPath = folderURL.standardizedFileURL.resolvingSymlinksInPath().path
            stdFolderPrefix = stdPath.hasSuffix("/") ? stdPath : stdPath + "/"
            resolvedFolderPrefix = resPath.hasSuffix("/") ? resPath : resPath + "/"
        }

        return books.filter { book in
            guard let extPath = book.externalFilePath, !extPath.isEmpty else {
                return false
            }
            let bookURL = URL(fileURLWithPath: extPath)
            let stdBookPath = bookURL.standardizedFileURL.path
            let resBookPath = bookURL.standardizedFileURL.resolvingSymlinksInPath().path

            if let stdPrefix = stdFolderPrefix, let resPrefix = resolvedFolderPrefix {
                guard stdBookPath.hasPrefix(stdPrefix) || resBookPath.hasPrefix(resPrefix) else {
                    return false
                }
            }

            return !fileManager.fileExists(atPath: stdBookPath)
        }
    }

    /// Returns a new array of books with `idsToRemove` omitted, preserving all valid books and their highlights/bookmarks.
    public static func removingBooks(withIDs idsToRemove: Set<String>, from books: [BookRecord]) -> [BookRecord] {
        guard !idsToRemove.isEmpty else { return books }
        return books.filter { !idsToRemove.contains($0.id) }
    }

    /// Imports a single book using lightweight metadata-only extraction.
    /// Parses metadata before copying so malformed files never leave orphaned copies on disk.
    public static func importSingleBook(
        from sourceURL: URL,
        libraryDir: URL,
        coversDir: URL,
        copyFile: Bool,
        fileManager: FileManager = .default
    ) -> BookImportOutcome {
        autoreleasepool {
            let resolvedSource = sourceURL.standardizedFileURL.resolvingSymlinksInPath()
            let ext = resolvedSource.pathExtension.lowercased()
            guard supportedExtensions.contains(ext) else {
                return .failed(url: sourceURL, reason: "Unsupported file format")
            }
            guard fileManager.isReadableFile(atPath: resolvedSource.path) else {
                return .failed(url: sourceURL, reason: "File is not readable")
            }

            let id = UUID().uuidString
            let destFileName = "\(id).\(ext)"
            let canonicalSource = resolvedSource.path
            let externalPath: String? = copyFile ? nil : sourceURL.standardizedFileURL.path

            // 1. Lightweight metadata extraction BEFORE copying any files
            let metadata: BookMetadata
            do {
                if ext == "epub" {
                    metadata = try EPUBParser.parseMetadata(epubURL: resolvedSource)
                } else if ext == "pdf" {
                    metadata = try PDFBookParser.parseMetadata(pdfURL: resolvedSource)
                } else {
                    let title = sourceURL.deletingPathExtension().lastPathComponent
                    metadata = BookMetadata(
                        title: title.isEmpty ? "Untitled" : title,
                        author: ext == "md" ? "Markdown Document" : "Text Document",
                        coverImageData: nil,
                        totalChapters: 1
                    )
                }
            } catch {
                return .failed(url: sourceURL, reason: error.localizedDescription)
            }

            // 2. Copy book file only after metadata extraction succeeds
            let copiedDestURL = libraryDir.appendingPathComponent(destFileName)
            if copyFile {
                do {
                    try fileManager.copyItem(at: resolvedSource, to: copiedDestURL)
                } catch {
                    return .failed(url: sourceURL, reason: "Copy failed: \(error.localizedDescription)")
                }
            }

            // 3. Write downsampled cover thumbnail if available
            var coverFileName: String? = nil
            if let coverData = metadata.coverImageData, !coverData.isEmpty {
                let cName = "\(id).jpg"
                let coverURL = coversDir.appendingPathComponent(cName)
                if (try? coverData.write(to: coverURL, options: .atomic)) != nil {
                    coverFileName = cName
                }
            }

            let record = BookRecord(
                id: id,
                title: metadata.title,
                author: metadata.author,
                epubFileName: destFileName,
                externalFilePath: externalPath,
                coverFileName: coverFileName,
                dateAdded: Date(),
                lastOpened: nil,
                currentChapterIndex: 0,
                currentPageIndex: 0,
                totalChapters: max(1, metadata.totalChapters),
                scrollFraction: 0.0,
                bookmarks: [],
                highlights: [],
                sourceFilePath: canonicalSource
            )
            return .imported(record)
        }
    }

    /// Imports `urls` asynchronously with bounded concurrency, streaming results in batches
    /// so UI and disk persistence update incrementally without O(N^2) writes or memory spikes.
    public static func importBatch(
        urls: [URL],
        libraryDir: URL,
        coversDir: URL,
        copyFiles: Bool,
        maxConcurrency: Int = min(4, max(2, ProcessInfo.processInfo.activeProcessorCount / 2)),
        batchSize: Int = 16,
        onBatch: @escaping @Sendable ([BookRecord], LibraryImportProgress) async -> Void
    ) async -> LibraryImportResult {
        let total = urls.count
        guard total > 0 else {
            return LibraryImportResult(importedCount: 0, failedCount: 0, wasCancelled: false)
        }

        let fm = FileManager.default
        try? fm.createDirectory(at: libraryDir, withIntermediateDirectories: true)
        try? fm.createDirectory(at: coversDir, withIntermediateDirectories: true)

        let workerLimit = max(1, min(maxConcurrency, total))
        let flushEvery = max(1, batchSize)

        var processed = 0
        var importedCount = 0
        var failedCount = 0
        var pendingBatch: [BookRecord] = []
        pendingBatch.reserveCapacity(flushEvery)
        var wasCancelled = false

        await withTaskGroup(of: BookImportOutcome.self) { group in
            var nextIndex = 0

            // Seed initial worker pool
            while nextIndex < workerLimit && !Task.isCancelled {
                let url = urls[nextIndex]
                nextIndex += 1
                group.addTask {
                    importSingleBook(
                        from: url,
                        libraryDir: libraryDir,
                        coversDir: coversDir,
                        copyFile: copyFiles
                    )
                }
            }

            // Sliding window: as each worker finishes, schedule the next URL
            for await outcome in group {
                processed += 1
                switch outcome {
                case .imported(let record):
                    importedCount += 1
                    pendingBatch.append(record)
                case .failed:
                    failedCount += 1
                }

                if pendingBatch.count >= flushEvery || processed % flushEvery == 0 {
                    let batch = pendingBatch
                    pendingBatch.removeAll(keepingCapacity: true)
                    let progress = LibraryImportProgress(
                        processed: processed,
                        total: total,
                        importedCount: importedCount,
                        failedCount: failedCount
                    )
                    await onBatch(batch, progress)
                }

                if Task.isCancelled {
                    wasCancelled = true
                } else if nextIndex < total {
                    let url = urls[nextIndex]
                    nextIndex += 1
                    group.addTask {
                        importSingleBook(
                            from: url,
                            libraryDir: libraryDir,
                            coversDir: coversDir,
                            copyFile: copyFiles
                        )
                    }
                }
            }
        }

        if !pendingBatch.isEmpty || processed > 0 {
            let progress = LibraryImportProgress(
                processed: processed,
                total: total,
                importedCount: importedCount,
                failedCount: failedCount
            )
            await onBatch(pendingBatch, progress)
        }

        return LibraryImportResult(
            importedCount: importedCount,
            failedCount: failedCount,
            wasCancelled: wasCancelled || Task.isCancelled
        )
    }
}
