import Foundation

public enum ReadingWidthPreset: String, CaseIterable, Identifiable, Sendable {
    case narrow = "narrow"
    case medium = "medium"
    case wide = "wide"
    case full = "full"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .narrow: return "Narrow"
        case .medium: return "Medium"
        case .wide: return "Wide"
        case .full: return "Full"
        }
    }

    public var shortName: String {
        switch self {
        case .narrow: return "Narrow"
        case .medium: return "Med"
        case .wide: return "Wide"
        case .full: return "Full"
        }
    }

    /// Target reading measure in points (`1440` represents full-width with comfortable margins).
    public var columnWidth: Double {
        switch self {
        case .narrow: return 680.0
        case .medium: return 860.0
        case .wide: return 1040.0
        case .full: return 1440.0
        }
    }

    /// Widths at or above this threshold expand to fill the available window width.
    public static let fullWidthThreshold: Double = 1360.0

    public static func isFullWidth(_ width: Double) -> Bool {
        width >= fullWidthThreshold
    }

    public static func nearest(to width: Double) -> ReadingWidthPreset {
        if width >= fullWidthThreshold { return .full }
        if width >= 950 { return .wide }
        if width >= 770 { return .medium }
        return .narrow
    }
}

public enum SeekerIconCatalog {
    public static let defaultID = "lens-dark"
    public static let allIDs: [String] = [
        "lens-dark",
        "lens-light",
        "flashlight-paper",
        "telescope-night"
    ]

    /// Migrates dropped legacy icon IDs so existing user configs never break.
    public static func resolveID(_ raw: String) -> String {
        let key = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        switch key {
        case "lens-dark", "lens-light", "flashlight-paper", "telescope-night":
            return key
        case "flashlight-dark":
            return "flashlight-paper"
        case "telescope-dawn":
            return "telescope-night"
        default:
            return defaultID
        }
    }
}

public struct SeekerConfig: Equatable {
    public var themeID: String = "carta-day"
    public var appIconKey: String = SeekerIconCatalog.defaultID
    public var fontKey: String = "charter"
    public var fontSize: Double = 19.0
    public var lineSpacing: Double = 1.62
    public var columnWidth: Double = 920.0
    public var paperWarmth: Double = 0.22
    public var paperGrain: Double = 0.45
    public var notesFolder: String = "~/Documents/Seeker/Notes"
    public var libraryFolder: String = "~/Documents/Seeker/Library"
    public var linkedBooksFolder: String = ""
    public var lastOpenedBookID: String = ""
    public var typewriterModel: String = "classic1910s"
    public var typewriterSoundEnabled: Bool = true
    public var typewriterHapticsEnabled: Bool = true
    public var autoSave: Bool = true
    public var readerPagedMode: Bool = false
    public var showBibleTab: Bool = true

    public init(
        themeID: String = "carta-day",
        appIconKey: String = SeekerIconCatalog.defaultID,
        fontKey: String = "charter",
        fontSize: Double = 19.0,
        lineSpacing: Double = 1.62,
        columnWidth: Double = 920.0,
        paperWarmth: Double = 0.22,
        paperGrain: Double = 0.45,
        notesFolder: String = "~/Documents/Seeker/Notes",
        libraryFolder: String = "~/Documents/Seeker/Library",
        linkedBooksFolder: String = "",
        lastOpenedBookID: String = "",
        typewriterModel: String = "classic1910s",
        typewriterSoundEnabled: Bool = true,
        typewriterHapticsEnabled: Bool = true,
        autoSave: Bool = true,
        readerPagedMode: Bool = false,
        showBibleTab: Bool = true
    ) {
        self.themeID = themeID
        self.appIconKey = appIconKey
        self.fontKey = fontKey
        self.fontSize = fontSize
        self.lineSpacing = lineSpacing
        self.columnWidth = columnWidth
        self.paperWarmth = paperWarmth
        self.paperGrain = paperGrain
        self.notesFolder = notesFolder
        self.libraryFolder = libraryFolder
        self.linkedBooksFolder = linkedBooksFolder
        self.lastOpenedBookID = lastOpenedBookID
        self.typewriterModel = typewriterModel
        self.typewriterSoundEnabled = typewriterSoundEnabled
        self.typewriterHapticsEnabled = typewriterHapticsEnabled
        self.autoSave = autoSave
        self.readerPagedMode = readerPagedMode
        self.showBibleTab = showBibleTab
    }

    public static var configURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config/seeker/config")
    }

    public static func load(
        from url: URL = configURL,
        fileManager: FileManager = .default
    ) -> SeekerConfig {
        let cfg = SeekerConfig()
        if !fileManager.fileExists(atPath: url.path) {
            cfg.save(to: url, fileManager: fileManager)
            return cfg
        }

        // If the file exists on disk but cannot be read (e.g. transient lock or permissions),
        // return defaults in memory without overwriting the user's file.
        guard let content = try? String(contentsOf: url, encoding: .utf8) else {
            return cfg
        }

        return parse(content)
    }

    public static func parse(_ content: String) -> SeekerConfig {
        var cfg = SeekerConfig()
        for rawLine in content.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty, !line.hasPrefix("#") else { continue }
            guard let eq = line.firstIndex(of: "=") else { continue }
            let key = line[..<eq].trimmingCharacters(in: .whitespaces).lowercased()
            let val = line[line.index(after: eq)...].trimmingCharacters(in: .whitespaces)

            switch key {
            case "theme": cfg.themeID = val
            case "app-icon": cfg.appIconKey = SeekerIconCatalog.resolveID(val)
            case "font": cfg.fontKey = val.lowercased()
            case "font-size":
                if let n = Double(val) { cfg.fontSize = min(max(n, 13), 30) }
            case "line-spacing":
                if let n = Double(val) { cfg.lineSpacing = min(max(n, 1.2), 2.2) }
            case "column-width":
                if let n = Double(val) { cfg.columnWidth = min(max(n, 480), 1600) }
            case "paper-warmth":
                if let n = Double(val) { cfg.paperWarmth = min(max(n, 0.0), 1.0) }
            case "paper-grain":
                if let n = Double(val) { cfg.paperGrain = min(max(n, 0.0), 1.0) }
            case "notes-folder":
                if !val.isEmpty { cfg.notesFolder = val }
            case "library-folder":
                if !val.isEmpty { cfg.libraryFolder = val }
            case "linked-books-folder":
                cfg.linkedBooksFolder = val
            case "last-opened-book":
                cfg.lastOpenedBookID = val
            case "typewriter-model":
                if !val.isEmpty { cfg.typewriterModel = val }
            case "typewriter-sound":
                cfg.typewriterSoundEnabled = parseBool(val, default: true)
            case "typewriter-haptics":
                cfg.typewriterHapticsEnabled = parseBool(val, default: true)
            case "auto-save":
                cfg.autoSave = parseBool(val, default: true)
            case "reader-paged":
                cfg.readerPagedMode = parseBool(val, default: false)
            case "show-bible-tab":
                cfg.showBibleTab = parseBool(val, default: true)
            default:
                break
            }
        }
        return cfg
    }

    public func serialize() -> String {
        let posix = Locale(identifier: "en_US_POSIX")
        let lines: [String] = [
            "# Seeker configuration (~/.config/seeker/config)",
            "# Ghostty-style key = value settings — press Cmd+Shift+, in Seeker to hot-reload",
            "",
            "theme = \(themeID)",
            "app-icon = \(appIconKey)",
            "font = \(fontKey)",
            "font-size = \(String(format: "%.0f", locale: posix, fontSize))",
            "line-spacing = \(String(format: "%.2f", locale: posix, lineSpacing))",
            "column-width = \(String(format: "%.0f", locale: posix, columnWidth))",
            "paper-warmth = \(String(format: "%.2f", locale: posix, paperWarmth))",
            "paper-grain = \(String(format: "%.2f", locale: posix, paperGrain))",
            "notes-folder = \(notesFolder)",
            "library-folder = \(libraryFolder)",
            "linked-books-folder = \(linkedBooksFolder)",
            "last-opened-book = \(lastOpenedBookID)",
            "typewriter-model = \(typewriterModel)",
            "typewriter-sound = \(typewriterSoundEnabled)",
            "typewriter-haptics = \(typewriterHapticsEnabled)",
            "auto-save = \(autoSave)",
            "reader-paged = \(readerPagedMode)",
            "show-bible-tab = \(showBibleTab)"
        ]
        return lines.joined(separator: "\n") + "\n"
    }

    public func save(
        to url: URL = configURL,
        fileManager: FileManager = .default
    ) {
        try? fileManager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let output = serialize()
        try? output.write(to: url, atomically: true, encoding: .utf8)
    }

    public static func resolveDirectory(_ path: String) -> URL {
        let expanded = (path as NSString).expandingTildeInPath
        let url = URL(fileURLWithPath: expanded, isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private static func parseBool(_ value: String, default fallback: Bool) -> Bool {
        switch value.lowercased() {
        case "true", "yes", "1", "on": return true
        case "false", "no", "0", "off": return false
        default: return fallback
        }
    }
}
