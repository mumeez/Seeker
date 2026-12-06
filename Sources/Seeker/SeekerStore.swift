import Foundation
import SwiftUI
import AppKit
import UniformTypeIdentifiers

enum SeekerMode: String, Equatable {
    case editor
    case library
    case reader
}

// MARK: - Whimsical Scroll & Interactive Book Enums

enum ScrollPaperStyle: String, CaseIterable, Identifiable {
    case agedParchment = "Aged Parchment"
    case ivoryVellum = "Ivory Vellum"
    case botanicalSage = "Botanical Sage"
    case twilightScroll = "Twilight Ink"

    var id: String { rawValue }

    var paperColor: Color {
        switch self {
        case .agedParchment: return Color(hex: "#EADBC0")
        case .ivoryVellum: return Color(hex: "#F2EBD9")
        case .botanicalSage: return Color(hex: "#DFE3D5")
        case .twilightScroll: return Color(hex: "#211E1B")
        }
    }

    var edgeTint: Color {
        switch self {
        case .agedParchment: return Color(hex: "#B59260")
        case .ivoryVellum: return Color(hex: "#C9B99B")
        case .botanicalSage: return Color(hex: "#8E997F")
        case .twilightScroll: return Color(hex: "#0D0B09")
        }
    }

    var deskColor: Color {
        switch self {
        case .agedParchment: return Color(hex: "#2A221B")
        case .ivoryVellum: return Color(hex: "#312B24")
        case .botanicalSage: return Color(hex: "#232922")
        case .twilightScroll: return Color(hex: "#12100E")
        }
    }

    var inkHex: String {
        self == .twilightScroll ? "#DDD2BE" : "#261E16"
    }

    var isDark: Bool { self == .twilightScroll }

    var asSeekerTheme: SeekerTheme {
        SeekerTheme(
            id: "scroll-\(rawValue)",
            name: rawValue,
            subtitle: "Scroll",
            isDark: isDark,
            paperHex: self == .agedParchment ? "#EADBC0" : (self == .ivoryVellum ? "#F2EBD9" : (self == .botanicalSage ? "#DFE3D5" : "#211E1B")),
            surfaceHex: isDark ? "#2A2622" : "#E1D0B0",
            sidebarHex: isDark ? "#1B1815" : "#D9C7A6",
            borderHex: isDark ? "#3F372E" : "#BDA580",
            inkHex: inkHex,
            inkMutedHex: isDark ? "#9E917E" : "#6B5843",
            accentHex: isDark ? "#D9A45B" : "#7A451D",
            selectionHex: isDark ? "#3D3428" : "#D6BE96"
        )
    }
}

enum ScrollRollerFinish: String, CaseIterable, Identifiable {
    case walnutBrass = "Walnut & Brass"
    case oakCopper = "Oak & Copper"
    case obsidianSilver = "Obsidian & Silver"

    var id: String { rawValue }

    var woodColors: [Color] {
        switch self {
        case .walnutBrass: return [Color(hex: "#6B442A"), Color(hex: "#462A18"), Color(hex: "#2B180D")]
        case .oakCopper: return [Color(hex: "#A87C4F"), Color(hex: "#7D5733"), Color(hex: "#52371E")]
        case .obsidianSilver: return [Color(hex: "#45474B"), Color(hex: "#2A2B2E"), Color(hex: "#18191B")]
        }
    }

    var finialColors: [Color] {
        switch self {
        case .walnutBrass: return [Color(hex: "#E6C173"), Color(hex: "#B5893D"), Color(hex: "#7A5820")]
        case .oakCopper: return [Color(hex: "#E39B74"), Color(hex: "#B56A45"), Color(hex: "#784026")]
        case .obsidianSilver: return [Color(hex: "#D8DCE2"), Color(hex: "#9DA3AD"), Color(hex: "#606670")]
        }
    }
}

enum ScrollRuling: String, CaseIterable, Identifiable {
    case blank = "Blank"
    case lined = "Ruled"
    case dotted = "Dots"
    var id: String { rawValue }
}

enum BookBindingStyle: String, CaseIterable, Identifiable {
    case classicLeather = "Classic Leather"
    case linenCloth = "Linen Cloth"
    case forestHardcover = "Forest Cloth"
    case einkMinimal = "E-Ink Matte"

    var id: String { rawValue }

    var coverColors: [Color] {
        switch self {
        case .classicLeather: return [Color(hex: "#5E2B25"), Color(hex: "#411B17")]
        case .linenCloth: return [Color(hex: "#384A5C"), Color(hex: "#263442")]
        case .forestHardcover: return [Color(hex: "#2D4739"), Color(hex: "#1E3127")]
        case .einkMinimal: return [Color(hex: "#343531"), Color(hex: "#222320")]
        }
    }

    var foilColor: Color {
        switch self {
        case .classicLeather: return Color(hex: "#E4C580")
        case .linenCloth: return Color(hex: "#E8E2D4")
        case .forestHardcover: return Color(hex: "#DFC386")
        case .einkMinimal: return Color(hex: "#E8E5DC")
        }
    }

    var ribbonColor: Color {
        switch self {
        case .classicLeather: return Color(hex: "#9E2A2B")
        case .linenCloth: return Color(hex: "#B85D3B")
        case .forestHardcover: return Color(hex: "#A63D38")
        case .einkMinimal: return Color(hex: "#52534E")
        }
    }
}

struct ReaderPage: Identifiable, Hashable {
    let id: String
    let pageIndex: Int
    let blocks: [EPUBBlock]
}

struct NoteItem: Identifiable, Hashable {
    let url: URL
    let name: String
    let modified: Date
    let snippet: String

    var id: URL { url }
}

struct MarkdownHeading: Identifiable, Hashable {
    let id = UUID()
    let level: Int
    let title: String
    let lineIndex: Int
}

@Observable
final class SeekerStore {
    // Navigation & HUD state
    var mode: SeekerMode = .editor
    var showEditorSidebar: Bool = false
    var showReaderSidebar: Bool = false
    var showSettings: Bool = false
    var showMarkdownPreview: Bool = false

    // Whimsical Mode (Bottom-Right Button: Parchment Scroll in Editor, 3D Physical Book in Reader)
    var isWhimsicalMode: Bool = false
    var showWhimsicalControls: Bool = false

    // Scroll Mode Controls
    var scrollPaperStyle: ScrollPaperStyle = .agedParchment
    var scrollRollerFinish: ScrollRollerFinish = .walnutBrass
    var scrollRuling: ScrollRuling = .blank
    var scrollAgeVignette: Double = 0.55

    // Physical Book Mode Controls
    var bookBindingStyle: BookBindingStyle = .classicLeather
    var bookTwoPageSpread: Bool = true
    var bookFlipDuration: Double = 0.48
    var bookShadowIntensity: Double = 0.55
    var isBookCoverClosed: Bool = true

    // Theme & E-Ink Display Settings
    var theme: SeekerTheme = .cartaDay
    var appIcon: AppIconVariant = .flashlightDark
    var font: SeekerFont = .charter
    var fontSize: Double = 19.0
    var lineSpacing: Double = 1.62
    var columnWidth: Double = 680.0
    var paperWarmth: Double = 0.22
    var paperGrain: Double = 0.45
    var autoSave: Bool = true
    var readerPagedMode: Bool = true

    // Folders
    var notesFolderPath: String = "~/Documents/Seeker/Notes"
    var libraryFolderPath: String = "~/Documents/Seeker/Library"

    // Editor State — starts blank & ready for immediate typing
    var editorText: String = ""
    var activeNoteURL: URL? = nil
    var hasUnsavedChanges: Bool = false
    var notes: [NoteItem] = []
    var noteSearchQuery: String = ""
    var editorFocusTrigger: Int = 0
    var scrollToLineTrigger: Int? = nil

    // E-Reader / Library State
    var books: [BookRecord] = []
    var librarySearchQuery: String = ""
    var activeBook: BookRecord? = nil
    var activeChapters: [EPUBChapter] = []
    var currentChapterIndex: Int = 0
    var currentPageIndex: Int = 0
    var pageTurnAnimationNonce: Int = 0
    var lastTurnDirection: Int = 1 // +1 forward, -1 backward
    var isImportingBook: Bool = false
    var statusMessage: String? = nil

    private var autoSaveWorkItem: DispatchWorkItem?

    init() {
        applyConfig(SeekerConfig.load())
        loadNotesList()
        loadLibrary()
    }

    // MARK: - Config Persistence (Ghostty-style ~/.config/seeker/config)

    func applyConfig(_ cfg: SeekerConfig) {
        theme = SeekerTheme.find(id: cfg.themeID)
        appIcon = AppIconVariant(rawValue: cfg.appIconKey) ?? .flashlightDark
        font = SeekerFont(rawValue: cfg.fontKey) ?? .charter
        fontSize = cfg.fontSize
        lineSpacing = cfg.lineSpacing
        columnWidth = cfg.columnWidth
        paperWarmth = cfg.paperWarmth
        paperGrain = cfg.paperGrain
        notesFolderPath = cfg.notesFolder
        libraryFolderPath = cfg.libraryFolder
        autoSave = cfg.autoSave
        readerPagedMode = cfg.readerPagedMode
        appIcon.applyToDock()
    }

    func saveConfig() {
        let cfg = SeekerConfig(
            themeID: theme.id,
            appIconKey: appIcon.rawValue,
            fontKey: font.rawValue,
            fontSize: fontSize,
            lineSpacing: lineSpacing,
            columnWidth: columnWidth,
            paperWarmth: paperWarmth,
            paperGrain: paperGrain,
            notesFolder: notesFolderPath,
            libraryFolder: libraryFolderPath,
            autoSave: autoSave,
            readerPagedMode: readerPagedMode
        )
        cfg.save()
    }

    func reloadConfig() {
        applyConfig(SeekerConfig.load())
        loadNotesList()
        loadLibrary()
        flashStatus("Config reloaded")
    }

    func resetToDefaults() {
        let defaults = SeekerConfig()
        defaults.save()
        applyConfig(defaults)
        flashStatus("Reset to e-ink defaults")
    }

    func setTheme(_ newTheme: SeekerTheme) {
        theme = newTheme
        saveConfig()
    }

    func setAppIcon(_ variant: AppIconVariant) {
        appIcon = variant
        variant.applyToDock()
        saveConfig()
    }

    // MARK: - Mode Switching

    func toggleEditorAndReader() {
        showWhimsicalControls = false
        switch mode {
        case .editor:
            showEditorSidebar = false
            mode = (activeBook != nil && !activeChapters.isEmpty) ? .reader : .library
        case .library, .reader:
            showReaderSidebar = false
            mode = .editor
            editorFocusTrigger += 1
        }
    }

    func toggleWhimsicalMode() {
        isWhimsicalMode.toggle()
        if !isWhimsicalMode {
            showWhimsicalControls = false
        } else if mode == .reader {
            // Start with the interactive closed book cover when entering Physical Book mode
            isBookCoverClosed = true
        }
    }

    func openLibrary() {
        showReaderSidebar = false
        showWhimsicalControls = false
        mode = .library
    }

    // MARK: - Notes / Markdown Editor

    var notesDirectoryURL: URL {
        SeekerConfig.resolveDirectory(notesFolderPath)
    }

    var filteredNotes: [NoteItem] {
        let q = noteSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return notes }
        return notes.filter {
            $0.name.lowercased().contains(q) || $0.snippet.lowercased().contains(q)
        }
    }

    var activeNoteTitle: String {
        if let url = activeNoteURL {
            return url.deletingPathExtension().lastPathComponent
        }
        let firstLine = editorText
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { !$0.isEmpty } ?? ""
        if !firstLine.isEmpty {
            return firstLine.replacingOccurrences(of: #"^#+\s*"#, with: "", options: .regularExpression)
        }
        return "Untitled"
    }

    var wordCount: Int {
        editorText.split { $0.isWhitespace || $0.isNewline }.count
    }

    var readingTimeMinutes: Int {
        max(1, Int(ceil(Double(wordCount) / 220.0)))
    }

    var documentHeadings: [MarkdownHeading] {
        let lines = editorText.components(separatedBy: .newlines)
        var headings: [MarkdownHeading] = []
        for (idx, raw) in lines.enumerated() {
            let trimmed = raw.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("### ") {
                headings.append(MarkdownHeading(level: 3, title: String(trimmed.dropFirst(4)), lineIndex: idx))
            } else if trimmed.hasPrefix("## ") {
                headings.append(MarkdownHeading(level: 2, title: String(trimmed.dropFirst(3)), lineIndex: idx))
            } else if trimmed.hasPrefix("# ") {
                headings.append(MarkdownHeading(level: 1, title: String(trimmed.dropFirst(2)), lineIndex: idx))
            }
        }
        return headings
    }

    func loadNotesList() {
        let dir = notesDirectoryURL
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: [.contentModificationDateKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else {
            notes = []
            return
        }

        let allowed = Set(["md", "markdown", "txt"])
        var items: [NoteItem] = []
        for url in urls where allowed.contains(url.pathExtension.lowercased()) {
            let vals = try? url.resourceValues(forKeys: [.contentModificationDateKey])
            let mod = vals?.contentModificationDate ?? Date.distantPast
            let text = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
            let snippet = text
                .components(separatedBy: .newlines)
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .first { !$0.isEmpty } ?? "Empty note"
            items.append(NoteItem(
                url: url,
                name: url.deletingPathExtension().lastPathComponent,
                modified: mod,
                snippet: String(snippet.prefix(80))
            ))
        }
        notes = items.sorted { $0.modified > $1.modified }
    }

    func newBlankNote() {
        if hasUnsavedChanges, activeNoteURL != nil {
            saveActiveNote()
        }
        activeNoteURL = nil
        editorText = ""
        hasUnsavedChanges = false
        showMarkdownPreview = false
        mode = .editor
        editorFocusTrigger += 1
    }

    func openNote(_ note: NoteItem) {
        if hasUnsavedChanges, activeNoteURL != nil {
            saveActiveNote()
        }
        if let content = try? String(contentsOf: note.url, encoding: .utf8) {
            activeNoteURL = note.url
            editorText = content
            hasUnsavedChanges = false
            mode = .editor
            editorFocusTrigger += 1
        }
    }

    func editorDidChange(_ newText: String) {
        editorText = newText
        hasUnsavedChanges = true

        guard autoSave, activeNoteURL != nil else { return }
        autoSaveWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            self?.saveActiveNote(silent: true)
        }
        autoSaveWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: item)
    }

    func saveActiveNote(silent: Bool = false) {
        if let url = activeNoteURL {
            do {
                try editorText.write(to: url, atomically: true, encoding: .utf8)
                hasUnsavedChanges = false
                loadNotesList()
                if !silent { flashStatus("Saved \(url.lastPathComponent)") }
            } catch {
                flashStatus("Save failed: \(error.localizedDescription)")
            }
            return
        }

        let sanitized = sanitizeFilename(activeNoteTitle)
        let baseName = sanitized.isEmpty || sanitized == "Untitled"
            ? "Note-\(Self.fileDateFormatter.string(from: Date()))"
            : sanitized
        var target = notesDirectoryURL.appendingPathComponent("\(baseName).md")
        var counter = 2
        while FileManager.default.fileExists(atPath: target.path) {
            target = notesDirectoryURL.appendingPathComponent("\(baseName) \(counter).md")
            counter += 1
        }

        do {
            try editorText.write(to: target, atomically: true, encoding: .utf8)
            activeNoteURL = target
            hasUnsavedChanges = false
            loadNotesList()
            if !silent { flashStatus("Saved \(target.lastPathComponent)") }
        } catch {
            flashStatus("Save failed: \(error.localizedDescription)")
        }
    }

    func saveActiveNoteAs() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText, .plainText]
        panel.directoryURL = notesDirectoryURL
        panel.nameFieldStringValue = "\(sanitizeFilename(activeNoteTitle)).md"
        panel.canCreateDirectories = true

        if panel.runModal() == .OK, let url = panel.url {
            do {
                try editorText.write(to: url, atomically: true, encoding: .utf8)
                activeNoteURL = url
                hasUnsavedChanges = false
                loadNotesList()
                flashStatus("Saved as \(url.lastPathComponent)")
            } catch {
                flashStatus("Save failed: \(error.localizedDescription)")
            }
        }
    }

    func openExternalMarkdownFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText, .plainText]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        if panel.runModal() == .OK, let url = panel.url {
            if let content = try? String(contentsOf: url, encoding: .utf8) {
                activeNoteURL = url
                editorText = content
                hasUnsavedChanges = false
                mode = .editor
                editorFocusTrigger += 1
            }
        }
    }

    func chooseNotesFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        if panel.runModal() == .OK, let url = panel.url {
            notesFolderPath = url.path
            saveConfig()
            loadNotesList()
            flashStatus("Notes folder updated")
        }
    }

    func deleteNote(_ note: NoteItem) {
        do {
            try FileManager.default.trashItem(at: note.url, resultingItemURL: nil)
            if activeNoteURL == note.url {
                activeNoteURL = nil
                editorText = ""
                hasUnsavedChanges = false
            }
            loadNotesList()
            flashStatus("Moved \(note.name) to Trash")
        } catch {
            flashStatus("Could not delete note")
        }
    }

    // MARK: - EPUB Library & Reader

    var libraryDirectoryURL: URL {
        SeekerConfig.resolveDirectory(libraryFolderPath)
    }

    private var libraryIndexURL: URL {
        libraryDirectoryURL.appendingPathComponent("library.json")
    }

    var filteredBooks: [BookRecord] {
        let q = librarySearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return books }
        return books.filter {
            $0.title.lowercased().contains(q) || $0.author.lowercased().contains(q)
        }
    }

    func loadLibrary() {
        guard let data = try? Data(contentsOf: libraryIndexURL),
              let decoded = try? JSONDecoder().decode([BookRecord].self, from: data) else {
            books = []
            return
        }
        books = decoded.sorted { ($0.lastOpened ?? $0.dateAdded) > ($1.lastOpened ?? $1.dateAdded) }
    }

    func saveLibraryIndex() {
        if let data = try? JSONEncoder().encode(books) {
            try? data.write(to: libraryIndexURL, options: .atomic)
        }
    }

    func coverImage(for book: BookRecord) -> NSImage? {
        guard let name = book.coverFileName else { return nil }
        let url = libraryDirectoryURL.appendingPathComponent("Covers/\(name)")
        return NSImage(contentsOf: url)
    }

    func promptAddBooks() {
        let panel = NSOpenPanel()
        var types: [UTType] = []
        if let epub = UTType(filenameExtension: "epub") { types.append(epub) }
        types.append(.plainText)
        panel.allowedContentTypes = types
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false

        if panel.runModal() == .OK {
            importBooks(from: panel.urls)
        }
    }

    func importBooks(from urls: [URL]) {
        let validURLs = urls.filter { ["epub", "txt", "md"].contains($0.pathExtension.lowercased()) }
        guard !validURLs.isEmpty else { return }

        isImportingBook = true
        let libDir = libraryDirectoryURL
        let coversDir = libDir.appendingPathComponent("Covers", isDirectory: true)
        try? FileManager.default.createDirectory(at: coversDir, withIntermediateDirectories: true)

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            var added: [BookRecord] = []
            for sourceURL in validURLs {
                let id = UUID().uuidString
                let ext = sourceURL.pathExtension.lowercased()
                let destFileName = "\(id).\(ext)"
                let destURL = libDir.appendingPathComponent(destFileName)

                do {
                    try FileManager.default.copyItem(at: sourceURL, to: destURL)
                    if ext == "epub" {
                        let parsed = try EPUBParser.parse(epubURL: destURL)
                        var coverFileName: String? = nil
                        if let coverData = parsed.coverImageData {
                            let cName = "\(id).img"
                            try? coverData.write(to: coversDir.appendingPathComponent(cName))
                            coverFileName = cName
                        }
                        added.append(BookRecord(
                            id: id,
                            title: parsed.title,
                            author: parsed.author,
                            epubFileName: destFileName,
                            coverFileName: coverFileName,
                            dateAdded: Date(),
                            lastOpened: nil,
                            currentChapterIndex: 0,
                            currentPageIndex: 0,
                            totalChapters: max(1, parsed.chapters.count),
                            scrollFraction: 0.0,
                            bookmarks: []
                        ))
                    } else {
                        let title = sourceURL.deletingPathExtension().lastPathComponent
                        added.append(BookRecord(
                            id: id,
                            title: title,
                            author: "Text Document",
                            epubFileName: destFileName,
                            coverFileName: nil,
                            dateAdded: Date(),
                            lastOpened: nil,
                            currentChapterIndex: 0,
                            currentPageIndex: 0,
                            totalChapters: 1,
                            scrollFraction: 0.0,
                            bookmarks: []
                        ))
                    }
                } catch {
                    continue
                }
            }

            DispatchQueue.main.async {
                guard let self else { return }
                self.isImportingBook = false
                if !added.isEmpty {
                    self.books.insert(contentsOf: added, at: 0)
                    self.saveLibraryIndex()
                    self.flashStatus("Added \(added.count) \(added.count == 1 ? "book" : "books")")
                } else {
                    self.flashStatus("Could not import selected file")
                }
            }
        }
    }

    func openBook(_ book: BookRecord) {
        let fileURL = libraryDirectoryURL.appendingPathComponent(book.epubFileName)
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            flashStatus("Book file missing from library")
            return
        }

        let ext = fileURL.pathExtension.lowercased()
        let chapters: [EPUBChapter]
        if ext == "epub" {
            do {
                let parsed = try EPUBParser.parse(epubURL: fileURL)
                chapters = parsed.chapters
            } catch {
                flashStatus("Could not open EPUB: \(error.localizedDescription)")
                return
            }
        } else {
            let text = (try? String(contentsOf: fileURL, encoding: .utf8)) ?? ""
            let paras = text.components(separatedBy: "\n\n").enumerated().map { idx, p in
                EPUBBlock.paragraph(id: "txt-\(idx)", text: p.trimmingCharacters(in: .whitespacesAndNewlines))
            }
            chapters = [EPUBChapter(id: "txt-0", index: 0, title: book.title, href: "", blocks: paras)]
        }

        var updated = book
        updated.lastOpened = Date()
        updated.totalChapters = max(1, chapters.count)
        let safeChapter = min(max(book.currentChapterIndex, 0), max(0, chapters.count - 1))
        updated.currentChapterIndex = safeChapter

        if let idx = books.firstIndex(where: { $0.id == book.id }) {
            books[idx] = updated
            saveLibraryIndex()
        }

        activeBook = updated
        activeChapters = chapters
        currentChapterIndex = safeChapter
        let pages = pagesForChapter(safeChapter)
        currentPageIndex = min(max(book.currentPageIndex, 0), max(0, pages.count - 1))
        isBookCoverClosed = isWhimsicalMode
        showReaderSidebar = false
        mode = .reader
    }

    // MARK: - Pagination Engine (Consistent Across E-Ink Paged & Physical Book Modes)

    var currentChapter: EPUBChapter? {
        guard activeChapters.indices.contains(currentChapterIndex) else { return nil }
        return activeChapters[currentChapterIndex]
    }

    var currentChapterPages: [ReaderPage] {
        pagesForChapter(currentChapterIndex)
    }

    func pagesForChapter(_ chapterIndex: Int, charsPerPageOverride: Int? = nil) -> [ReaderPage] {
        guard activeChapters.indices.contains(chapterIndex) else { return [] }
        let chapter = activeChapters[chapterIndex]

        // Scale page budget cleanly with font size, line spacing, and book spread vs single page
        let scaleFactor = (19.0 / max(13.0, fontSize)) * (1.62 / max(1.2, lineSpacing))
        let baseBudget = (isWhimsicalMode && bookTwoPageSpread) ? 920.0 : 1450.0
        let charBudget = charsPerPageOverride ?? max(420, Int((baseBudget * scaleFactor).rounded()))

        var pages: [ReaderPage] = []
        var currentBlocks: [EPUBBlock] = []
        var currentChars = 0

        func flushPage() {
            guard !currentBlocks.isEmpty else { return }
            pages.append(ReaderPage(
                id: "ch\(chapterIndex)-p\(pages.count)",
                pageIndex: pages.count,
                blocks: currentBlocks
            ))
            currentBlocks = []
            currentChars = 0
        }

        for block in chapter.blocks {
            let weight: Int
            switch block {
            case .heading(_, _, let t): weight = t.count + 160
            case .paragraph(_, let t): weight = t.count + 70
            case .quote(_, let t): weight = t.count + 90
            case .divider: weight = 80
            }

            if !currentBlocks.isEmpty && (currentChars + weight > charBudget) {
                flushPage()
            }

            // If a single massive paragraph exceeds budget, split gently on sentences
            if case .paragraph(let id, let text) = block, text.count > charBudget + 260 {
                let chunks = splitLongParagraph(text, maxChars: charBudget)
                for (ci, chunk) in chunks.enumerated() {
                    if !currentBlocks.isEmpty && currentChars + chunk.count > charBudget {
                        flushPage()
                    }
                    currentBlocks.append(.paragraph(id: "\(id)-s\(ci)", text: chunk))
                    currentChars += chunk.count + 60
                }
            } else {
                currentBlocks.append(block)
                currentChars += weight
            }
        }
        flushPage()

        if pages.isEmpty {
            pages.append(ReaderPage(id: "ch\(chapterIndex)-empty", pageIndex: 0, blocks: []))
        }
        return pages
    }

    private func splitLongParagraph(_ text: String, maxChars: Int) -> [String] {
        let words = text.split(separator: " ")
        var chunks: [String] = []
        var current = ""
        for w in words {
            if current.count + w.count + 1 > maxChars && !current.isEmpty {
                chunks.append(current)
                current = String(w)
            } else {
                current = current.isEmpty ? String(w) : "\(current) \(w)"
            }
        }
        if !current.isEmpty { chunks.append(current) }
        return chunks
    }

    func nextPage(step: Int = 1) {
        if isWhimsicalMode && isBookCoverClosed {
            isBookCoverClosed = false
            return
        }
        let pages = currentChapterPages
        if currentPageIndex + step < pages.count {
            lastTurnDirection = 1
            currentPageIndex += step
            pageTurnAnimationNonce += 1
            persistCurrentPosition(pagesCount: pages.count)
        } else if currentChapterIndex + 1 < activeChapters.count {
            lastTurnDirection = 1
            currentChapterIndex += 1
            currentPageIndex = 0
            pageTurnAnimationNonce += 1
            persistCurrentPosition(pagesCount: currentChapterPages.count)
        }
    }

    func previousPage(step: Int = 1) {
        if isWhimsicalMode && isBookCoverClosed { return }

        if currentPageIndex - step >= 0 {
            lastTurnDirection = -1
            currentPageIndex -= step
            pageTurnAnimationNonce += 1
            persistCurrentPosition(pagesCount: currentChapterPages.count)
        } else if currentPageIndex > 0 {
            lastTurnDirection = -1
            currentPageIndex = 0
            pageTurnAnimationNonce += 1
            persistCurrentPosition(pagesCount: currentChapterPages.count)
        } else if currentChapterIndex > 0 {
            lastTurnDirection = -1
            currentChapterIndex -= 1
            let prevPages = currentChapterPages
            let lastIdx = max(0, prevPages.count - 1)
            currentPageIndex = (step == 2 && lastIdx % 2 == 1) ? max(0, lastIdx - 1) : lastIdx
            pageTurnAnimationNonce += 1
            persistCurrentPosition(pagesCount: prevPages.count)
        } else if isWhimsicalMode {
            isBookCoverClosed = true
        }
    }

    func selectChapter(_ index: Int, pageIndex: Int = 0) {
        guard !activeChapters.isEmpty else { return }
        let clampedChapter = min(max(index, 0), activeChapters.count - 1)
        currentChapterIndex = clampedChapter
        let pages = pagesForChapter(clampedChapter)
        currentPageIndex = min(max(pageIndex, 0), max(0, pages.count - 1))
        isBookCoverClosed = false
        persistCurrentPosition(pagesCount: pages.count)
    }

    func nextChapter() {
        guard currentChapterIndex + 1 < activeChapters.count else { return }
        selectChapter(currentChapterIndex + 1, pageIndex: 0)
    }

    func previousChapter() {
        guard currentChapterIndex > 0 else { return }
        selectChapter(currentChapterIndex - 1, pageIndex: 0)
    }

    private func persistCurrentPosition(pagesCount: Int) {
        let frac = pagesCount > 0 ? Double(currentPageIndex) / Double(pagesCount) : 0.0
        updateActiveBookProgress(chapterIndex: currentChapterIndex, pageIndex: currentPageIndex, scrollFraction: frac)
    }

    func updateActiveBookProgress(chapterIndex: Int, pageIndex: Int = 0, scrollFraction: Double) {
        guard var book = activeBook else { return }
        book.currentChapterIndex = chapterIndex
        book.currentPageIndex = pageIndex
        book.scrollFraction = min(max(scrollFraction, 0.0), 1.0)
        book.lastOpened = Date()
        activeBook = book
        if let idx = books.firstIndex(where: { $0.id == book.id }) {
            books[idx] = book
            saveLibraryIndex()
        }
    }

    // MARK: - Bookmarks

    var isCurrentPageBookmarked: Bool {
        guard let book = activeBook else { return false }
        return book.bookmarks.contains {
            $0.chapterIndex == currentChapterIndex && $0.pageIndex == currentPageIndex
        }
    }

    func toggleBookmarkForCurrentPage() {
        guard var book = activeBook else { return }
        if let existingIdx = book.bookmarks.firstIndex(where: {
            $0.chapterIndex == currentChapterIndex && $0.pageIndex == currentPageIndex
        }) {
            book.bookmarks.remove(at: existingIdx)
            flashStatus("Bookmark removed")
        } else {
            let pages = currentChapterPages
            let snippet = pages.indices.contains(currentPageIndex)
                ? firstTextSnippet(in: pages[currentPageIndex].blocks)
                : (currentChapter?.title ?? "Page \(currentPageIndex + 1)")
            let bm = BookBookmark(
                id: UUID().uuidString,
                chapterIndex: currentChapterIndex,
                pageIndex: currentPageIndex,
                chapterTitle: currentChapter?.title ?? "Chapter \(currentChapterIndex + 1)",
                snippet: snippet,
                dateCreated: Date()
            )
            book.bookmarks.insert(bm, at: 0)
            flashStatus("Page bookmarked")
        }

        activeBook = book
        if let idx = books.firstIndex(where: { $0.id == book.id }) {
            books[idx] = book
            saveLibraryIndex()
        }
    }

    func removeBookmark(_ bookmark: BookBookmark) {
        guard var book = activeBook else { return }
        book.bookmarks.removeAll { $0.id == bookmark.id }
        activeBook = book
        if let idx = books.firstIndex(where: { $0.id == book.id }) {
            books[idx] = book
            saveLibraryIndex()
        }
    }

    func jumpToBookmark(_ bookmark: BookBookmark) {
        selectChapter(bookmark.chapterIndex, pageIndex: bookmark.pageIndex)
    }

    private func firstTextSnippet(in blocks: [EPUBBlock]) -> String {
        for b in blocks {
            switch b {
            case .heading(_, _, let t), .paragraph(_, let t), .quote(_, let t):
                let clean = t.trimmingCharacters(in: .whitespacesAndNewlines)
                if !clean.isEmpty { return String(clean.prefix(70)) }
            case .divider:
                continue
            }
        }
        return "Bookmarked page"
    }

    func removeBook(_ book: BookRecord) {
        let epubURL = libraryDirectoryURL.appendingPathComponent(book.epubFileName)
        try? FileManager.default.removeItem(at: epubURL)
        if let cover = book.coverFileName {
            try? FileManager.default.removeItem(at: libraryDirectoryURL.appendingPathComponent("Covers/\(cover)"))
        }
        books.removeAll { $0.id == book.id }
        if activeBook?.id == book.id {
            activeBook = nil
            activeChapters = []
            if mode == .reader { mode = .library }
        }
        saveLibraryIndex()
        flashStatus("Removed \(book.title)")
    }

    // MARK: - Helpers

    func flashStatus(_ message: String) {
        statusMessage = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { [weak self] in
            if self?.statusMessage == message {
                self?.statusMessage = nil
            }
        }
    }

    private func sanitizeFilename(_ raw: String) -> String {
        let invalid = CharacterSet(charactersIn: "/:\\?%*|\"<>")
        let cleaned = raw.components(separatedBy: invalid).joined(separator: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return String(cleaned.prefix(64))
    }

    private static let fileDateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd-HHmm"
        return df
    }()
}
