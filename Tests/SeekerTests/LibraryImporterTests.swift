import Foundation
import Testing
@testable import SeekerCore

struct LibraryImporterTests {

    @Test func discoverBookURLsHandlesNestingCaseUnicodeSymlinksAndCycles() throws {
        let root = makeTempDir(prefix: "seeker-discover")
        defer { try? FileManager.default.removeItem(at: root) }

        let booksRoot = root.appendingPathComponent("Books", isDirectory: true)
        let nestedDir = booksRoot.appendingPathComponent("Author Name/Sub Folder (2025)", isDirectory: true)
        let hiddenDir = booksRoot.appendingPathComponent(".hidden", isDirectory: true)
        let fakeDirNamedEPUB = booksRoot.appendingPathComponent("NotAFile.epub", isDirectory: true)
        let externalDir = root.appendingPathComponent("ExternalTarget", isDirectory: true)

        for dir in [booksRoot, nestedDir, hiddenDir, fakeDirNamedEPUB, externalDir] {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }

        // Valid files with mixed case, spaces, and unicode
        let file1 = booksRoot.appendingPathComponent("First Book.TXT")
        let file2 = nestedDir.appendingPathComponent("Caffé & Notes — 2025.Md")
        let file3 = externalDir.appendingPathComponent("Linked Book.txt")
        let hiddenFile = booksRoot.appendingPathComponent(".secret.txt")
        let insideHiddenDir = hiddenDir.appendingPathComponent("hidden.txt")
        let unsupported = booksRoot.appendingPathComponent("cover.jpg")

        for f in [file1, file2, file3, hiddenFile, insideHiddenDir, unsupported] {
            try "sample content".write(to: f, atomically: true, encoding: .utf8)
        }

        // Symlink to external folder AND a circular symlink back to booksRoot
        let symlinkToExternal = booksRoot.appendingPathComponent("LinkedSubfolder")
        try FileManager.default.createSymbolicLink(at: symlinkToExternal, withDestinationURL: externalDir)
        let circularSymlink = nestedDir.appendingPathComponent("LoopBack")
        try FileManager.default.createSymbolicLink(at: circularSymlink, withDestinationURL: booksRoot)

        let discovered = LibraryImporter.discoverBookURLs(from: [booksRoot])
        let canonicalSet = Set(discovered.map { LibraryImporter.canonicalPath(for: $0) })

        #expect(discovered.count == 3)
        #expect(canonicalSet.contains(LibraryImporter.canonicalPath(for: file1)))
        #expect(canonicalSet.contains(LibraryImporter.canonicalPath(for: file2)))
        #expect(canonicalSet.contains(LibraryImporter.canonicalPath(for: file3)))
        #expect(!canonicalSet.contains(LibraryImporter.canonicalPath(for: hiddenFile)))
        #expect(!canonicalSet.contains(LibraryImporter.canonicalPath(for: insideHiddenDir)))
        #expect(!canonicalSet.contains(LibraryImporter.canonicalPath(for: unsupported)))
    }

    @Test func epubParseMetadataExtractsFieldsWithoutFullExtraction() throws {
        let workDir = makeTempDir(prefix: "seeker-meta")
        defer { try? FileManager.default.removeItem(at: workDir) }

        let epubURL = workDir.appendingPathComponent("sample.epub")
        try createMinimalEPUB(
            at: epubURL,
            title: "Meditations",
            author: "Marcus Aurelius",
            chapterCount: 4
        )

        let meta = try EPUBParser.parseMetadata(epubURL: epubURL)
        #expect(meta.title == "Meditations")
        #expect(meta.author == "Marcus Aurelius")
        #expect(meta.totalChapters == 4)
    }

    @Test func batchImportSkipsMalformedFilesWithoutOrphaningCopies() async throws {
        let workDir = makeTempDir(prefix: "seeker-malformed")
        defer { try? FileManager.default.removeItem(at: workDir) }

        let srcDir = workDir.appendingPathComponent("Source", isDirectory: true)
        let libDir = workDir.appendingPathComponent("Library", isDirectory: true)
        let coversDir = libDir.appendingPathComponent("Covers", isDirectory: true)
        try FileManager.default.createDirectory(at: srcDir, withIntermediateDirectories: true)

        let validEPUB = srcDir.appendingPathComponent("Valid.epub")
        try createMinimalEPUB(at: validEPUB, title: "Valid Book", author: "Author A", chapterCount: 2)

        let validTXT = srcDir.appendingPathComponent("Notes.txt")
        try "Hello world".write(to: validTXT, atomically: true, encoding: .utf8)

        let corruptEPUB = srcDir.appendingPathComponent("Corrupt.epub")
        try Data("not a real zip archive".utf8).write(to: corruptEPUB)

        let corruptPDF = srcDir.appendingPathComponent("Broken.pdf")
        try Data("definitely not a pdf".utf8).write(to: corruptPDF)

        let discovered = LibraryImporter.discoverBookURLs(from: [srcDir])
        #expect(discovered.count == 4)

        let collector = BatchCollector()
        let result = await LibraryImporter.importBatch(
            urls: discovered,
            libraryDir: libDir,
            coversDir: coversDir,
            copyFiles: true,
            maxConcurrency: 2,
            batchSize: 2
        ) { batch, progress in
            await collector.record(batch: batch, progress: progress)
        }

        #expect(result.wasCancelled == false)
        #expect(result.importedCount == 2)
        #expect(result.failedCount == 2)

        let importedBooks = await collector.allBooks()
        #expect(importedBooks.count == 2)
        #expect(Set(importedBooks.map(\.title)) == Set(["Valid Book", "Notes"]))

        // Verify no orphaned copied files were left behind for the 2 failed books
        let libContents = try FileManager.default.contentsOfDirectory(at: libDir, includingPropertiesForKeys: nil)
        let bookFiles = libContents.filter { $0.lastPathComponent != "Covers" }
        #expect(bookFiles.count == 2)
    }

    @Test func filterNewURLsDeduplicatesLinkedCopiedAndSymlinkedBooks() throws {
        let workDir = makeTempDir(prefix: "seeker-dedup")
        defer { try? FileManager.default.removeItem(at: workDir) }

        let bookA = workDir.appendingPathComponent("BookA.txt")
        let bookB = workDir.appendingPathComponent("BookB.txt")
        let bookC = workDir.appendingPathComponent("BookC.txt")
        let symlinkToA = workDir.appendingPathComponent("AliasToA.txt")
        for f in [bookA, bookB, bookC] {
            try "text".write(to: f, atomically: true, encoding: .utf8)
        }
        try FileManager.default.createSymbolicLink(at: symlinkToA, withDestinationURL: bookA)

        let existing: [BookRecord] = [
            BookRecord(
                id: "1",
                title: "BookA",
                author: "Text Document",
                epubFileName: "1.txt",
                externalFilePath: bookA.path,
                coverFileName: nil,
                dateAdded: Date(),
                lastOpened: nil,
                currentChapterIndex: 0,
                totalChapters: 1,
                scrollFraction: 0
            ),
            BookRecord(
                id: "2",
                title: "BookB",
                author: "Text Document",
                epubFileName: "2.txt",
                externalFilePath: nil,
                coverFileName: nil,
                dateAdded: Date(),
                lastOpened: nil,
                currentChapterIndex: 0,
                totalChapters: 1,
                scrollFraction: 0,
                sourceFilePath: LibraryImporter.canonicalPath(for: bookB)
            )
        ]

        let filtered = LibraryImporter.filterNewURLs([bookA, symlinkToA, bookB, bookC, bookC], existingBooks: existing)
        #expect(filtered.count == 1)
        #expect(LibraryImporter.canonicalPath(for: filtered[0]) == LibraryImporter.canonicalPath(for: bookC))
    }

    @Test func largeBatchResilienceAndIncrementalProgress() async throws {
        let workDir = makeTempDir(prefix: "seeker-large-batch")
        defer { try? FileManager.default.removeItem(at: workDir) }

        let srcDir = workDir.appendingPathComponent("LargeShelf", isDirectory: true)
        let libDir = workDir.appendingPathComponent("Library", isDirectory: true)
        let coversDir = libDir.appendingPathComponent("Covers", isDirectory: true)
        try FileManager.default.createDirectory(at: srcDir, withIntermediateDirectories: true)

        // Create 120 files across 6 nested folders (110 valid + 10 malformed EPUBs)
        for folderIdx in 0..<6 {
            let sub = srcDir.appendingPathComponent("Shelf_\(folderIdx)", isDirectory: true)
            try FileManager.default.createDirectory(at: sub, withIntermediateDirectories: true)
            for itemIdx in 0..<20 {
                let globalIdx = folderIdx * 20 + itemIdx
                if globalIdx % 12 == 0 {
                    let bad = sub.appendingPathComponent("Bad_\(globalIdx).epub")
                    try Data("corrupt-\(globalIdx)".utf8).write(to: bad)
                } else {
                    let ext = globalIdx % 2 == 0 ? "txt" : "md"
                    let good = sub.appendingPathComponent("Book_\(globalIdx).\(ext)")
                    try "Chapter 1 of book \(globalIdx)".write(to: good, atomically: true, encoding: .utf8)
                }
            }
        }

        let discovered = LibraryImporter.discoverBookURLs(from: [srcDir])
        #expect(discovered.count == 120)

        let collector = BatchCollector()
        let result = await LibraryImporter.importBatch(
            urls: discovered,
            libraryDir: libDir,
            coversDir: coversDir,
            copyFiles: false,
            maxConcurrency: 4,
            batchSize: 15
        ) { batch, progress in
            await collector.record(batch: batch, progress: progress)
        }

        #expect(result.wasCancelled == false)
        #expect(result.importedCount == 110)
        #expect(result.failedCount == 10)

        let batchCalls = await collector.batchCount()
        #expect(batchCalls >= 7) // Incremental batching occurred, not a single giant flush

        let importedBooks = await collector.allBooks()
        #expect(importedBooks.count == 110)

        // Verify persistence round-trip
        let indexURL = libDir.appendingPathComponent("library.json")
        try LibraryIndexCodec.save(importedBooks, to: indexURL)
        switch LibraryIndexCodec.load(from: indexURL) {
        case .loaded(let reloaded):
            #expect(reloaded.count == 110)
        default:
            Issue.record("Expected 110 books to reload cleanly from library.json")
        }
    }

    @Test func directoryPackageEPUBDiscoveryMetadataAndFullParsing() throws {
        let root = makeTempDir(prefix: "seeker-dir-epub")
        defer { try? FileManager.default.removeItem(at: root) }

        let booksRoot = root.appendingPathComponent("AppleBooks", isDirectory: true)
        let validPackage = booksRoot.appendingPathComponent("Pilgrim.epub", isDirectory: true)
        let fakeDirEPUB = booksRoot.appendingPathComponent("NotABook.epub", isDirectory: true)
        let libDir = root.appendingPathComponent("Library", isDirectory: true)
        let coversDir = libDir.appendingPathComponent("Covers", isDirectory: true)
        try FileManager.default.createDirectory(at: booksRoot, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: fakeDirEPUB, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: coversDir, withIntermediateDirectories: true)

        // Put a dummy txt inside fakeDirEPUB and inside validPackage to ensure neither is recursed into
        try "ignored".write(to: fakeDirEPUB.appendingPathComponent("stray.txt"), atomically: true, encoding: .utf8)
        try createDirectoryPackageEPUB(
            at: validPackage,
            title: "The Pilgrim's Progress",
            author: "John Bunyan",
            chapterCount: 3
        )
        try "internal note".write(to: validPackage.appendingPathComponent("internal.txt"), atomically: true, encoding: .utf8)

        #expect(EPUBParser.isDirectoryPackageEPUB(at: validPackage) == true)
        #expect(EPUBParser.isDirectoryPackageEPUB(at: fakeDirEPUB) == false)

        let discovered = LibraryImporter.discoverBookURLs(from: [booksRoot])
        #expect(discovered.count == 1)
        #expect(LibraryImporter.canonicalPath(for: discovered[0]) == LibraryImporter.canonicalPath(for: validPackage))

        // Metadata-only parse
        let meta = try EPUBParser.parseMetadata(epubURL: validPackage)
        #expect(meta.title == "The Pilgrim's Progress")
        #expect(meta.author == "John Bunyan")
        #expect(meta.totalChapters == 3)

        // Full parse
        let parsed = try EPUBParser.parse(epubURL: validPackage)
        #expect(parsed.title == "The Pilgrim's Progress")
        #expect(parsed.author == "John Bunyan")
        #expect(parsed.chapters.count == 3)
        #expect(parsed.chapters[0].title == "Chapter 1")

        // Fake directory *.epub without META-INF/container.xml must throw on both metadata & full parse
        #expect(throws: Error.self) {
            _ = try EPUBParser.parseMetadata(epubURL: fakeDirEPUB)
        }
        #expect(throws: Error.self) {
            _ = try EPUBParser.parse(epubURL: fakeDirEPUB)
        }

        // Single-book import (linked and copied)
        let linkedOutcome = LibraryImporter.importSingleBook(
            from: validPackage,
            libraryDir: libDir,
            coversDir: coversDir,
            copyFile: false
        )
        if case .imported(let rec) = linkedOutcome {
            #expect(rec.title == "The Pilgrim's Progress")
            #expect(rec.externalFilePath == validPackage.standardizedFileURL.path)
            #expect(rec.fileExtension == "epub")
        } else {
            Issue.record("Expected linked directory-package EPUB import to succeed")
        }

        let copiedOutcome = LibraryImporter.importSingleBook(
            from: validPackage,
            libraryDir: libDir,
            coversDir: coversDir,
            copyFile: true
        )
        if case .imported(let rec) = copiedOutcome {
            let copiedURL = libDir.appendingPathComponent(rec.epubFileName)
            #expect(EPUBParser.isDirectoryPackageEPUB(at: copiedURL) == true)
            let reparsed = try EPUBParser.parse(epubURL: copiedURL)
            #expect(reparsed.chapters.count == 3)
        } else {
            Issue.record("Expected copied directory-package EPUB import to succeed")
        }
    }

    @Test func missingLinkedBooksDetectionAndSafeCleanupPreservesValidBooks() throws {
        let root = makeTempDir(prefix: "seeker-missing")
        defer { try? FileManager.default.removeItem(at: root) }

        let linkedDir = root.appendingPathComponent("LinkedShelf", isDirectory: true)
        try FileManager.default.createDirectory(at: linkedDir, withIntermediateDirectories: true)

        let existingFile = linkedDir.appendingPathComponent("StillHere.txt")
        let deletedFile = linkedDir.appendingPathComponent("Deleted.epub")
        try "hello".write(to: existingFile, atomically: true, encoding: .utf8)

        let highlight = BookHighlight(
            id: "hl-1",
            chapterIndex: 0,
            pageIndex: 0,
            chapterTitle: "Chapter 1",
            quote: "Important passage",
            note: "Keep this",
            dateCreated: Date()
        )

        let validLinked = BookRecord(
            id: "valid-linked",
            title: "Still Here",
            author: "Author A",
            epubFileName: "valid-linked.txt",
            externalFilePath: existingFile.path,
            coverFileName: nil,
            dateAdded: Date(),
            lastOpened: nil,
            currentChapterIndex: 0,
            totalChapters: 1,
            scrollFraction: 0,
            highlights: [highlight]
        )
        let missingLinked = BookRecord(
            id: "missing-linked",
            title: "Gone Book",
            author: "Author B",
            epubFileName: "missing-linked.epub",
            externalFilePath: deletedFile.path,
            coverFileName: nil,
            dateAdded: Date(),
            lastOpened: nil,
            currentChapterIndex: 0,
            totalChapters: 2,
            scrollFraction: 0
        )
        let copiedBook = BookRecord(
            id: "copied-book",
            title: "Copied Book",
            author: "Author C",
            epubFileName: "copied-book.epub",
            externalFilePath: nil,
            coverFileName: nil,
            dateAdded: Date(),
            lastOpened: nil,
            currentChapterIndex: 0,
            totalChapters: 5,
            scrollFraction: 0
        )

        let allBooks = [validLinked, missingLinked, copiedBook]

        // Missing file detection inside an available linked folder
        let missing = LibraryImporter.findMissingLinkedBooks(in: allBooks, linkedFolderPath: linkedDir.path)
        #expect(missing.map(\.id) == ["missing-linked"])

        // Unmounted/unavailable linked folder should NOT falsely flag books as missing
        let unmountedPath = root.appendingPathComponent("DisconnectedDrive").path
        let missingWhenUnmounted = LibraryImporter.findMissingLinkedBooks(in: allBooks, linkedFolderPath: unmountedPath)
        #expect(missingWhenUnmounted.isEmpty)

        // Safe cleanup removes only confirmed missing IDs and preserves all valid books & highlights
        let cleaned = LibraryImporter.removingBooks(withIDs: Set(missing.map(\.id)), from: allBooks)
        #expect(cleaned.map(\.id) == ["valid-linked", "copied-book"])
        #expect(cleaned.first(where: { $0.id == "valid-linked" })?.highlights == [highlight])
    }

    // MARK: - Helpers

    private func makeTempDir(prefix: String) -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(prefix)-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func createDirectoryPackageEPUB(at packageURL: URL, title: String, author: String, chapterCount: Int) throws {
        let metaInf = packageURL.appendingPathComponent("META-INF", isDirectory: true)
        let oebps = packageURL.appendingPathComponent("OEBPS", isDirectory: true)
        try FileManager.default.createDirectory(at: metaInf, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: oebps, withIntermediateDirectories: true)

        let containerXML = """
        <?xml version="1.0"?>
        <container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
          <rootfiles>
            <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/>
          </rootfiles>
        </container>
        """
        try containerXML.write(to: metaInf.appendingPathComponent("container.xml"), atomically: true, encoding: .utf8)

        var manifestItems: [String] = []
        var spineItems: [String] = []
        for i in 1...chapterCount {
            manifestItems.append("<item id=\"ch\(i)\" href=\"ch\(i).xhtml\" media-type=\"application/xhtml+xml\"/>")
            spineItems.append("<itemref idref=\"ch\(i)\"/>")
            let html = "<html><body><h1>Chapter \(i)</h1><p>Body \(i)</p></body></html>"
            try html.write(to: oebps.appendingPathComponent("ch\(i).xhtml"), atomically: true, encoding: .utf8)
        }

        let opfXML = """
        <?xml version="1.0" encoding="utf-8"?>
        <package xmlns="http://www.idpf.org/2007/opf" version="2.0">
          <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
            <dc:title>\(title)</dc:title>
            <dc:creator>\(author)</dc:creator>
          </metadata>
          <manifest>
            \(manifestItems.joined(separator: "\n"))
          </manifest>
          <spine>
            \(spineItems.joined(separator: "\n"))
          </spine>
        </package>
        """
        try opfXML.write(to: oebps.appendingPathComponent("content.opf"), atomically: true, encoding: .utf8)
    }

    private func createMinimalEPUB(at outputURL: URL, title: String, author: String, chapterCount: Int) throws {
        let work = makeTempDir(prefix: "seeker-epub-build")
        defer { try? FileManager.default.removeItem(at: work) }

        let metaInf = work.appendingPathComponent("META-INF", isDirectory: true)
        let oebps = work.appendingPathComponent("OEBPS", isDirectory: true)
        try FileManager.default.createDirectory(at: metaInf, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: oebps, withIntermediateDirectories: true)

        let containerXML = """
        <?xml version="1.0"?>
        <container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
          <rootfiles>
            <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/>
          </rootfiles>
        </container>
        """
        try containerXML.write(to: metaInf.appendingPathComponent("container.xml"), atomically: true, encoding: .utf8)

        var manifestItems: [String] = []
        var spineItems: [String] = []
        var entries: [String] = ["META-INF/container.xml", "OEBPS/content.opf"]

        for i in 1...chapterCount {
            manifestItems.append("<item id=\"ch\(i)\" href=\"ch\(i).xhtml\" media-type=\"application/xhtml+xml\"/>")
            spineItems.append("<itemref idref=\"ch\(i)\"/>")
            let html = "<html><body><h1>Chapter \(i)</h1><p>Body \(i)</p></body></html>"
            try html.write(to: oebps.appendingPathComponent("ch\(i).xhtml"), atomically: true, encoding: .utf8)
            entries.append("OEBPS/ch\(i).xhtml")
        }

        let opfXML = """
        <?xml version="1.0" encoding="utf-8"?>
        <package xmlns="http://www.idpf.org/2007/opf" version="2.0">
          <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
            <dc:title>\(title)</dc:title>
            <dc:creator>\(author)</dc:creator>
          </metadata>
          <manifest>
            \(manifestItems.joined(separator: "\n"))
          </manifest>
          <spine>
            \(spineItems.joined(separator: "\n"))
          </spine>
        </package>
        """
        try opfXML.write(to: oebps.appendingPathComponent("content.opf"), atomically: true, encoding: .utf8)

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/zip")
        proc.currentDirectoryURL = work
        proc.arguments = ["-q", outputURL.path] + entries
        proc.standardInput = FileHandle.nullDevice
        proc.standardOutput = FileHandle.nullDevice
        proc.standardError = FileHandle.nullDevice
        try proc.run()
        proc.waitUntilExit()
        #expect(proc.terminationStatus == 0)
    }
}

private actor BatchCollector {
    private var books: [BookRecord] = []
    private var calls: Int = 0

    func record(batch: [BookRecord], progress: LibraryImportProgress) {
        calls += 1
        books.append(contentsOf: batch)
    }

    func allBooks() -> [BookRecord] { books }
    func batchCount() -> Int { calls }
}
