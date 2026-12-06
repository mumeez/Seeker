import SwiftUI
import AppKit

// MARK: - App Icon Variants (No Text — Flashlight, Telescope & Optical Lens)

enum AppIconVariant: String, CaseIterable, Identifiable {
    case flashlightDark = "flashlight-dark"
    case flashlightPaper = "flashlight-paper"
    case telescopeNight = "telescope-night"
    case telescopeDawn = "telescope-dawn"
    case lensDark = "lens-dark"
    case lensLight = "lens-light"

    var id: String { rawValue }

    var name: String {
        switch self {
        case .flashlightDark: return "Flashlight · Beam"
        case .flashlightPaper: return "Flashlight · E-Ink"
        case .telescopeNight: return "Telescope · Starlight"
        case .telescopeDawn: return "Telescope · Dawn"
        case .lensDark: return "Optical Lens · Dark"
        case .lensLight: return "Optical Lens · Paper"
        }
    }

    var subtitle: String {
        switch self {
        case .flashlightDark: return "Matte obsidian platter with warm golden beam"
        case .flashlightPaper: return "Carta paper platter with charcoal flashlight"
        case .telescopeNight: return "Deep night sky with brass telescope & star"
        case .telescopeDawn: return "Warm parchment gradient with dark telescope"
        case .lensDark: return "Dark platter with oversized gradient optical lens"
        case .lensLight: return "E-ink paper platter with oversized optical lens"
        }
    }

    var fileName: String {
        switch self {
        case .flashlightDark: return "SeekerIcon.png"
        case .flashlightPaper: return "SeekerIcon-FlashlightPaper.png"
        case .telescopeNight: return "SeekerIcon-TelescopeNight.png"
        case .telescopeDawn: return "SeekerIcon-TelescopeDawn.png"
        case .lensDark: return "SeekerIcon-LensDark.png"
        case .lensLight: return "SeekerIcon-LensLight.png"
        }
    }

    func imageURL() -> URL? {
        var candidates: [URL] = []
        if let resourceURL = Bundle.main.resourceURL {
            candidates.append(resourceURL.appendingPathComponent("Assets/\(fileName)"))
            candidates.append(resourceURL.appendingPathComponent(fileName))
        }
        candidates.append(URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("Assets/\(fileName)"))
        candidates.append(FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Projects/Seeker/Assets/\(fileName)"))
        return candidates.first { FileManager.default.fileExists(atPath: $0.path) }
    }

    func applyToDock() {
        DispatchQueue.main.async {
            guard let url = self.imageURL(), let img = NSImage(contentsOf: url) else { return }
            NSApp?.applicationIconImage = img
            let bundlePath = Bundle.main.bundlePath
            if bundlePath.hasSuffix(".app") {
                NSWorkspace.shared.setIcon(img, forFile: bundlePath, options: [])
            }
            let installedPath = "/Applications/Seeker.app"
            if installedPath != bundlePath, FileManager.default.fileExists(atPath: installedPath) {
                NSWorkspace.shared.setIcon(img, forFile: installedPath, options: [])
            }
        }
    }
}

// MARK: - E-Ink Typography

enum SeekerFont: String, CaseIterable, Identifiable {
    case charter = "charter"
    case iowan = "iowan"
    case baskerville = "baskerville"
    case georgia = "georgia"
    case newYork = "new-york"
    case mono = "mono"
    case sans = "sans"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .charter: return "Charter"
        case .iowan: return "Iowan Old Style"
        case .baskerville: return "Baskerville"
        case .georgia: return "Georgia"
        case .newYork: return "New York"
        case .mono: return "Menlo Mono"
        case .sans: return "Clean Sans"
        }
    }

    func nsFont(size: CGFloat, weight: NSFont.Weight = .regular, italic: Bool = false) -> NSFont {
        let base: NSFont
        switch self {
        case .charter:
            base = NSFont(name: weight == .bold ? "Charter-Bold" : (italic ? "Charter-Italic" : "Charter-Roman"), size: size)
                ?? NSFont(name: "Charter", size: size)
                ?? NSFont.systemFont(ofSize: size, weight: weight)
        case .iowan:
            base = NSFont(name: weight == .bold ? "IowanOldStyle-Bold" : (italic ? "IowanOldStyle-Italic" : "IowanOldStyle-Roman"), size: size)
                ?? NSFont.systemFont(ofSize: size, weight: weight)
        case .baskerville:
            base = NSFont(name: weight == .bold ? "Baskerville-Bold" : (italic ? "Baskerville-Italic" : "Baskerville"), size: size)
                ?? NSFont.systemFont(ofSize: size, weight: weight)
        case .georgia:
            base = NSFont(name: weight == .bold ? "Georgia-Bold" : (italic ? "Georgia-Italic" : "Georgia"), size: size)
                ?? NSFont.systemFont(ofSize: size, weight: weight)
        case .newYork:
            let desc = NSFont.systemFont(ofSize: size, weight: weight).fontDescriptor.withDesign(.serif)
            base = (desc.flatMap { NSFont(descriptor: $0, size: size) }) ?? NSFont.systemFont(ofSize: size, weight: weight)
        case .mono:
            base = NSFont(name: weight == .bold ? "Menlo-Bold" : (italic ? "Menlo-Italic" : "Menlo-Regular"), size: size - 1)
                ?? NSFont.monospacedSystemFont(ofSize: size - 1, weight: weight)
        case .sans:
            base = NSFont.systemFont(ofSize: size, weight: weight)
        }

        if italic && !base.fontDescriptor.symbolicTraits.contains(.italic) {
            let italicDesc = base.fontDescriptor.withSymbolicTraits(.italic)
            return NSFont(descriptor: italicDesc, size: size) ?? base
        }
        return base
    }

    func swiftUIFont(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        switch self {
        case .charter: return .custom("Charter", size: size).weight(weight)
        case .iowan: return .custom("Iowan Old Style", size: size).weight(weight)
        case .baskerville: return .custom("Baskerville", size: size).weight(weight)
        case .georgia: return .custom("Georgia", size: size).weight(weight)
        case .newYork: return .system(size: size, weight: weight, design: .serif)
        case .mono: return .system(size: size - 1, weight: weight, design: .monospaced)
        case .sans: return .system(size: size, weight: weight, design: .default)
        }
    }
}

// MARK: - Authentic E-Ink Themes

struct SeekerTheme: Identifiable, Hashable {
    let id: String
    let name: String
    let subtitle: String
    let isDark: Bool
    let paperHex: String
    let surfaceHex: String
    let sidebarHex: String
    let borderHex: String
    let inkHex: String
    let inkMutedHex: String
    let accentHex: String
    let selectionHex: String

    var paper: Color { Color(hex: paperHex) }
    var surface: Color { Color(hex: surfaceHex) }
    var sidebar: Color { Color(hex: sidebarHex) }
    var border: Color { Color(hex: borderHex) }
    var ink: Color { Color(hex: inkHex) }
    var inkMuted: Color { Color(hex: inkMutedHex) }
    var accent: Color { Color(hex: accentHex) }
    var selection: Color { Color(hex: selectionHex) }

    var accentForeground: Color {
        isDark ? Color(hex: "#181917") : Color(hex: "#F4F2EC")
    }

    var nsPaper: NSColor { NSColor(hex: paperHex) }
    var nsInk: NSColor { NSColor(hex: inkHex) }
    var nsInkMuted: NSColor { NSColor(hex: inkMutedHex) }
    var nsSelection: NSColor { NSColor(hex: selectionHex) }
    var nsAccent: NSColor { NSColor(hex: accentHex) }

    static let cartaDay = SeekerTheme(
        id: "carta-day",
        name: "Carta Day",
        subtitle: "Neutral matte e-ink paper",
        isDark: false,
        paperHex: "#EBE9E2",
        surfaceHex: "#E3E0D8",
        sidebarHex: "#DFDCD3",
        borderHex: "#CBC7BC",
        inkHex: "#20211E",
        inkMutedHex: "#62635D",
        accentHex: "#2D2E2A",
        selectionHex: "#CFCAC0"
    )

    static let kindleWarm = SeekerTheme(
        id: "kindle-warm",
        name: "Kindle Warm",
        subtitle: "Frontlit amber e-ink",
        isDark: false,
        paperHex: "#EFE7D6",
        surfaceHex: "#E7DEC9",
        sidebarHex: "#E2D8C1",
        borderHex: "#CEC2A8",
        inkHex: "#241F1A",
        inkMutedHex: "#6A6053",
        accentHex: "#7A4E24",
        selectionHex: "#D9C9AD"
    )

    static let remarkableMatte = SeekerTheme(
        id: "remarkable-matte",
        name: "reMarkable Matte",
        subtitle: "Cool tactile sketch paper",
        isDark: false,
        paperHex: "#E4E5E2",
        surfaceHex: "#DBDDD9",
        sidebarHex: "#D5D7D3",
        borderHex: "#BFC2BC",
        inkHex: "#1A1C1A",
        inkMutedHex: "#5B5F5B",
        accentHex: "#2B302C",
        selectionHex: "#C5C9C2"
    )

    static let bookPaper = SeekerTheme(
        id: "book-paper",
        name: "Book Paper",
        subtitle: "Soft archival paperback",
        isDark: false,
        paperHex: "#E6DFCE",
        surfaceHex: "#DDD5C2",
        sidebarHex: "#D7CEBA",
        borderHex: "#C1B7A0",
        inkHex: "#25221D",
        inkMutedHex: "#665E52",
        accentHex: "#5E4326",
        selectionHex: "#D0C4AB"
    )

    static let einkNight = SeekerTheme(
        id: "eink-night",
        name: "E-Ink Night",
        subtitle: "Inverted matte charcoal",
        isDark: true,
        paperHex: "#1A1B19",
        surfaceHex: "#21221F",
        sidebarHex: "#161715",
        borderHex: "#31332E",
        inkHex: "#D4D2CA",
        inkMutedHex: "#8D8C84",
        accentHex: "#C8B89A",
        selectionHex: "#353730"
    )

    static let amberLamp = SeekerTheme(
        id: "amber-lamp",
        name: "Amber Lamp",
        subtitle: "Late-night warm dark ink",
        isDark: true,
        paperHex: "#1C1915",
        surfaceHex: "#24201A",
        sidebarHex: "#171410",
        borderHex: "#373026",
        inkHex: "#D9CEBC",
        inkMutedHex: "#948673",
        accentHex: "#D69E5C",
        selectionHex: "#3B3226"
    )

    static let all: [SeekerTheme] = [
        .cartaDay,
        .kindleWarm,
        .remarkableMatte,
        .bookPaper,
        .einkNight,
        .amberLamp
    ]

    static func find(id: String) -> SeekerTheme {
        let key = id.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return all.first { $0.id == key || $0.name.lowercased() == key } ?? .cartaDay
    }
}

// MARK: - Procedural E-Ink Paper Grain & Frontlight Warmth Overlay

enum PaperGrainTexture {
    static let tile: NSImage = {
        let size = 180
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: size,
            pixelsHigh: size,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: size * 4,
            bitsPerPixel: 32
        )!

        var seed: UInt64 = 0x5EED_E19C_C47A
        func nextByte() -> UInt8 {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return UInt8((seed >> 33) & 0xFF)
        }

        if let data = rep.bitmapData {
            for i in 0..<(size * size) {
                let n1 = Int(nextByte())
                let n2 = Int(nextByte())
                // Soft bell-curve monochrome micro-grain
                let v = UInt8((n1 + n2) / 2)
                let offset = i * 4
                data[offset] = v
                data[offset + 1] = v
                data[offset + 2] = v
                data[offset + 3] = 255
            }
        }

        let img = NSImage(size: NSSize(width: size, height: size))
        img.addRepresentation(rep)
        return img
    }()
}

struct EInkSurfaceOverlay: View {
    let theme: SeekerTheme
    let warmth: Double      // 0.0 (neutral) ... 1.0 (warm amber frontlight)
    let grain: Double       // 0.0 (smooth) ... 1.0 (tactile paper grain)

    var body: some View {
        ZStack {
            // Subtle warm frontlight tint (simulates Kindle/Kobo warm LEDs)
            if warmth > 0.01 {
                Color(red: 0.96, green: 0.78, blue: 0.46)
                    .opacity(theme.isDark ? warmth * 0.08 : warmth * 0.16)
                    .blendMode(theme.isDark ? .softLight : .multiply)
            }

            // Fine matte paper diffuser grain (breaks glossy LCD feel)
            if grain > 0.01 {
                Image(nsImage: PaperGrainTexture.tile)
                    .resizable(resizingMode: .tile)
                    .opacity(theme.isDark ? grain * 0.055 : grain * 0.065)
                    .blendMode(theme.isDark ? .screen : .multiply)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

// MARK: - Color Extensions

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255.0
        let g = Double((int >> 8) & 0xFF) / 255.0
        let b = Double(int & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}

extension NSColor {
    convenience init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r = CGFloat((int >> 16) & 0xFF) / 255.0
        let g = CGFloat((int >> 8) & 0xFF) / 255.0
        let b = CGFloat(int & 0xFF) / 255.0
        self.init(srgbRed: r, green: g, blue: b, alpha: 1.0)
    }
}
