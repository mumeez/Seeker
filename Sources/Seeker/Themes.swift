import SwiftUI
import AppKit
import SeekerCore

// MARK: - App Icon Variants (Final 4 Curated Text-Free Icons)

enum AppIconVariant: String, CaseIterable, Identifiable {
    case lensDark = "lens-dark"
    case lensLight = "lens-light"
    case flashlightPaper = "flashlight-paper"
    case telescopeNight = "telescope-night"

    var id: String { rawValue }

    var name: String {
        switch self {
        case .lensDark: return "Optical Lens Dark"
        case .lensLight: return "Optical Lens Paper"
        case .flashlightPaper: return "Flashlight Paper"
        case .telescopeNight: return "Telescope Starlight"
        }
    }

    var fileName: String {
        switch self {
        case .lensDark: return "SeekerIcon-LensDark.png"
        case .lensLight: return "SeekerIcon-LensLight.png"
        case .flashlightPaper: return "SeekerIcon-FlashlightPaper.png"
        case .telescopeNight: return "SeekerIcon-TelescopeNight.png"
        }
    }

    static func find(id: String) -> AppIconVariant {
        AppIconVariant(rawValue: SeekerIconCatalog.resolveID(id)) ?? .lensDark
    }

    func imageURL() -> URL? {
        var candidates: [URL] = []
        if let resourceURL = Bundle.main.resourceURL {
            candidates.append(resourceURL.appendingPathComponent("Assets/\(fileName)"))
            candidates.append(resourceURL.appendingPathComponent(fileName))
        }
        candidates.append(URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("Assets/\(fileName)"))
        return candidates.first { FileManager.default.fileExists(atPath: $0.path) }
    }

    func applyToDock() {
        DispatchQueue.main.async {
            guard let url = self.imageURL(), let img = NSImage(contentsOf: url) else { return }
            NSApp?.applicationIconImage = img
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
            var traits = base.fontDescriptor.symbolicTraits
            traits.insert(.italic)
            if weight == .bold || weight == .semibold {
                traits.insert(.bold)
            }
            let italicDesc = base.fontDescriptor.withSymbolicTraits(traits)
            return NSFont(descriptor: italicDesc, size: size) ?? base
        }
        return base
    }

    func attributedString(
        for spans: [EPUBInlineSpan],
        size: CGFloat,
        baseWeight: NSFont.Weight = .regular,
        baseItalic: Bool = false,
        inkColor: Color,
        linkColor: Color
    ) -> AttributedString {
        var result = AttributedString()
        for span in spans {
            var part = AttributedString(span.text)
            let isBold = span.isBold || baseWeight == .bold || baseWeight == .semibold
            let weight: NSFont.Weight = isBold ? .bold : baseWeight
            let isItalic = span.isItalic || baseItalic
            part.font = Font(nsFont(size: size, weight: weight, italic: isItalic))
            if let href = span.linkURL, !href.isEmpty {
                part.foregroundColor = linkColor
                part.underlineStyle = .single
                if let url = URL(string: href),
                   let scheme = url.scheme?.lowercased(),
                   ["http", "https", "mailto"].contains(scheme) {
                    part.link = url
                }
            } else {
                part.foregroundColor = inkColor
            }
            result.append(part)
        }
        return result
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

    // Calibrated against reflective e-paper (Carta 1300 / Kaleido-free mono panels,
    // Kindle Scribe, reMarkable, Boox). Light papers sit at ~74–80% luminance (no LCD
    // white glare) and ink never hits pure #000 (no halation), landing at roughly
    // 11–13:1 contrast — crisp like a fresh e-ink refresh, but calm for long sessions.

    static let cartaDay = SeekerTheme(
        id: "carta-day",
        name: "Carta Day",
        subtitle: "Warm mineral-gray e-ink paper",
        isDark: false,
        paperHex: "#E4E2DB",
        surfaceHex: "#DBD8D0",
        sidebarHex: "#D7D4CB",
        borderHex: "#C3BFB4",
        inkHex: "#1B1C19",
        inkMutedHex: "#5C5D57",
        accentHex: "#2C2D29",
        selectionHex: "#CAC5BA"
    )

    static let kindleWarm = SeekerTheme(
        id: "kindle-warm",
        name: "Kindle Warm",
        subtitle: "Sunlit ivory, warm frontlight",
        isDark: false,
        paperHex: "#EAE2D0",
        surfaceHex: "#E1D8C3",
        sidebarHex: "#DCD1BA",
        borderHex: "#C9BDA2",
        inkHex: "#211C17",
        inkMutedHex: "#665C4F",
        accentHex: "#764B22",
        selectionHex: "#D5C5A8"
    )

    static let remarkableMatte = SeekerTheme(
        id: "remarkable-matte",
        name: "reMarkable Matte",
        subtitle: "Cool tactile sketch paper",
        isDark: false,
        paperHex: "#DFE0DC",
        surfaceHex: "#D6D8D3",
        sidebarHex: "#D0D2CD",
        borderHex: "#BABDB6",
        inkHex: "#181A18",
        inkMutedHex: "#575B57",
        accentHex: "#2A2F2B",
        selectionHex: "#C1C5BE"
    )

    static let cottonRag = SeekerTheme(
        id: "cotton-rag",
        name: "Cotton Rag",
        subtitle: "Soft archival rag, lowest glare",
        isDark: false,
        paperHex: "#E5E0D5",
        surfaceHex: "#DCD6C9",
        sidebarHex: "#D7D0C2",
        borderHex: "#C3BBAB",
        inkHex: "#1E1C19",
        inkMutedHex: "#615B52",
        accentHex: "#48413A",
        selectionHex: "#CEC6B6"
    )

    static let sageStone = SeekerTheme(
        id: "sage-stone",
        name: "Sage Stone",
        subtitle: "Green-gray mineral e-paper",
        isDark: false,
        paperHex: "#DDE0D8",
        surfaceHex: "#D4D8CE",
        sidebarHex: "#CED2C8",
        borderHex: "#B8BEB2",
        inkHex: "#1A1D19",
        inkMutedHex: "#596057",
        accentHex: "#3C4B3D",
        selectionHex: "#C1C8BC"
    )

    static let bookPaper = SeekerTheme(
        id: "book-paper",
        name: "Book Paper",
        subtitle: "Soft archival paperback",
        isDark: false,
        paperHex: "#E3DBC9",
        surfaceHex: "#DAD2BF",
        sidebarHex: "#D4CBB7",
        borderHex: "#BEB49D",
        inkHex: "#23201B",
        inkMutedHex: "#645C50",
        accentHex: "#5C4125",
        selectionHex: "#CDC1A8"
    )

    static let einkNight = SeekerTheme(
        id: "eink-night",
        name: "E-Ink Night",
        subtitle: "Deep matte charcoal ink",
        isDark: true,
        paperHex: "#1A1B19",
        surfaceHex: "#21221F",
        sidebarHex: "#161715",
        borderHex: "#30322D",
        inkHex: "#CCCAC2",
        inkMutedHex: "#88877F",
        accentHex: "#C0B296",
        selectionHex: "#353730"
    )

    static let amberLamp = SeekerTheme(
        id: "amber-lamp",
        name: "Amber Lamp",
        subtitle: "Late-night warm dark ink",
        isDark: true,
        paperHex: "#1B1814",
        surfaceHex: "#231F19",
        sidebarHex: "#16130F",
        borderHex: "#362F25",
        inkHex: "#D2C7B4",
        inkMutedHex: "#908270",
        accentHex: "#D09A5A",
        selectionHex: "#3A3125"
    )

    static let all: [SeekerTheme] = [
        .cartaDay,
        .kindleWarm,
        .remarkableMatte,
        .cottonRag,
        .sageStone,
        .bookPaper,
        .einkNight,
        .amberLamp
    ]

    static func find(id: String) -> SeekerTheme {
        let key = id.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return all.first { $0.id == key || $0.name.lowercased() == key } ?? .cartaDay
    }

    /// Deep E-Ink Immersion variant used by Zen E-Ink Mode.
    /// Light papers drop a touch of luminance and gain warmth (less glare), while ink
    /// deepens for crisper glyph edges. Night papers sink deeper and their ink softens
    /// slightly to kill bright-text halation. Secondary chrome tones recede into paper.
    var zen: SeekerTheme {
        let m = EInkColorMath.mix
        let zPaper: String
        let zSurface: String
        let zSidebar: String
        let zInk: String
        if isDark {
            zPaper = m(paperHex, "#0E0F0D", 0.30)
            zSurface = m(surfaceHex, "#0E0F0D", 0.30)
            zSidebar = m(sidebarHex, "#0E0F0D", 0.30)
            zInk = m(inkHex, "#BDB7A9", 0.20)
        } else {
            zPaper = m(paperHex, "#D8D2C5", 0.18)
            zSurface = m(surfaceHex, "#D8D2C5", 0.18)
            zSidebar = m(sidebarHex, "#D8D2C5", 0.18)
            zInk = m(inkHex, "#0D0E0C", 0.38)
        }
        return SeekerTheme(
            id: id + "-zen",
            name: name,
            subtitle: subtitle,
            isDark: isDark,
            paperHex: zPaper,
            surfaceHex: zSurface,
            sidebarHex: zSidebar,
            borderHex: m(borderHex, zPaper, 0.35),
            inkHex: zInk,
            inkMutedHex: m(inkMutedHex, zPaper, 0.12),
            accentHex: accentHex,
            selectionHex: m(selectionHex, zPaper, 0.15)
        )
    }

    /// Applies optical ink-density / crispness calibration (`0.0` = softest matte ink,
    /// `0.5` = calibrated Carta baseline, `1.0` = deepest Carta 1300 crispness) and
    /// optionally shifts into the Deep E-Ink Immersion (`zen`) palette.
    func calibrated(crispness: Double, zen: Bool = false) -> SeekerTheme {
        let base = zen ? self.zen : self
        let clamped = min(max(crispness, 0.0), 1.0)
        let delta = (clamped - 0.5) * 2.0 // -1.0 ... +1.0
        guard abs(delta) > 0.01 else { return base }

        let m = EInkColorMath.mix
        let cPaper: String
        let cInk: String
        let cMuted: String

        if base.isDark {
            if delta > 0 {
                cPaper = m(base.paperHex, "#111210", delta * 0.22)
                cInk = m(base.inkHex, "#E5E1D6", delta * 0.30)
                cMuted = m(base.inkMutedHex, "#A8A49B", delta * 0.18)
            } else {
                let s = -delta
                cPaper = m(base.paperHex, "#242522", s * 0.14)
                cInk = m(base.inkHex, base.paperHex, s * 0.14)
                cMuted = m(base.inkMutedHex, base.paperHex, s * 0.10)
            }
        } else {
            if delta > 0 {
                cPaper = m(base.paperHex, "#ECEAE3", delta * 0.08)
                cInk = m(base.inkHex, "#0B0C0A", delta * 0.55)
                cMuted = m(base.inkMutedHex, "#3B3C38", delta * 0.20)
            } else {
                let s = -delta
                cPaper = m(base.paperHex, "#D4D0C6", s * 0.12)
                cInk = m(base.inkHex, base.paperHex, s * 0.14)
                cMuted = m(base.inkMutedHex, base.paperHex, s * 0.10)
            }
        }

        let tag = Int((clamped * 100).rounded())
        return SeekerTheme(
            id: "\(base.id)-c\(tag)",
            name: base.name,
            subtitle: base.subtitle,
            isDark: base.isDark,
            paperHex: cPaper,
            surfaceHex: base.surfaceHex,
            sidebarHex: base.sidebarHex,
            borderHex: base.borderHex,
            inkHex: cInk,
            inkMutedHex: cMuted,
            accentHex: base.accentHex,
            selectionHex: base.selectionHex
        )
    }
}

// MARK: - E-Ink Color Math

enum EInkColorMath {
    static func components(_ hex: String) -> (r: Double, g: Double, b: Double) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        return (
            Double((int >> 16) & 0xFF) / 255.0,
            Double((int >> 8) & 0xFF) / 255.0,
            Double(int & 0xFF) / 255.0
        )
    }

    static func hex(r: Double, g: Double, b: Double) -> String {
        func byte(_ v: Double) -> Int { Int((min(max(v, 0), 1) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", byte(r), byte(g), byte(b))
    }

    /// Linear sRGB-space mix: `t = 0` returns `a`, `t = 1` returns `b`.
    static func mix(_ a: String, _ b: String, _ t: Double) -> String {
        let ca = components(a)
        let cb = components(b)
        return hex(
            r: ca.r + (cb.r - ca.r) * t,
            g: ca.g + (cb.g - ca.g) * t,
            b: ca.b + (cb.b - ca.b) * t
        )
    }
}

// MARK: - Procedural E-Ink Paper Grain & Frontlight Warmth Overlay

enum PaperGrainTexture {
    /// Legacy single-scale monochrome grain (still used by Typewriter paper).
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

    /// Multi-scale, seamlessly tiling e-paper surface, centred on 50% gray so it can be
    /// soft-light blended without shifting overall paper luminance or cover colours:
    ///  - per-pixel mineral grain (the matte anti-glare film)
    ///  - ~2px and ~4px micro-capsule clumping (electrophoretic capsule texture)
    ///  - ~32px low-frequency mottling (paper "cloud")
    ///  - sparse short organic fibers
    /// The 256px bitmap is presented at 128pt so every texel maps 1:1 to a Retina pixel.
    static let einkMatte: NSImage = {
        let size = 256
        var seed: UInt64 = 0xE1_4C7A_9E5E_ED01
        func rnd() -> Double {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Double((seed >> 33) & 0xFFFFFF) / Double(0xFFFFFF)
        }
        func lattice(_ cells: Int) -> [Double] {
            (0..<(cells * cells)).map { _ in rnd() * 2 - 1 }
        }
        func sample(_ lat: [Double], _ cells: Int, _ x: Int, _ y: Int) -> Double {
            let cellSize = Double(size) / Double(cells)
            let fx = Double(x) / cellSize
            let fy = Double(y) / cellSize
            let x0 = Int(fx) % cells, y0 = Int(fy) % cells
            let x1 = (x0 + 1) % cells, y1 = (y0 + 1) % cells
            var tx = fx - fx.rounded(.down)
            var ty = fy - fy.rounded(.down)
            tx = tx * tx * (3 - 2 * tx)
            ty = ty * ty * (3 - 2 * ty)
            let top = lat[y0 * cells + x0] + (lat[y0 * cells + x1] - lat[y0 * cells + x0]) * tx
            let bottom = lat[y1 * cells + x0] + (lat[y1 * cells + x1] - lat[y1 * cells + x0]) * tx
            return top + (bottom - top) * ty
        }

        let capsulesFine = lattice(128)
        let capsules = lattice(64)
        let mottle = lattice(8)
        var field = [Double](repeating: 0, count: size * size)
        for y in 0..<size {
            for x in 0..<size {
                let fine = (rnd() + rnd() + rnd()) / 1.5 - 1.0
                field[y * size + x] = fine * 0.40
                    + sample(capsulesFine, 128, x, y) * 0.25
                    + sample(capsules, 64, x, y) * 0.22
                    + sample(mottle, 8, x, y) * 0.13
            }
        }

        // Sparse organic fibers (wrap around edges so the tile stays seamless)
        for _ in 0..<160 {
            let length = 6 + Int(rnd() * 20)
            let angle = rnd() * Double.pi
            let shade = (rnd() < 0.5 ? -1.0 : 1.0) * (0.14 + rnd() * 0.18)
            var px = rnd() * Double(size)
            var py = rnd() * Double(size)
            var dx = cos(angle), dy = sin(angle)
            for step in 0..<length {
                let ix = ((Int(px) % size) + size) % size
                let iy = ((Int(py) % size) + size) % size
                let taper = 1.0 - abs(Double(step) / Double(length) - 0.5) * 1.2
                field[iy * size + ix] += shade * taper
                dx += (rnd() - 0.5) * 0.18
                dy += (rnd() - 0.5) * 0.18
                px += dx
                py += dy
            }
        }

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
        if let data = rep.bitmapData {
            for i in 0..<(size * size) {
                let v = UInt8(min(max(128.0 + field[i] * 60.0, 0), 255))
                let offset = i * 4
                data[offset] = v
                data[offset + 1] = v
                data[offset + 2] = v
                data[offset + 3] = 255
            }
        }

        let img = NSImage(size: NSSize(width: size / 2, height: size / 2))
        img.addRepresentation(rep)
        return img
    }()
}

/// Full-window e-paper physics layer: dual-LED frontlight, matte micro-capsule grain and
/// ambient diffuse edge falloff. All layers are hit-test transparent.
struct EInkSurfaceOverlay: View {
    let theme: SeekerTheme
    let warmth: Double      // 0.0 (neutral) ... 1.0 (warm amber frontlight)
    let grain: Double       // 0.0 (smooth) ... 1.0 (tactile paper grain)
    var matte: Double = 0.5 // 0.0 (flat) ... 1.0 (pronounced ambient edge falloff)
    /// When true (Library shelf, closed book covers) colour tints and falloff are skipped
    /// so cover artwork renders in full, rich colour; only neutral grain remains.
    var protectsColorArt: Bool = false
    /// Deep E-Ink Immersion: slightly warmer, more tactile, softer edges.
    var isZen: Bool = false

    var body: some View {
        let w = protectsColorArt ? 0 : min(1, warmth + (isZen ? 0.10 : 0))
        let g = protectsColorArt ? grain * 0.28 : (isZen ? max(grain, 0.45) : grain)
        let m = protectsColorArt ? 0 : (isZen ? max(matte, 0.65) : matte)

        ZStack {
            // Dual-LED frontlight: red channel is untouched, so warmth pulls blue/green
            // out of the bright paper while dark ink stays crisp (no muddy brown cast).
            if w > 0.01 {
                Color(red: 1.0, green: 0.89, blue: 0.72)
                    .opacity(theme.isDark ? w * 0.30 : w * 0.38)
                    .blendMode(.multiply)
            }

            // Luminance-neutral matte micro-capsule grain (breaks glossy LCD feel)
            if g > 0.01 {
                Image(nsImage: PaperGrainTexture.einkMatte)
                    .resizable(resizingMode: .tile)
                    .opacity(theme.isDark ? g * 0.55 : g * 0.85)
                    .blendMode(.softLight)
            }

            // Ultra-gentle ambient diffuse falloff toward the bezel
            if m > 0.01 {
                GeometryReader { geo in
                    let radius = (geo.size.width * geo.size.width + geo.size.height * geo.size.height).squareRoot() / 2
                    RadialGradient(
                        gradient: Gradient(stops: [
                            .init(color: .clear, location: 0.0),
                            .init(color: .clear, location: 0.55),
                            .init(color: Color.black.opacity((theme.isDark ? 0.12 : 0.06) * m), location: 1.0)
                        ]),
                        center: .center,
                        startRadius: 0,
                        endRadius: max(radius, 1)
                    )
                }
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
