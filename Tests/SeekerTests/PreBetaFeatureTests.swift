import Foundation
import Testing
@testable import SeekerCore

struct PreBetaFeatureTests {

    // MARK: - EPUB Inline Formatting Preservation

    @Test func epubInlineSpansPreserveItalicBoldNestedAndLinks() {
        let html = """
        <p>Hello <em>italic</em>, <i>also italic</i>, <strong>bold</strong>, <b>also bold</b>, \
        <em><strong>both</strong></em>, and <a href="https://example.com/path?a=1&amp;b=2">a link</a>.</p>
        """

        let (_, blocks) = EPUBParser.extractBlocks(from: html, chapterIndex: 0)
        #expect(blocks.count == 1)

        guard case .paragraph(_, let plainText, let spans) = blocks[0] else {
            Issue.record("Expected paragraph block")
            return
        }

        #expect(plainText == "Hello italic, also italic, bold, also bold, both, and a link.")
        #expect(spans.contains(where: { $0.text == "italic" && $0.isItalic && !$0.isBold }))
        #expect(spans.contains(where: { $0.text == "also italic" && $0.isItalic && !$0.isBold }))
        #expect(spans.contains(where: { $0.text == "bold" && $0.isBold && !$0.isItalic }))
        #expect(spans.contains(where: { $0.text == "also bold" && $0.isBold && !$0.isItalic }))
        #expect(spans.contains(where: { $0.text == "both" && $0.isBold && $0.isItalic }))
        #expect(spans.contains(where: { $0.text == "a link" && $0.linkURL == "https://example.com/path?a=1&b=2" }))
    }

    @Test func epubInlineSpansHandleLineBreaksAndEntities() {
        let spans = EPUBParser.parseInlineSpans(from: "Line one<br/>Line &ldquo;<em>two</em>&rdquo;")
        let joined = spans.map(\.text).joined()
        #expect(joined == "Line one\nLine “two”")
        #expect(spans.contains(where: { $0.text == "two" && $0.isItalic }))
    }

    // MARK: - Markdown List Preservation (CommonMark / GFM)

    @Test func markdownListMarkersAreNeverRewrittenToUnicodeBullets() {
        for prefix in ["-", "*", "+", "  -", "    *", "\t+"] {
            let result = MarkdownListHelper.expansionForInsertedCharacter(" ", beforeCursor: prefix)
            #expect(result == nil, "Expected standard Markdown marker '\(prefix)' + space to be preserved")
        }
    }

    @Test func markdownCheckboxShortcutsStillExpandCleanly() {
        let bracket = MarkdownListHelper.expansionForInsertedCharacter("]", beforeCursor: "-[")
        #expect(bracket?.replacement == "- [ ] ")

        let space = MarkdownListHelper.expansionForInsertedCharacter(" ", beforeCursor: "  -[]")
        #expect(space?.replacement == "- [ ] ")
        #expect(space?.indentLength == 2)
    }

    // MARK: - Free Use Bible API (bible.helloao.org) Codec

    @Test func helloAOURLConstructionAndUSFMBookMapping() {
        #expect(HelloAOBibleAPI.usfmCode(forBookNumber: 1) == "GEN")
        #expect(HelloAOBibleAPI.usfmCode(forBookNumber: 19) == "PSA")
        #expect(HelloAOBibleAPI.usfmCode(forBookNumber: 43) == "JHN")
        #expect(HelloAOBibleAPI.usfmCode(forBookNumber: 66) == "REV")
        #expect(HelloAOBibleAPI.usfmCode(forBookNumber: 0) == nil)
        #expect(HelloAOBibleAPI.usfmCode(forBookNumber: 67) == nil)

        let fbvURL = HelloAOBibleAPI.chapterURL(translationID: "eng_fbv", bookNumber: 43, chapter: 1)
        #expect(fbvURL?.absoluteString == "https://bible.helloao.org/api/eng_fbv/JHN/1.json")

        let bsbURL = HelloAOBibleAPI.chapterURL(translationID: "BSB", bookNumber: 19, chapter: 23)
        #expect(bsbURL?.absoluteString == "https://bible.helloao.org/api/BSB/PSA/23.json")

        let kjvURL = HelloAOBibleAPI.chapterURL(translationID: "eng_kjv", bookNumber: 1, chapter: 1)
        #expect(kjvURL?.absoluteString == "https://bible.helloao.org/api/eng_kjv/GEN/1.json")
    }

    @Test func helloAODecodesStandardAndSimpleChapterPayloads() throws {
        let standardJSON = """
        {
          "chapter": {
            "number": 1,
            "content": [
              { "type": "heading", "content": ["The Word Became Flesh"] },
              {
                "type": "verse",
                "number": 1,
                "content": [
                  "In the beginning",
                  { "text": "the Word already was.", "wordsOfJesus": false },
                  { "noteId": 1 }
                ]
              },
              {
                "type": "verse",
                "number": 2,
                "content": [
                  { "text": "He was with God", "poem": 1 },
                  { "lineBreak": true },
                  "in the beginning."
                ]
              }
            ]
          }
        }
        """

        let decodedStandard = HelloAOBibleAPI.decodeChapterVerses(from: Data(standardJSON.utf8))
        #expect(decodedStandard == [
            DecodedBibleVerse(number: 1, text: "In the beginning the Word already was."),
            DecodedBibleVerse(number: 2, text: "He was with God in the beginning.")
        ])

        let simpleJSON = """
        {
          "chapter": {
            "number": 23,
            "content": [
              { "type": "verse", "number": 1, "text": "The LORD is my shepherd; I shall not want." }
            ]
          }
        }
        """

        let decodedSimple = HelloAOBibleAPI.decodeChapterVerses(from: Data(simpleJSON.utf8))
        #expect(decodedSimple == [
            DecodedBibleVerse(number: 1, text: "The LORD is my shepherd; I shall not want.")
        ])
    }

    // MARK: - Library Author/Title/Progress Sorting & Ebook Folders

    @Test func librarySmartAuthorTitleAndProgressSorting() {
        let now = Date()
        let b1 = BookRecord(
            id: "b1", title: "The Hobbit", author: "J.R.R. Tolkien", epubFileName: "hobbit.epub",
            coverFileName: nil, dateAdded: now.addingTimeInterval(-300), lastOpened: now.addingTimeInterval(-50),
            currentChapterIndex: 5, totalChapters: 10, scrollFraction: 0.0
        )
        let b2 = BookRecord(
            id: "b2", title: "Pride and Prejudice", author: "Austen, Jane", epubFileName: "pride.epub",
            coverFileName: nil, dateAdded: now.addingTimeInterval(-200), lastOpened: now.addingTimeInterval(-200),
            currentChapterIndex: 8, totalChapters: 10, scrollFraction: 0.0
        )
        let b3 = BookRecord(
            id: "b3", title: "A Grief Observed", author: "C.S. Lewis", epubFileName: "grief.epub",
            coverFileName: nil, dateAdded: now.addingTimeInterval(-100), lastOpened: now,
            currentChapterIndex: 2, totalChapters: 10, scrollFraction: 0.0
        )
        let b4 = BookRecord(
            id: "b4", title: "Anonymous Notes", author: "Unknown Author", epubFileName: "anon.epub",
            coverFileName: nil, dateAdded: now.addingTimeInterval(-400), lastOpened: nil,
            currentChapterIndex: 0, totalChapters: 10, scrollFraction: 0.0
        )

        let byAuthor = LibraryOrganizer.sort([b1, b2, b3, b4], by: .author, ascending: true)
        #expect(byAuthor.map(\.id) == ["b2", "b3", "b1", "b4"]) // Austen, Lewis, Tolkien, Unknown

        let byTitle = LibraryOrganizer.sort([b1, b2, b3, b4], by: .title, ascending: true)
        #expect(byTitle.map(\.id) == ["b4", "b3", "b1", "b2"]) // Anonymous, (A) Grief, (The) Hobbit, Pride

        let byProgressDesc = LibraryOrganizer.sort([b1, b2, b3, b4], by: .progress, ascending: false)
        #expect(byProgressDesc.map(\.id) == ["b2", "b1", "b3", "b4"]) // 80%, 50%, 20%, 0%
    }

    @Test func libraryFolderCreationAssignmentFilteringAndDeletion() throws {
        var folders: [BookFolder] = []
        var books = [
            BookRecord(
                id: "k1", title: "Book One", author: "Author A", epubFileName: "one.epub",
                coverFileName: nil, dateAdded: Date(), lastOpened: nil,
                currentChapterIndex: 0, totalChapters: 5, scrollFraction: 0
            ),
            BookRecord(
                id: "k2", title: "Book Two", author: "Author B", epubFileName: "two.epub",
                coverFileName: nil, dateAdded: Date(), lastOpened: nil,
                currentChapterIndex: 0, totalChapters: 5, scrollFraction: 0
            )
        ]

        let study = try #require(LibraryOrganizer.createFolder(named: "Study", in: &folders))
        let fiction = try #require(LibraryOrganizer.createFolder(named: "Fiction", in: &folders))
        #expect(folders.map(\.name) == ["Fiction", "Study"])

        LibraryOrganizer.assignBook(id: "k1", toFolderID: study.id, in: &books)
        LibraryOrganizer.assignBook(id: "k2", toFolderID: fiction.id, in: &books)

        let studyBooks = LibraryOrganizer.filter(books, folderID: study.id)
        #expect(studyBooks.map(\.id) == ["k1"])

        #expect(LibraryOrganizer.renameFolder(id: study.id, to: "Theology", in: &folders))
        #expect(folders.contains(where: { $0.id == study.id && $0.name == "Theology" }))

        // Persist & reload folders
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("seeker-folders-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: tempURL) }
        try LibraryOrganizer.saveFolders(folders, to: tempURL)
        let reloaded = LibraryOrganizer.loadFolders(from: tempURL)
        #expect(reloaded.count == 2)

        // Deleting folder clears book.folderID without deleting the book
        LibraryOrganizer.deleteFolder(id: study.id, from: &folders, clearingBooks: &books)
        #expect(folders.count == 1)
        #expect(books.first(where: { $0.id == "k1" })?.folderID == nil)
    }

    // MARK: - Final 4 Icons & Legacy Migration

    @Test func iconCatalogHasFourCuratedIconsAndMigratesDroppedIDs() {
        #expect(SeekerIconCatalog.allIDs.count == 4)
        #expect(SeekerIconCatalog.defaultID == "lens-dark")
        #expect(SeekerIconCatalog.allIDs == ["lens-dark", "lens-light", "flashlight-paper", "telescope-night"])
        #expect(SeekerIconCatalog.resolveID("flashlight-dark") == "flashlight-paper")
        #expect(SeekerIconCatalog.resolveID("telescope-dawn") == "telescope-night")
        #expect(SeekerIconCatalog.resolveID("nonexistent-icon") == "lens-dark")
    }
}
