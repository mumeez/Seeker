import Foundation
import Testing
@testable import SeekerCore

struct LibraryIndexCodecTests {

    @Test func loadMissingReturnsMissing() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("seeker-lib-missing-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let indexURL = tempDir.appendingPathComponent("library.json")
        switch LibraryIndexCodec.load(from: indexURL) {
        case .missing:
            break
        default:
            Issue.record("Expected .missing for nonexistent library.json")
        }
    }

    @Test func saveAndLoadRoundTripWithBookmarksAndHighlights() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("seeker-lib-rt-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let bm = BookBookmark(
            id: "bm-1",
            chapterIndex: 2,
            pageIndex: 4,
            chapterTitle: "Chapter 3",
            snippet: "In the beginning...",
            dateCreated: now
        )
        let hl = BookHighlight(
            id: "hl-1",
            chapterIndex: 2,
            pageIndex: 4,
            chapterTitle: "Chapter 3",
            quote: "A memorable sentence.",
            note: "Important margin note",
            dateCreated: now
        )
        let record = BookRecord(
            id: "book-1",
            title: "Sample Book",
            author: "Jane Doe",
            epubFileName: "book-1.epub",
            externalFilePath: nil,
            coverFileName: "book-1.img",
            dateAdded: now,
            lastOpened: now,
            currentChapterIndex: 2,
            currentPageIndex: 4,
            totalChapters: 10,
            scrollFraction: 0.5,
            bookmarks: [bm],
            highlights: [hl]
        )

        let indexURL = tempDir.appendingPathComponent("library.json")
        try LibraryIndexCodec.save([record], to: indexURL)

        switch LibraryIndexCodec.load(from: indexURL) {
        case .loaded(let decoded):
            #expect(decoded == [record])
        default:
            Issue.record("Expected .loaded([record])")
        }
    }

    @Test func loadCorruptJSONCreatesBackupAndPreservesBytes() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("seeker-lib-corrupt-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let corruptPayload = "{ invalid json !!"
        let indexURL = tempDir.appendingPathComponent("library.json")
        try corruptPayload.write(to: indexURL, atomically: true, encoding: .utf8)

        switch LibraryIndexCodec.load(from: indexURL) {
        case .corrupted(let backupURL, _):
            let resolvedBackup = try #require(backupURL)
            #expect(FileManager.default.fileExists(atPath: resolvedBackup.path))
            let backupContents = try String(contentsOf: resolvedBackup, encoding: .utf8)
            #expect(backupContents == corruptPayload)
            let originalContents = try String(contentsOf: indexURL, encoding: .utf8)
            #expect(originalContents == corruptPayload)
        default:
            Issue.record("Expected .corrupted")
        }
    }

    @Test func sanitizeFilename() {
        #expect(LibraryIndexCodec.sanitizeFilename("My: Book/Title? *") == "My- Book-Title- -")
        #expect(LibraryIndexCodec.sanitizeFilename("   ") == "")
        let long = String(repeating: "a", count: 80)
        #expect(LibraryIndexCodec.sanitizeFilename(long).count == 64)
    }
}
