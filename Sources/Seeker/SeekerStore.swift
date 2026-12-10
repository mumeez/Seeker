import Foundation
import SwiftUI
import AppKit
import UniformTypeIdentifiers
import SeekerCore

enum SeekerMode: String, Equatable {
    case editor
    case library
    case reader
    case bible
}

enum LibraryFormatFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case epub = "EPUB"
    case pdf = "PDF"
    case txt = "TXT"

    var id: String { rawValue }

    func matches(_ book: BookRecord) -> Bool {
        switch self {
        case .all: return true
        case .epub: return book.fileExtension == "epub"
        case .pdf: return book.fileExtension == "pdf"
        case .txt: return book.fileExtension == "txt" || book.fileExtension == "md"
        }
    }
}

// MARK: - Mechanical Typewriter & Interactive Book Enums

enum TypewriterModel: String, CaseIterable, Identifiable {
    case classic1910s = "classic1910s"
    case retro1980s = "retro1980s"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .classic1910s: return "1910s Classic Black"
        case .retro1980s: return "1980s Retro Cream"
        }
    }

    var badgeText: String {
        switch self {
        case .classic1910s: return "SEEKER  NO. 5  ·  1914"
        case .retro1980s: return "SEEKER  WRITER  84"
        }
    }

    var deskColor: Color {
        switch self {
        case .classic1910s: return Color(hex: "#261E18")
        case .retro1980s: return Color(hex: "#2B2D30")
        }
    }

    var paperColor: Color {
        switch self {
        case .classic1910s: return Color(hex: "#F3EBD8")
        case .retro1980s: return Color(hex: "#F7F6F0")
        }
    }

    var paperHex: String {
        switch self {
        case .classic1910s: return "#F3EBD8"
        case .retro1980s: return "#F7F6F0"
        }
    }

    var inkHex: String {
        switch self {
        case .classic1910s: return "#1E1A16"
        case .retro1980s: return "#1D2024"
        }
    }

    var asSeekerTheme: SeekerTheme {
        SeekerTheme(
            id: "typewriter-\(rawValue)",
            name: displayName,
            subtitle: "Typewriter",
            isDark: false,
            paperHex: paperHex,
            surfaceHex: self == .classic1910s ? "#EAE0CA" : "#ECEBE4",
            sidebarHex: self == .classic1910s ? "#DFD4BC" : "#E3E1D8",
            borderHex: self == .classic1910s ? "#C7B899" : "#CCCAC0",
            inkHex: inkHex,
            inkMutedHex: self == .classic1910s ? "#6A5D4B" : "#5F6368",
            accentHex: self == .classic1910s ? "#8B5E2A" : "#D95D24",
            selectionHex: self == .classic1910s ? "#DDD0B4" : "#D8DEE6"
        )
    }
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
    let fullContent: String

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

    // Whimsical Mode (Bottom-Right Button: Mechanical Typewriter in Editor, 3D Physical Book in Reader)
    var isWhimsicalMode: Bool = false
    var showWhimsicalControls: Bool = false

    // Mechanical Typewriter Controls
    var typewriterModel: TypewriterModel = .classic1910s
    var typewriterSoundEnabled: Bool = true
    var typewriterHapticsEnabled: Bool = true
    var typewriterVolume: Double = 0.82
    var typewriterLastKey: String = ""
    var typewriterKeyNonce: Int = 0
    var typewriterCarriageReturnNonce: Int = 0
    var typewriterColumnCount: Int = 0

    // Physical Book Mode Controls
    var bookBindingStyle: BookBindingStyle = .classicLeather
    var bookTwoPageSpread: Bool = true
    var bookFlipDuration: Double = 0.48
    var bookShadowIntensity: Double = 0.55
    var isBookCoverClosed: Bool = true

    // Theme & E-Ink Display Settings
    var theme: SeekerTheme = .cartaDay
    var appIcon: AppIconVariant = .lensDark
    var font: SeekerFont = .charter
    var fontSize: Double = 19.0
    var lineSpacing: Double = 1.62
    var columnWidth: Double = 920.0
    var paperWarmth: Double = 0.22
    var paperGrain: Double = 0.45
    var autoSave: Bool = true
    var readerPagedMode: Bool = true
    var showBibleTab: Bool = true

    // Folders
    var notesFolderPath: String = "~/Documents/Seeker/Notes"
    var libraryFolderPath: String = "~/Documents/Seeker/Library"
    var linkedBooksFolderPath: String = ""
    var lastOpenedBookID: String = ""

    // In-Book Search
    var bookSearchQuery: String = ""

    // Remember mode before entering Bible Mode
    var previousModeBeforeBible: SeekerMode = .editor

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
    var bookFolders: [BookFolder] = []
    var selectedFolderID: String? = nil
    var librarySearchQuery: String = ""
    var librarySortOrder: LibrarySortOrder = .recent
    var librarySortAscending: Bool = false
    var libraryFormatFilter: LibraryFormatFilter = .all
    var missingLinkedBookIDs: Set<String> = []
    var showMissingLinkedBooksBanner: Bool = true
    var activeBook: BookRecord? = nil
    var activeChapters: [EPUBChapter] = []
    var currentChapterIndex: Int = 0
    var currentPageIndex: Int = 0
    var pageTurnAnimationNonce: Int = 0
    var lastTurnDirection: Int = 1 // +1 forward, -1 backward
    var isImportingBook: Bool = false
    var importProgressText: String? = nil
    var importProcessedCount: Int = 0
    var importTotalCount: Int = 0
    var importFailedCount: Int = 0
    var lastImportSummary: String? = nil
    var statusMessage: String? = nil

    private var autoSaveWorkItem: DispatchWorkItem?
    private var libraryLoadFailed: Bool = false
    private var importTask: Task<Void, Never>? = nil
    private let coverImageCache: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.countLimit = 250
        return cache
    }()

    init() {
        applyConfig(SeekerConfig.load())
        loadNotesList()
        loadLibrary()
        if !linkedBooksFolderPath.isEmpty {
            rescanLinkedBooksFolder(silent: true)
        }
    }

    // MARK: - Config Persistence (Ghostty-style ~/.config/seeker/config)

    func applyConfig(_ cfg: SeekerConfig) {
        theme = SeekerTheme.find(id: cfg.themeID)
        appIcon = AppIconVariant.find(id: cfg.appIconKey)
        font = SeekerFont(rawValue: cfg.fontKey) ?? .charter
        fontSize = cfg.fontSize
        lineSpacing = cfg.lineSpacing
        columnWidth = cfg.columnWidth
        paperWarmth = cfg.paperWarmth
        paperGrain = cfg.paperGrain
        notesFolderPath = cfg.notesFolder
        libraryFolderPath = cfg.libraryFolder
        linkedBooksFolderPath = cfg.linkedBooksFolder
        lastOpenedBookID = cfg.lastOpenedBookID
        typewriterModel = TypewriterModel(rawValue: cfg.typewriterModel) ?? .classic1910s
        typewriterSoundEnabled = cfg.typewriterSoundEnabled
        typewriterHapticsEnabled = cfg.typewriterHapticsEnabled
        autoSave = cfg.autoSave
        readerPagedMode = cfg.readerPagedMode
        showBibleTab = cfg.showBibleTab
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
            linkedBooksFolder: linkedBooksFolderPath,
            lastOpenedBookID: lastOpenedBookID,
            typewriterModel: typewriterModel.rawValue,
            typewriterSoundEnabled: typewriterSoundEnabled,
            typewriterHapticsEnabled: typewriterHapticsEnabled,
            autoSave: autoSave,
            readerPagedMode: readerPagedMode,
            showBibleTab: showBibleTab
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
        case .editor, .bible:
            showEditorSidebar = false
            if activeBook != nil && !activeChapters.isEmpty {
                mode = .reader
            } else if let last = lastOpenedBook {
                openBook(last)
            } else {
                mode = .library
            }
        case .library, .reader:
            showReaderSidebar = false
            mode = .editor
            editorFocusTrigger += 1
        }
    }

    func toggleBibleMode() {
        showWhimsicalControls = false
        if mode == .bible {
            mode = previousModeBeforeBible == .bible ? .editor : previousModeBeforeBible
            if mode == .editor { editorFocusTrigger += 1 }
        } else {
            previousModeBeforeBible = mode
            showEditorSidebar = false
            showReaderSidebar = false
            mode = .bible
        }
    }

    var lastOpenedBook: BookRecord? {
        if !lastOpenedBookID.isEmpty, let match = books.first(where: { $0.id == lastOpenedBookID }) {
            return match
        }
        return books.first { $0.lastOpened != nil }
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
            $0.name.lowercased().contains(q)
                || $0.snippet.lowercased().contains(q)
                || $0.fullContent.lowercased().contains(q)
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
                snippet: String(snippet.prefix(80)),
                fullContent: text
            ))
        }
        notes = items.sorted { $0.modified > $1.modified }
    }

    func flushPendingNoteSaveIfNeeded(silent: Bool = true) {
        autoSaveWorkItem?.cancel()
        autoSaveWorkItem = nil
        guard hasUnsavedChanges else { return }
        let hasContent = !editorText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        if activeNoteURL != nil || hasContent {
            saveActiveNote(silent: silent)
        }
    }

    func newBlankNote() {
        flushPendingNoteSaveIfNeeded(silent: true)
        activeNoteURL = nil
        editorText = ""
        hasUnsavedChanges = false
        showMarkdownPreview = false
        mode = .editor
        editorFocusTrigger += 1
    }

    func openNote(_ note: NoteItem) {
        flushPendingNoteSaveIfNeeded(silent: true)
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

        let hasContent = !newText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        guard autoSave, activeNoteURL != nil || hasContent else { return }
        autoSaveWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            self?.saveActiveNote(silent: true)
        }
        autoSaveWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: item)
    }

    func saveActiveNote(silent: Bool = false) {
        autoSaveWorkItem?.cancel()
        autoSaveWorkItem = nil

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

        let sanitized = LibraryIndexCodec.sanitizeFilename(activeNoteTitle)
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
        autoSaveWorkItem?.cancel()
        autoSaveWorkItem = nil

        let panel = NSSavePanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText, .plainText]
        panel.directoryURL = notesDirectoryURL
        panel.nameFieldStringValue = "\(LibraryIndexCodec.sanitizeFilename(activeNoteTitle)).md"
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
            openMarkdownFile(at: url)
        }
    }

    func openMarkdownFile(at url: URL) {
        guard let content = (try? String(contentsOf: url, encoding: .utf8))
            ?? (try? String(contentsOf: url, encoding: .isoLatin1)) else {
            flashStatus("Could not read \(url.lastPathComponent)")
            return
        }
        flushPendingNoteSaveIfNeeded(silent: true)
        activeNoteURL = url
        editorText = content
        hasUnsavedChanges = false
        showMarkdownPreview = false
        mode = .editor
        editorFocusTrigger += 1
        flashStatus("Opened \(url.lastPathComponent)")
    }

    /// Handles files opened from Finder (double-click, Open With, or Dock drag-and-drop).
    func handleExternalOpenURLs(_ urls: [URL]) {
        guard !urls.isEmpty else { return }

        let bookExts: Set<String> = ["epub", "pdf"]
        let textExts: Set<String> = ["md", "markdown", "txt"]

        var bookURLs: [URL] = []
        var textURLs: [URL] = []

        for url in urls {
            let ext = url.pathExtension.lowercased()
            if bookExts.contains(ext) {
                bookURLs.append(url)
            } else if textExts.contains(ext) {
                textURLs.append(url)
            }
        }

        if let firstBookURL = bookURLs.first {
            openExternalBook(at: firstBookURL)
            if bookURLs.count > 1 {
                importBooks(from: Array(bookURLs.dropFirst()), copyFiles: true)
            }
            return
        }

        if let firstTextURL = textURLs.first {
            openMarkdownFile(at: firstTextURL)
        }
    }

    private func openExternalBook(at url: URL) {
        let targetPath = url.standardizedFileURL.resolvingSymlinksInPath().path

        // 1. If the book is already in the library, open it directly
        if let existing = books.first(where: { book in
            let resolvedPath = resolvedBookURL(for: book).standardizedFileURL.resolvingSymlinksInPath().path
            if resolvedPath == targetPath { return true }
            if let src = book.sourceFilePath,
               URL(fileURLWithPath: src).standardizedFileURL.resolvingSymlinksInPath().path == targetPath {
                return true
            }
            if let ext = book.externalFilePath,
               URL(fileURLWithPath: ext).standardizedFileURL.resolvingSymlinksInPath().path == targetPath {
                return true
            }
            return false
        }) {
            openBook(existing)
            return
        }

        // 2. Otherwise import into Seeker's library and immediately open in the E-Reader
        let libDir = libraryDirectoryURL
        let coversDir = libDir.appendingPathComponent("Covers", isDirectory: true)
        Task { @MainActor [weak self] in
            var importedFirst: BookRecord? = nil
            let captureBatch: @MainActor ([BookRecord], LibraryImportProgress) -> Void = { batch, _ in
                if importedFirst == nil {
                    importedFirst = batch.first
                }
            }
            _ = await Task.detached(priority: .userInitiated) {
                await LibraryImporter.importBatch(
                    urls: [url],
                    libraryDir: libDir,
                    coversDir: coversDir,
                    copyFiles: true
                ) { batch, progress in
                    await captureBatch(batch, progress)
                }
            }.value

            guard let self else { return }
            if let record = importedFirst {
                self.books.insert(record, at: 0)
                self.saveLibraryIndex()
                self.openBook(record)
            } else {
                self.flashStatus("Could not open \(url.lastPathComponent)")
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
            if activeNoteURL == note.url {
                autoSaveWorkItem?.cancel()
                autoSaveWorkItem = nil
            }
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

    private var libraryFoldersURL: URL {
        libraryDirectoryURL.appendingPathComponent("folders.json")
    }

    var filteredBooks: [BookRecord] {
        let formatMatched = books.filter { libraryFormatFilter.matches($0) }
        let folderAndSearchMatched = LibraryOrganizer.filter(
            formatMatched,
            folderID: selectedFolderID,
            searchQuery: librarySearchQuery
        )
        return LibraryOrganizer.sort(
            folderAndSearchMatched,
            by: librarySortOrder,
            ascending: librarySortAscending
        )
    }

    func setLibrarySortOrder(_ order: LibrarySortOrder) {
        if librarySortOrder == order {
            librarySortAscending.toggle()
        } else {
            librarySortOrder = order
            librarySortAscending = order.defaultAscending
        }
    }

    func bookCount(inFolderID folderID: String?) -> Int {
        guard let folderID else { return books.count }
        return books.filter { $0.folderID == folderID }.count
    }

    @discardableResult
    func createBookFolder(named name: String) -> BookFolder? {
        guard let folder = LibraryOrganizer.createFolder(named: name, in: &bookFolders) else { return nil }
        saveBookFolders()
        flashStatus("Created folder “\(folder.name)”")
        return folder
    }

    func renameBookFolder(id: String, to newName: String) {
        if LibraryOrganizer.renameFolder(id: id, to: newName, in: &bookFolders) {
            saveBookFolders()
            flashStatus("Renamed folder")
        }
    }

    func deleteBookFolder(id: String) {
        let name = bookFolders.first(where: { $0.id == id })?.name ?? "folder"
        LibraryOrganizer.deleteFolder(id: id, from: &bookFolders, clearingBooks: &books)
        if selectedFolderID == id {
            selectedFolderID = nil
        }
        saveBookFolders()
        saveLibraryIndex()
        flashStatus("Deleted “\(name)”")
    }

    func moveBook(_ book: BookRecord, toFolderID folderID: String?) {
        moveBook(id: book.id, toFolderID: folderID)
    }

    func moveBook(id bookID: String, toFolderID folderID: String?) {
        guard let idx = books.firstIndex(where: { $0.id == bookID }) else { return }
        if books[idx].folderID == folderID { return }
        LibraryOrganizer.assignBook(id: bookID, toFolderID: folderID, in: &books)
        if activeBook?.id == bookID {
            activeBook?.folderID = folderID
        }
        saveLibraryIndex()
        if let folderID, let folder = bookFolders.first(where: { $0.id == folderID }) {
            flashStatus("Moved to “\(folder.name)”")
        } else {
            flashStatus("Removed from folder")
        }
    }

    private func saveBookFolders() {
        try? LibraryOrganizer.saveFolders(bookFolders, to: libraryFoldersURL)
    }

    var missingLinkedBooks: [BookRecord] {
        guard !missingLinkedBookIDs.isEmpty else { return [] }
        return books.filter { missingLinkedBookIDs.contains($0.id) }
    }

    var missingLinkedBookCount: Int {
        missingLinkedBooks.count
    }

    func refreshMissingLinkedBooks(revealBannerIfFound: Bool = true) {
        let scopePath: String? = linkedBooksFolderPath.isEmpty ? nil : linkedBooksFolderPath
        let missing = LibraryImporter.findMissingLinkedBooks(in: books, linkedFolderPath: scopePath)
        let newIDs = Set(missing.map(\.id))
        missingLinkedBookIDs = newIDs
        if revealBannerIfFound && !newIDs.isEmpty {
            showMissingLinkedBooksBanner = true
        }
    }

    func dismissMissingLinkedBooksBanner() {
        showMissingLinkedBooksBanner = false
    }

    func removeMissingLinkedBooks() {
        let toRemove = missingLinkedBooks
        guard !toRemove.isEmpty else {
            missingLinkedBookIDs = []
            return
        }

        let idsToRemove = Set(toRemove.map(\.id))
        var activeCleared = false
        var lastOpenedCleared = false

        for book in toRemove {
            if let cover = book.coverFileName {
                coverImageCache.removeObject(forKey: cover as NSString)
                try? FileManager.default.removeItem(at: libraryDirectoryURL.appendingPathComponent("Covers/\(cover)"))
            }
            if activeBook?.id == book.id {
                activeCleared = true
            }
            if lastOpenedBookID == book.id {
                lastOpenedCleared = true
            }
        }

        books = LibraryImporter.removingBooks(withIDs: idsToRemove, from: books)
        missingLinkedBookIDs.subtract(idsToRemove)

        if activeCleared {
            activeBook = nil
            activeChapters = []
            if mode == .reader { mode = .library }
        }
        if lastOpenedCleared {
            lastOpenedBookID = ""
            saveConfig()
        }

        saveLibraryIndex()
        let word = toRemove.count == 1 ? "book" : "books"
        flashStatus("Removed \(toRemove.count) missing \(word)")
    }

    func loadLibrary() {
        bookFolders = LibraryOrganizer.loadFolders(from: libraryFoldersURL)
        switch LibraryIndexCodec.load(from: libraryIndexURL) {
        case .loaded(let decoded):
            libraryLoadFailed = false
            books = decoded.sorted { ($0.lastOpened ?? $0.dateAdded) > ($1.lastOpened ?? $1.dateAdded) }
        case .missing:
            libraryLoadFailed = false
            books = []
        case .corrupted(let backupURL, _):
            libraryLoadFailed = true
            books = []
            let backupName = backupURL?.lastPathComponent ?? "disk"
            flashStatus("Library index corrupted — backed up to \(backupName)")
        }
    }

    func saveLibraryIndex() {
        if libraryLoadFailed && books.isEmpty { return }
        if !books.isEmpty { libraryLoadFailed = false }
        try? LibraryIndexCodec.save(books, to: libraryIndexURL)
    }

    func coverImage(for book: BookRecord) -> NSImage? {
        guard let name = book.coverFileName else { return nil }
        let key = name as NSString
        if let cached = coverImageCache.object(forKey: key) {
            return cached
        }
        let url = libraryDirectoryURL.appendingPathComponent("Covers/\(name)")
        guard let img = NSImage(contentsOf: url) else { return nil }
        coverImageCache.setObject(img, forKey: key)
        return img
    }

    func resolvedBookURL(for book: BookRecord) -> URL {
        if let extPath = book.externalFilePath, !extPath.isEmpty {
            return URL(fileURLWithPath: extPath)
        }
        return libraryDirectoryURL.appendingPathComponent(book.epubFileName)
    }

    func promptAddBooks() {
        let panel = NSOpenPanel()
        var types: [UTType] = [.pdf, .plainText]
        if let epub = UTType(filenameExtension: "epub") { types.insert(epub, at: 0) }
        if let md = UTType(filenameExtension: "md") { types.append(md) }
        panel.allowedContentTypes = types
        panel.allowsMultipleSelection = true
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.resolvesAliases = true
        panel.prompt = "Add"
        panel.message = "Select e-books (EPUB, PDF, TXT, MD) or a folder of books"

        if panel.runModal() == .OK {
            importBooks(from: panel.urls, copyFiles: true)
        }
    }

    func promptImportBooksFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.resolvesAliases = true
        panel.prompt = "Import Folder"
        panel.message = "Choose a folder to import e-books from"

        if panel.runModal() == .OK, !panel.urls.isEmpty {
            importBooks(from: panel.urls, copyFiles: true)
        }
    }

    func promptLinkBooksFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.resolvesAliases = true
        panel.prompt = "Link Folder"
        panel.message = "Link your e-book folder — Seeker will automatically populate & sync your library"

        if panel.runModal() == .OK, let folder = panel.url {
            linkedBooksFolderPath = folder.path
            saveConfig()
            rescanLinkedBooksFolder(silent: false)
        }
    }

    func unlinkBooksFolder() {
        linkedBooksFolderPath = ""
        missingLinkedBookIDs = []
        saveConfig()
        flashStatus("Unlinked e-book folder")
    }

    func rescanLinkedBooksFolder(silent: Bool = false) {
        guard !linkedBooksFolderPath.isEmpty else { return }
        let expanded = (linkedBooksFolderPath as NSString).expandingTildeInPath
        let folderURL = URL(fileURLWithPath: expanded, isDirectory: true)
        guard FileManager.default.fileExists(atPath: folderURL.path) else {
            if !silent { flashStatus("Linked folder not found") }
            return
        }
        refreshMissingLinkedBooks(revealBannerIfFound: true)
        importBooks(from: [folderURL], copyFiles: false, silentIfNoNew: silent)
    }

    func cancelBookImport() {
        importTask?.cancel()
        importProgressText = "Cancelling import…"
    }

    func dismissImportSummary() {
        lastImportSummary = nil
    }

    func importBooks(from urls: [URL], copyFiles: Bool = true, silentIfNoNew: Bool = false) {
        guard !urls.isEmpty else { return }
        if isImportingBook {
            if !silentIfNoNew {
                flashStatus("Library import is already in progress")
            }
            return
        }

        isImportingBook = true
        importProcessedCount = 0
        importTotalCount = 0
        importFailedCount = 0
        importProgressText = "Scanning folder…"
        if !silentIfNoNew {
            lastImportSummary = nil
        }

        let existingSnapshot = books
        let libDir = libraryDirectoryURL
        let coversDir = libDir.appendingPathComponent("Covers", isDirectory: true)

        importTask = Task { @MainActor [weak self] in
            // 1. Recursive discovery off the main thread
            let discovered = await Task.detached(priority: .userInitiated) {
                LibraryImporter.discoverBookURLs(from: urls)
            }.value

            guard let self else { return }

            if Task.isCancelled {
                self.isImportingBook = false
                self.importProgressText = nil
                self.importTask = nil
                return
            }

            guard !discovered.isEmpty else {
                self.isImportingBook = false
                self.importProgressText = nil
                self.importTask = nil
                if !silentIfNoNew {
                    self.flashStatus("No supported books (EPUB, PDF, TXT, MD) found")
                }
                return
            }

            let filteredURLs = LibraryImporter.filterNewURLs(discovered, existingBooks: existingSnapshot)
            guard !filteredURLs.isEmpty else {
                self.isImportingBook = false
                self.importProgressText = nil
                self.importTask = nil
                if !silentIfNoNew {
                    self.flashStatus("Library is already up to date")
                }
                return
            }

            self.importTotalCount = filteredURLs.count
            self.importProgressText = "Importing 0 / \(filteredURLs.count) \(filteredURLs.count == 1 ? "book" : "books")…"

            let applyBatch: @MainActor ([BookRecord], LibraryImportProgress) -> Void = { [weak self] batch, progress in
                guard let self else { return }
                if !batch.isEmpty {
                    self.books.insert(contentsOf: batch, at: 0)
                    self.saveLibraryIndex()
                }
                self.importProcessedCount = progress.processed
                self.importTotalCount = progress.total
                self.importFailedCount = progress.failedCount
                let bookWord = progress.total == 1 ? "book" : "books"
                if progress.failedCount > 0 {
                    self.importProgressText = "Importing \(progress.processed) / \(progress.total) \(bookWord)… (\(progress.failedCount) skipped)"
                } else {
                    self.importProgressText = "Importing \(progress.processed) / \(progress.total) \(bookWord)…"
                }
            }

            // 2. Bounded-concurrency batch import off the main thread
            let result = await Task.detached(priority: .userInitiated) {
                await LibraryImporter.importBatch(
                    urls: filteredURLs,
                    libraryDir: libDir,
                    coversDir: coversDir,
                    copyFiles: copyFiles
                ) { batch, progress in
                    await applyBatch(batch, progress)
                }
            }.value

            self.isImportingBook = false
            self.importProgressText = nil
            self.importTask = nil

            if result.importedCount > 0 {
                self.saveLibraryIndex()
            }

            let bookWord = result.importedCount == 1 ? "book" : "books"
            let skippedWord = result.failedCount == 1 ? "file" : "files"
            let summary: String?
            if result.wasCancelled {
                summary = result.importedCount > 0
                    ? "Import cancelled — added \(result.importedCount) \(bookWord)"
                    : "Import cancelled"
            } else if result.importedCount > 0 && result.failedCount > 0 {
                summary = "Added \(result.importedCount) \(bookWord) (\(result.failedCount) unreadable \(skippedWord) skipped)"
                self.lastImportSummary = summary
            } else if result.importedCount > 0 {
                summary = "Added \(result.importedCount) \(bookWord)"
            } else if result.failedCount > 0 {
                summary = "Could not import \(result.failedCount) \(skippedWord)"
                self.lastImportSummary = summary
            } else {
                summary = nil
            }

            if let summary, !silentIfNoNew || result.failedCount > 0 {
                self.flashStatus(summary, duration: result.failedCount > 0 ? 4.5 : 2.5)
            }
        }
    }

    func openBook(_ book: BookRecord) {
        let fileURL = resolvedBookURL(for: book)
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            if let extPath = book.externalFilePath, !extPath.isEmpty {
                missingLinkedBookIDs.insert(book.id)
                showMissingLinkedBooksBanner = true
            }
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
        } else if ext == "pdf" {
            do {
                let parsed = try PDFBookParser.parse(pdfURL: fileURL)
                chapters = parsed.chapters
            } catch {
                flashStatus("Could not open PDF: \(error.localizedDescription)")
                return
            }
        } else {
            let text = (try? String(contentsOf: fileURL, encoding: .utf8)) ?? ""
            let paras = text.components(separatedBy: "\n\n").enumerated().compactMap { idx, p -> EPUBBlock? in
                let trimmed = p.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { return nil }
                return EPUBBlock.paragraph(id: "txt-\(idx)", text: trimmed)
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

        lastOpenedBookID = updated.id
        saveConfig()

        activeBook = updated
        activeChapters = chapters
        currentChapterIndex = safeChapter
        let pages = pagesForChapter(safeChapter)
        currentPageIndex = min(max(book.currentPageIndex, 0), max(0, pages.count - 1))
        bookSearchQuery = ""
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
            case .heading(_, _, let t, _): weight = t.count + 160
            case .paragraph(_, let t, _): weight = t.count + 70
            case .quote(_, let t, _): weight = t.count + 90
            case .divider: weight = 80
            }

            if !currentBlocks.isEmpty && (currentChars + weight > charBudget) {
                flushPage()
            }

            // If a single massive paragraph exceeds budget, split gently on sentences
            if case .paragraph(let id, let text, _) = block, text.count > charBudget + 260 {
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
            case .heading(_, _, let t, _), .paragraph(_, let t, _), .quote(_, let t, _):
                let clean = t.trimmingCharacters(in: .whitespacesAndNewlines)
                if !clean.isEmpty { return String(clean.prefix(70)) }
            case .divider:
                continue
            }
        }
        return "Bookmarked page"
    }

    func removeBook(_ book: BookRecord) {
        // Only delete copied files inside Seeker's library; never delete files inside a user's linked folder!
        if book.externalFilePath == nil {
            let epubURL = libraryDirectoryURL.appendingPathComponent(book.epubFileName)
            try? FileManager.default.removeItem(at: epubURL)
        }
        if let cover = book.coverFileName {
            coverImageCache.removeObject(forKey: cover as NSString)
            try? FileManager.default.removeItem(at: libraryDirectoryURL.appendingPathComponent("Covers/\(cover)"))
        }
        books.removeAll { $0.id == book.id }
        missingLinkedBookIDs.remove(book.id)
        if activeBook?.id == book.id {
            activeBook = nil
            activeChapters = []
            if mode == .reader { mode = .library }
        }
        if lastOpenedBookID == book.id {
            lastOpenedBookID = ""
            saveConfig()
        }
        saveLibraryIndex()
        flashStatus("Removed \(book.title)")
    }

    // MARK: - Highlights & Reading-Note Export to Markdown

    func isTextHighlighted(_ text: String) -> Bool {
        guard let book = activeBook else { return false }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return book.highlights.contains {
            $0.chapterIndex == currentChapterIndex && $0.quote == trimmed
        }
    }

    func toggleHighlight(for text: String, note: String = "") {
        guard var book = activeBook else { return }
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }

        if let existingIdx = book.highlights.firstIndex(where: {
            $0.chapterIndex == currentChapterIndex && $0.quote == clean
        }) {
            if note.isEmpty {
                book.highlights.remove(at: existingIdx)
                flashStatus("Highlight removed")
            } else {
                book.highlights[existingIdx].note = note
                flashStatus("Highlight note updated")
            }
        } else {
            let hl = BookHighlight(
                id: UUID().uuidString,
                chapterIndex: currentChapterIndex,
                pageIndex: currentPageIndex,
                chapterTitle: currentChapter?.title ?? "Chapter \(currentChapterIndex + 1)",
                quote: clean,
                note: note,
                dateCreated: Date()
            )
            book.highlights.insert(hl, at: 0)
            flashStatus("Passage highlighted")
        }

        activeBook = book
        if let idx = books.firstIndex(where: { $0.id == book.id }) {
            books[idx] = book
            saveLibraryIndex()
        }
    }

    func removeHighlight(_ highlight: BookHighlight) {
        guard var book = activeBook else { return }
        book.highlights.removeAll { $0.id == highlight.id }
        activeBook = book
        if let idx = books.firstIndex(where: { $0.id == book.id }) {
            books[idx] = book
            saveLibraryIndex()
        }
    }

    func jumpToHighlight(_ highlight: BookHighlight) {
        selectChapter(highlight.chapterIndex, pageIndex: highlight.pageIndex)
    }

    func exportReadingNotesToMarkdown() {
        guard let book = activeBook else { return }
        var md: [String] = [
            "# Reading Notes — \(book.title)",
            "",
            "- **Author:** \(book.author)",
            "- **Progress:** \(book.progressPercent)% (Chapter \(book.currentChapterIndex + 1) of \(book.totalChapters))",
            "- **Exported:** \(DateFormatter.localizedString(from: Date(), dateStyle: .medium, timeStyle: .short))",
            ""
        ]

        if !book.highlights.isEmpty {
            md.append("## Highlights")
            md.append("")
            for hl in book.highlights.reversed() {
                md.append("### \(hl.chapterTitle) (p. \(hl.pageIndex + 1))")
                md.append("> \(hl.quote)")
                if !hl.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    md.append("")
                    md.append("**Note:** \(hl.note)")
                }
                md.append("")
            }
        }

        if !book.bookmarks.isEmpty {
            md.append("## Bookmarks")
            md.append("")
            for bm in book.bookmarks.reversed() {
                md.append("- **\(bm.chapterTitle) · p. \(bm.pageIndex + 1):** \(bm.snippet)")
            }
            md.append("")
        }

        if book.highlights.isEmpty && book.bookmarks.isEmpty {
            md.append("_No highlights or bookmarks recorded yet._")
            md.append("")
        }

        flushPendingNoteSaveIfNeeded(silent: true)

        let content = md.joined(separator: "\n")
        let sanitized = LibraryIndexCodec.sanitizeFilename("\(book.title) — Reading Notes")
        let baseName = sanitized.isEmpty ? "Reading Notes" : sanitized
        var target = notesDirectoryURL.appendingPathComponent("\(baseName).md")
        var counter = 2
        while FileManager.default.fileExists(atPath: target.path) {
            target = notesDirectoryURL.appendingPathComponent("\(baseName) \(counter).md")
            counter += 1
        }

        do {
            try content.write(to: target, atomically: true, encoding: .utf8)
            activeNoteURL = target
            editorText = content
            hasUnsavedChanges = false
            loadNotesList()
            showReaderSidebar = false
            mode = .editor
            editorFocusTrigger += 1
            flashStatus("Exported reading notes to \(target.lastPathComponent)")
        } catch {
            flashStatus("Export failed: \(error.localizedDescription)")
        }
    }

    // MARK: - Search Within Active Book

    func searchActiveBook() -> [BookSearchResult] {
        let q = bookSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard q.count >= 2 else { return [] }

        var results: [BookSearchResult] = []
        for (chIdx, ch) in activeChapters.enumerated() {
            let pages = pagesForChapter(chIdx)
            for page in pages {
                for block in page.blocks {
                    let text: String
                    switch block {
                    case .heading(_, _, let t, _), .paragraph(_, let t, _), .quote(_, let t, _):
                        text = t
                    case .divider:
                        continue
                    }
                    if let range = text.range(of: q, options: .caseInsensitive) {
                        let start = text.index(range.lowerBound, offsetBy: -32, limitedBy: text.startIndex) ?? text.startIndex
                        let end = text.index(range.upperBound, offsetBy: 64, limitedBy: text.endIndex) ?? text.endIndex
                        let prefix = start > text.startIndex ? "…" : ""
                        let suffix = end < text.endIndex ? "…" : ""
                        let snippet = "\(prefix)\(text[start..<end])\(suffix)"
                        results.append(BookSearchResult(
                            id: "\(chIdx)-\(page.pageIndex)-\(results.count)",
                            chapterIndex: chIdx,
                            pageIndex: page.pageIndex,
                            chapterTitle: ch.title,
                            snippet: snippet
                        ))
                        if results.count >= 60 { return results }
                    }
                }
            }
        }
        return results
    }

    // MARK: - Helpers

    func flashStatus(_ message: String, duration: TimeInterval = 2.2) {
        statusMessage = message
        DispatchQueue.main.asyncAfter(deadline: .now() + duration) { [weak self] in
            if self?.statusMessage == message {
                self?.statusMessage = nil
            }
        }
    }

    private static let fileDateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd-HHmm"
        return df
    }()
}
