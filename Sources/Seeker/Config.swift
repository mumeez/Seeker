import Foundation

struct SeekerConfig {
    var themeID: String = SeekerTheme.cartaDay.id
    var appIconKey: String = AppIconVariant.flashlightDark.rawValue
    var fontKey: String = SeekerFont.charter.rawValue
    var fontSize: Double = 19.0
    var lineSpacing: Double = 1.62
    var columnWidth: Double = 680.0
    var paperWarmth: Double = 0.22
    var paperGrain: Double = 0.45
    var notesFolder: String = "~/Documents/Seeker/Notes"
    var libraryFolder: String = "~/Documents/Seeker/Library"
    var linkedBooksFolder: String = ""
    var lastOpenedBookID: String = ""
    var typewriterModel: String = "classic1910s"
    var typewriterSoundEnabled: Bool = true
    var autoSave: Bool = true
    var readerPagedMode: Bool = false

    static var configURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config/seeker/config")
    }

    static func load() -> SeekerConfig {
        var cfg = SeekerConfig()
        let url = configURL
        guard let content = try? String(contentsOf: url, encoding: .utf8) else {
            cfg.save()
            return cfg
        }

        for rawLine in content.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty, !line.hasPrefix("#") else { continue }
            guard let eq = line.firstIndex(of: "=") else { continue }
            let key = line[..<eq].trimmingCharacters(in: .whitespaces).lowercased()
            let val = line[line.index(after: eq)...].trimmingCharacters(in: .whitespaces)

            switch key {
            case "theme": cfg.themeID = val
            case "app-icon": cfg.appIconKey = val.lowercased()
            case "font": cfg.fontKey = val.lowercased()
            case "font-size":
                if let n = Double(val) { cfg.fontSize = min(max(n, 13), 30) }
            case "line-spacing":
                if let n = Double(val) { cfg.lineSpacing = min(max(n, 1.2), 2.2) }
            case "column-width":
                if let n = Double(val) { cfg.columnWidth = min(max(n, 480), 960) }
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
            case "auto-save":
                cfg.autoSave = parseBool(val, default: true)
            case "reader-paged":
                cfg.readerPagedMode = parseBool(val, default: false)
            default:
                break
            }
        }
        return cfg
    }

    func save() {
        let url = Self.configURL
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)

        let lines: [String] = [
            "# Seeker configuration (~/.config/seeker/config)",
            "# Ghostty-style key = value settings — press Cmd+Shift+, in Seeker to hot-reload",
            "",
            "theme = \(themeID)",
            "app-icon = \(appIconKey)",
            "font = \(fontKey)",
            "font-size = \(String(format: "%.0f", fontSize))",
            "line-spacing = \(String(format: "%.2f", lineSpacing))",
            "column-width = \(String(format: "%.0f", columnWidth))",
            "paper-warmth = \(String(format: "%.2f", paperWarmth))",
            "paper-grain = \(String(format: "%.2f", paperGrain))",
            "notes-folder = \(notesFolder)",
            "library-folder = \(libraryFolder)",
            "linked-books-folder = \(linkedBooksFolder)",
            "last-opened-book = \(lastOpenedBookID)",
            "typewriter-model = \(typewriterModel)",
            "typewriter-sound = \(typewriterSoundEnabled)",
            "auto-save = \(autoSave)",
            "reader-paged = \(readerPagedMode)"
        ]

        let output = lines.joined(separator: "\n") + "\n"
        try? output.write(to: url, atomically: true, encoding: .utf8)
    }

    static func resolveDirectory(_ path: String) -> URL {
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
