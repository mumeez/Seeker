import Foundation
import SwiftUI
import AppKit
import UniformTypeIdentifiers

enum SeekerMode: String, Equatable {
    case editor
    case library
    case reader
    case bible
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
    var typewriterVolume: Double = 0.75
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
        if !linkedBooksFolderPath.isEmpty {
            rescanLinkedBooksFolder(silent: true)
        }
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
        linkedBooksFolderPath = cfg.linkedBooksFolder
        lastOpenedBookID = cfg.lastOpenedBookID
        typewriterModel = TypewriterModel(rawValue: cfg.typewriterModel) ?? .classic1910s
        typewriterSoundEnabled = cfg.typewriterSoundEnabled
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
            linkedBooksFolder: linkedBooksFolderPath,
            lastOpenedBookID: lastOpenedBookID,
            typewriterModel: typewriterModel.rawValue,
            typewriterSoundEnabled: typewriterSoundEnabled,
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
        panel.message = "Select e-books (EPUB, PDF, TXT, MD) or a folder of books"

        if panel.runModal() == .OK {
            importBooks(from: panel.urls, copyFiles: true)
        }
    }

    func promptImportBooksFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.message = "Choose a folder to import e-books from"

        if panel.runModal() == .OK, let folder = panel.url {
            importBooks(from: [folder], copyFiles: true)
        }
    }

    func promptLinkBooksFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.message = "Link your e-book folder — Seeker will automatically populate & sync your library"

        if panel.runModal() == .OK, let folder = panel.url {
            linkedBooksFolderPath = folder.path
            saveConfig()
            rescanLinkedBooksFolder(silent: false)
        }
    }

    func unlinkBooksFolder() {
        linkedBooksFolderPath = ""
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
        importBooks(from: [folderURL], copyFiles: false, silentIfNoNew: silent)
    }

    private static let supportedBookExtensions: Set<String> = ["epub", "pdf", "txt", "md"]

    private func collectBookURLs(from urls: [URL]) -> [URL] {
        let fm = FileManager.default
        var results: [URL] = []
        for url in urls {
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else { continue }
            if isDir.boolValue {
                if let enumerator = fm.enumerator(
                    at: url,
                    includingPropertiesForKeys: [.isRegularFileKey],
                    options: [.skipsHiddenFiles, .skipsPackageDescendants]
                ) {
                    for case let fileURL as URL in enumerator {
                        if Self.supportedBookExtensions.contains(fileURL.pathExtension.lowercased()) {
                            results.append(fileURL)
                        }
                    }
                }
            } else if Self.supportedBookExtensions.contains(url.pathExtension.lowercased()) {
                results.append(url)
            }
        }
        return results
    }

    func importBooks(from urls: [URL], copyFiles: Bool = true, silentIfNoNew: Bool = false) {
        let validURLs = collectBookURLs(from: urls)
        guard !validURLs.isEmpty else {
            if !silentIfNoNew { flashStatus("No supported books (EPUB, PDF, TXT, MD) found") }
            return
        }

        // Skip already-linked paths to prevent duplicates
        let existingExternalPaths = Set(books.compactMap(\.externalFilePath))
        let filteredURLs = copyFiles
            ? validURLs
            : validURLs.filter { !existingExternalPaths.contains($0.path) }

        guard !filteredURLs.isEmpty else {
            if !silentIfNoNew { flashStatus("Library is already up to date") }
            return
        }

        isImportingBook = true
        let libDir = libraryDirectoryURL
        let coversDir = libDir.appendingPathComponent("Covers", isDirectory: true)
        try? FileManager.default.createDirectory(at: coversDir, withIntermediateDirectories: true)

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            var added: [BookRecord] = []
            for sourceURL in filteredURLs {
                let id = UUID().uuidString
                let ext = sourceURL.pathExtension.lowercased()
                let destFileName = "\(id).\(ext)"
                let readURL: URL
                let externalPath: String?

                do {
                    if copyFiles {
                        let destURL = libDir.appendingPathComponent(destFileName)
                        try FileManager.default.copyItem(at: sourceURL, to: destURL)
                        readURL = destURL
                        externalPath = nil
                    } else {
                        readURL = sourceURL
                        externalPath = sourceURL.path
                    }

                    if ext == "epub" {
                        let parsed = try EPUBParser.parse(epubURL: readURL)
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
                            externalFilePath: externalPath,
                            coverFileName: coverFileName,
                            dateAdded: Date(),
                            lastOpened: nil,
                            currentChapterIndex: 0,
                            currentPageIndex: 0,
                            totalChapters: max(1, parsed.chapters.count),
                            scrollFraction: 0.0,
                            bookmarks: [],
                            highlights: []
                        ))
                    } else if ext == "pdf" {
                        let parsed = try PDFBookParser.parse(pdfURL: readURL)
                        var coverFileName: String? = nil
                        if let coverData = parsed.coverImageData {
                            let cName = "\(id).png"
                            try? coverData.write(to: coversDir.appendingPathComponent(cName))
                            coverFileName = cName
                        }
                        added.append(BookRecord(
                            id: id,
                            title: parsed.title,
                            author: parsed.author,
                            epubFileName: destFileName,
                            externalFilePath: externalPath,
                            coverFileName: coverFileName,
                            dateAdded: Date(),
                            lastOpened: nil,
                            currentChapterIndex: 0,
                            currentPageIndex: 0,
                            totalChapters: max(1, parsed.chapters.count),
                            scrollFraction: 0.0,
                            bookmarks: [],
                            highlights: []
                        ))
                    } else {
                        let title = sourceURL.deletingPathExtension().lastPathComponent
                        added.append(BookRecord(
                            id: id,
                            title: title,
                            author: ext == "md" ? "Markdown Document" : "Text Document",
                            epubFileName: destFileName,
                            externalFilePath: externalPath,
                            coverFileName: nil,
                            dateAdded: Date(),
                            lastOpened: nil,
                            currentChapterIndex: 0,
                            currentPageIndex: 0,
                            totalChapters: 1,
                            scrollFraction: 0.0,
                            bookmarks: [],
                            highlights: []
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
                    if !silentIfNoNew {
                        self.flashStatus("Added \(added.count) \(added.count == 1 ? "book" : "books")")
                    }
                } else if !silentIfNoNew {
                    self.flashStatus("Could not import selected files")
                }
            }
        }
    }

    func openBook(_ book: BookRecord) {
        let fileURL = resolvedBookURL(for: book)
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
        // Only delete copied files inside Seeker's library; never delete files inside a user's linked folder!
        if book.externalFilePath == nil {
            let epubURL = libraryDirectoryURL.appendingPathComponent(book.epubFileName)
            try? FileManager.default.removeItem(at: epubURL)
        }
        if let cover = book.coverFileName {
            try? FileManager.default.removeItem(at: libraryDirectoryURL.appendingPathComponent("Covers/\(cover)"))
        }
        books.removeAll { $0.id == book.id }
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

        let content = md.joined(separator: "\n")
        let baseName = sanitizeFilename("\(book.title) — Reading Notes")
        let target = notesDirectoryURL.appendingPathComponent("\(baseName).md")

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
                    case .heading(_, _, let t), .paragraph(_, let t), .quote(_, let t):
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
