import Foundation
import SwiftUI
import SeekerCore

// MARK: - Bible Translations & Heirloom Leather Bindings

enum BibleTranslation: String, CaseIterable, Identifiable, Codable {
    case kjv = "KJV"
    case bsb = "BSB"
    case fbv = "FBV"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .kjv: return "KJV"
        case .bsb: return "BSB"
        case .fbv: return "FBV"
        }
    }

    var fullName: String {
        switch self {
        case .kjv: return "King James Version (1769)"
        case .bsb: return "Berean Standard Bible"
        case .fbv: return "Free Bible Version"
        }
    }

    /// Translation identifier on the Free Use Bible API (`bible.helloao.org`).
    var helloAOID: String {
        switch self {
        case .kjv: return "eng_kjv"
        case .bsb: return "BSB"
        case .fbv: return "eng_fbv"
        }
    }

    var styleSummary: String {
        switch self {
        case .kjv: return "Classic traditional"
        case .bsb: return "Modern balanced"
        case .fbv: return "Readable modern"
        }
    }

    var licenseSummary: String {
        switch self {
        case .kjv: return "Public Domain"
        case .bsb: return "Public Domain (CC0)"
        case .fbv: return "CC BY-SA 4.0 · Dr. Jonathan Gallagher"
        }
    }

    /// Smoothly migrates legacy saved preferences (e.g. removed translations) to an open-licensed equivalent.
    static func fromSavedRawValue(_ raw: String?) -> BibleTranslation? {
        guard let raw else { return nil }
        if let exact = BibleTranslation(rawValue: raw) { return exact }
        if raw.uppercased() == "NLT" { return .fbv }
        return nil
    }
}

enum HeirloomBinding: String, CaseIterable, Identifiable {
    case imperialBlue = "Imperial Blue"
    case britishTan = "British Tan"
    case firebrickRed = "Firebrick Red"
    case blackGoatskin = "Black Goatskin"
    case forestGreen = "Forest Green"

    var id: String { rawValue }

    var leatherColors: [Color] {
        switch self {
        case .imperialBlue: return [Color(hex: "#1E3557"), Color(hex: "#101E33")]
        case .britishTan: return [Color(hex: "#8F4F26"), Color(hex: "#5B2F13")]
        case .firebrickRed: return [Color(hex: "#732026"), Color(hex: "#451014")]
        case .blackGoatskin: return [Color(hex: "#262629"), Color(hex: "#101012")]
        case .forestGreen: return [Color(hex: "#1E4534"), Color(hex: "#0F261C")]
        }
    }

    var linerColor: Color {
        switch self {
        case .imperialBlue: return Color(hex: "#13223A")
        case .britishTan: return Color(hex: "#4B260F")
        case .firebrickRed: return Color(hex: "#3D0D11")
        case .blackGoatskin: return Color(hex: "#161618")
        case .forestGreen: return Color(hex: "#122C20")
        }
    }

    var stitchColor: Color {
        switch self {
        case .imperialBlue: return Color(hex: "#2F4E7A")
        case .britishTan: return Color(hex: "#B5713E")
        case .firebrickRed: return Color(hex: "#98363D")
        case .blackGoatskin: return Color(hex: "#3E3E44")
        case .forestGreen: return Color(hex: "#32644D")
        }
    }

    var goldFoil: Color {
        switch self {
        case .britishTan: return Color(hex: "#EAC97A")
        default: return Color(hex: "#E5C168")
        }
    }

    var artGiltEdge: Color {
        Color(hex: "#A8262A") // Classic red-under-gold art-gilt page edge
    }

    var ribbonColors: [Color] {
        switch self {
        case .imperialBlue: return [Color(hex: "#1E3A63"), Color(hex: "#8C2228"), Color(hex: "#C8A04A")]
        case .britishTan: return [Color(hex: "#5C3016"), Color(hex: "#C8A04A"), Color(hex: "#D8CEB8")]
        case .firebrickRed: return [Color(hex: "#7A1C22"), Color(hex: "#C8A04A"), Color(hex: "#262628")]
        case .blackGoatskin: return [Color(hex: "#7E1F26"), Color(hex: "#C8A04A"), Color(hex: "#222224")]
        case .forestGreen: return [Color(hex: "#1F4B36"), Color(hex: "#C8A04A"), Color(hex: "#D8CEB8")]
        }
    }
}

enum LeatherYappStyle: String, CaseIterable, Identifiable {
    case full = "Full Yapp"
    case half = "Half Yapp"
    case none = "No Yapp"

    var id: String { rawValue }

    /// Extra leather overhang per side (left & right) beyond the gilded page block
    var horizontalLip: CGFloat {
        switch self {
        case .full: return 22
        case .half: return 13
        case .none: return 4
        }
    }

    /// Extra leather overhang on top & bottom beyond the gilded page block
    var verticalLip: CGFloat {
        switch self {
        case .full: return 19
        case .half: return 11
        case .none: return 4
        }
    }

    var cornerRadius: CGFloat {
        switch self {
        case .full: return 18
        case .half: return 13
        case .none: return 7
        }
    }

    var shadowRadius: CGFloat {
        switch self {
        case .full: return 30
        case .half: return 22
        case .none: return 14
        }
    }

    var shadowY: CGFloat {
        switch self {
        case .full: return 15
        case .half: return 10
        case .none: return 6
        }
    }

    var showCornerPleats: Bool {
        self == .full
    }
}

enum BibleColumnLayout: String, CaseIterable, Identifiable {
    case single = "Single Column"
    case double = "Double Column"
    var id: String { rawValue }
}

enum BibleTextFormat: String, CaseIterable, Identifiable {
    case verseByVerse = "Verse by Verse"
    case paragraph = "Paragraph"
    var id: String { rawValue }
}

enum BibleSidebarTab: String, CaseIterable, Identifiable {
    case notes = "Notes"
    case highlights = "Highlights"
    case search = "Search"
    var id: String { rawValue }
}

// MARK: - Bible Highlighting

enum BibleHighlightColor: String, CaseIterable, Identifiable, Codable {
    case yellow
    case amber
    case sage
    case rose
    case sky

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .yellow: return "Sunlight"
        case .amber: return "Warm Amber"
        case .sage: return "Sage Green"
        case .rose: return "Dusty Rose"
        case .sky: return "Sky Blue"
        }
    }

    var swatchColor: Color {
        switch self {
        case .yellow: return Color(hex: "#F2D66B")
        case .amber: return Color(hex: "#E8A85A")
        case .sage: return Color(hex: "#8BBF94")
        case .rose: return Color(hex: "#DF8FA0")
        case .sky: return Color(hex: "#7FB6DF")
        }
    }

    /// Subtle Bible-study highlighter wash tailored for cream India paper vs E-Ink light/dark
    func fill(isDark: Bool) -> Color {
        switch self {
        case .yellow:
            return isDark ? Color(hex: "#E8C84A").opacity(0.24) : Color(hex: "#F6DF78").opacity(0.46)
        case .amber:
            return isDark ? Color(hex: "#DF9442").opacity(0.24) : Color(hex: "#F0B66B").opacity(0.38)
        case .sage:
            return isDark ? Color(hex: "#72B07E").opacity(0.24) : Color(hex: "#9CD0A5").opacity(0.38)
        case .rose:
            return isDark ? Color(hex: "#D67A8E").opacity(0.24) : Color(hex: "#ECA2B1").opacity(0.38)
        case .sky:
            return isDark ? Color(hex: "#6AA4D4").opacity(0.24) : Color(hex: "#95C7EB").opacity(0.38)
        }
    }

    var accentEdge: Color {
        swatchColor.opacity(0.85)
    }
}

struct BibleVerseHighlight: Identifiable, Codable, Hashable {
    let id: String // "\(bookNumber)-\(chapter)-\(verse)"
    let bookNumber: Int
    let chapter: Int
    let verse: Int
    var color: BibleHighlightColor
    var versePreview: String
    var translation: String
    var createdAt: Date

    static func key(book: Int, chapter: Int, verse: Int) -> String {
        "\(book)-\(chapter)-\(verse)"
    }

    var referenceTitle: String {
        "\(BibleCanon.book(number: bookNumber).name) \(chapter):\(verse)"
    }
}

// MARK: - Personal Verse Margin Notes

struct BibleVerseNote: Identifiable, Codable, Hashable {
    let id: String // "\(bookNumber)-\(chapter)-\(verse)"
    let bookNumber: Int
    let chapter: Int
    let verse: Int
    var noteText: String
    var versePreview: String
    var translation: String
    var updatedAt: Date

    static func key(book: Int, chapter: Int, verse: Int) -> String {
        "\(book)-\(chapter)-\(verse)"
    }

    var referenceTitle: String {
        "\(BibleCanon.book(number: bookNumber).name) \(chapter):\(verse)"
    }
}

// MARK: - Red-Letter Edition (Words of Christ Across Gospels, Acts & Revelation)

enum BibleRedLetter {
    enum MatchKind {
        case none
        case full
        case partial
    }

    struct ChapterSpec {
        let full: [ClosedRange<Int>]
        let partial: [Int]

        init(full: [ClosedRange<Int>] = [], partial: [Int] = []) {
            self.full = full
            self.partial = partial
        }
    }

    /// Traditional rubric crimson on cream/light paper; soft readable crimson-coral on dark/night surfaces
    static func crimsonColor(isDark: Bool) -> Color {
        isDark ? Color(hex: "#E26D6D") : Color(hex: "#8E1D21")
    }

    static func matchKind(book: Int, chapter: Int, verse: Int) -> MatchKind {
        guard let spec = table["\(book)-\(chapter)"] else { return .none }
        if spec.partial.contains(verse) { return .partial }
        for range in spec.full where range.contains(verse) {
            return .full
        }
        return .none
    }

    /// Splits a verse into regular-ink and rubric-crimson segments when Red-Letter Edition is active.
    static func segments(book: Int, chapter: Int, verse: Int, text: String) -> [(text: String, isRedLetter: Bool)] {
        switch matchKind(book: book, chapter: chapter, verse: verse) {
        case .none:
            return [(text, false)]
        case .full:
            return [(text, true)]
        case .partial:
            return splitPartialSpeech(text)
        }
    }

    private static func splitPartialSpeech(_ text: String) -> [(text: String, isRedLetter: Bool)] {
        // 1. Modern translations (BSB / FBV) mark direct speech with curly or straight quotation marks.
        if let quoted = splitByQuotationMarks(text, open: "“", close: "”") {
            return quoted
        }
        if let quoted = splitByStraightQuotes(text) {
            return quoted
        }

        // 2. KJV has no quotation marks — detect standard narrative speech-introducer clauses.
        let introducers = [
            "answered and said unto them, ",
            "answered and said unto him, ",
            "answered and said unto her, ",
            "answered and said, ",
            "spake unto them, saying, ",
            "spake unto him, saying, ",
            "spake unto her, saying, ",
            "saying unto them, ",
            "saying unto him, ",
            "saith unto them, ",
            "saith unto him, ",
            "saith unto her, ",
            "said unto them, ",
            "said unto him, ",
            "said unto her, ",
            "cried and said, ",
            "cried, saying, ",
            "spake, saying, ",
            "answered, ",
            "saying, ",
            "saith, ",
            "said, "
        ]

        let lowered = text.lowercased()
        for intro in introducers {
            if let range = lowered.range(of: intro) {
                let splitIdx = range.upperBound
                let lead = String(text[..<splitIdx])
                let speech = String(text[splitIdx...])
                if !speech.isEmpty {
                    return [(lead, false), (speech, true)]
                }
            }
        }

        // Fallback: highlight the full verse if no narrative introducer was matched.
        return [(text, true)]
    }

    private static func splitByQuotationMarks(_ text: String, open: Character, close: Character) -> [(text: String, isRedLetter: Bool)]? {
        guard text.contains(open) else { return nil }
        var result: [(String, Bool)] = []
        var buffer = ""
        var inQuote = false
        var foundQuote = false

        for ch in text {
            if ch == open && !inQuote {
                if !buffer.isEmpty {
                    result.append((buffer, false))
                    buffer = ""
                }
                inQuote = true
                foundQuote = true
                buffer.append(ch)
            } else if ch == close && inQuote {
                buffer.append(ch)
                result.append((buffer, true))
                buffer = ""
                inQuote = false
            } else {
                buffer.append(ch)
            }
        }
        if !buffer.isEmpty {
            result.append((buffer, inQuote))
        }
        return foundQuote ? result : nil
    }

    private static func splitByStraightQuotes(_ text: String) -> [(text: String, isRedLetter: Bool)]? {
        guard text.contains("\"") else { return nil }
        var result: [(String, Bool)] = []
        var buffer = ""
        var inQuote = false
        var foundQuote = false

        for ch in text {
            if ch == "\"" {
                if !inQuote {
                    if !buffer.isEmpty {
                        result.append((buffer, false))
                        buffer = ""
                    }
                    inQuote = true
                    foundQuote = true
                    buffer.append(ch)
                } else {
                    buffer.append(ch)
                    result.append((buffer, true))
                    buffer = ""
                    inQuote = false
                }
            } else {
                buffer.append(ch)
            }
        }
        if !buffer.isEmpty {
            result.append((buffer, inQuote))
        }
        return foundQuote ? result : nil
    }

    /// Comprehensive Red-Letter verse table covering Matthew, Mark, Luke, John, Acts, and Revelation.
    private static let table: [String: ChapterSpec] = [
        // MARK: Matthew (40)
        "40-3": .init(partial: [15]),
        "40-4": .init(partial: [4, 7, 10, 17, 19]),
        "40-5": .init(full: [3...48]),
        "40-6": .init(full: [1...34]),
        "40-7": .init(full: [1...27]),
        "40-8": .init(full: [11...12], partial: [3, 4, 7, 10, 13, 20, 22, 26, 32]),
        "40-9": .init(full: [5...6, 13...13, 16...17, 38...38], partial: [2, 4, 9, 12, 15, 22, 24, 28, 29, 30, 37]),
        "40-10": .init(full: [6...42], partial: [5]),
        "40-11": .init(full: [5...6, 8...24, 26...30], partial: [4, 7, 25]),
        "40-12": .init(full: [4...8, 12...12, 26...37, 40...45, 49...50], partial: [3, 11, 13, 25, 39, 48]),
        "40-13": .init(full: [4...9, 12...23, 25...30, 32...32, 38...50, 52...52], partial: [3, 11, 24, 31, 33, 37, 51, 57]),
        "40-14": .init(partial: [16, 18, 27, 29, 31]),
        "40-15": .init(full: [4...9, 11...11, 14...14, 17...20], partial: [3, 10, 13, 16, 24, 26, 28, 32, 34]),
        "40-16": .init(full: [3...4, 9...11, 18...19, 25...28], partial: [2, 6, 8, 13, 15, 17, 23, 24]),
        "40-17": .init(full: [12...12, 21...21, 23...23, 27...27], partial: [7, 9, 11, 17, 20, 22, 25, 26]),
        "40-18": .init(full: [4...20, 23...35], partial: [3, 22]),
        "40-19": .init(full: [5...6, 9...9, 12...12, 18...19, 24...24, 29...30], partial: [4, 8, 11, 14, 17, 21, 23, 26, 28]),
        "40-20": .init(full: [1...16, 19...19, 26...28], partial: [18, 21, 22, 23, 25, 32]),
        "40-21": .init(full: [3...3, 22...22, 25...25, 29...30, 32...40, 43...44], partial: [2, 13, 16, 19, 21, 24, 27, 28, 31, 42]),
        "40-22": .init(full: [2...14, 30...32, 38...40, 44...45], partial: [18, 20, 21, 29, 37, 42, 43]),
        "40-23": .init(full: [2...39]),
        "40-24": .init(full: [5...51], partial: [2, 4]),
        "40-25": .init(full: [1...46]),
        "40-26": .init(full: [11...13, 24...24, 28...29, 32...32, 41...41, 46...46, 53...54], partial: [2, 10, 18, 21, 23, 25, 26, 27, 31, 34, 36, 38, 39, 40, 42, 45, 50, 52, 55, 64]),
        "40-27": .init(partial: [11, 46]),
        "40-28": .init(full: [19...20], partial: [9, 10, 18]),

        // MARK: Mark (41)
        "41-1": .init(partial: [15, 17, 25, 38, 41, 44]),
        "41-2": .init(full: [9...11, 20...22, 26...28], partial: [5, 8, 14, 17, 19, 25]),
        "41-3": .init(full: [24...30, 34...35], partial: [3, 4, 5, 23, 33]),
        "41-4": .init(full: [3...9, 12...20, 22...23, 25...25, 27...29, 31...32], partial: [11, 21, 24, 26, 30, 35, 39, 40]),
        "41-5": .init(partial: [8, 9, 19, 30, 34, 36, 39, 41]),
        "41-6": .init(full: [11...11], partial: [4, 10, 31, 37, 38, 50]),
        "41-7": .init(full: [7...8, 10...13, 15...16, 19...19, 21...23], partial: [6, 9, 14, 18, 20, 27, 29, 34]),
        "41-8": .init(full: [3...3, 18...20, 35...38], partial: [2, 5, 12, 15, 17, 21, 26, 27, 29, 33, 34]),
        "41-9": .init(full: [13...13, 40...50], partial: [1, 12, 16, 19, 21, 23, 25, 29, 31, 33, 35, 37, 39]),
        "41-10": .init(full: [6...9, 12...12, 15...15, 19...19, 25...25, 30...31, 34...34, 40...40, 43...45], partial: [3, 5, 11, 14, 18, 21, 23, 24, 27, 29, 33, 36, 38, 39, 42, 49, 51, 52]),
        "41-11": .init(full: [3...3, 23...26, 30...30], partial: [2, 14, 17, 22, 29, 33]),
        "41-12": .init(full: [2...11, 25...27, 30...31, 36...37, 39...40, 44...44], partial: [1, 15, 16, 17, 24, 29, 34, 35, 38, 43]),
        "41-13": .init(full: [6...37], partial: [2, 5]),
        "41-14": .init(full: [7...9, 14...15, 21...21, 25...25, 28...28, 38...38, 42...42, 49...49], partial: [6, 13, 18, 20, 22, 24, 27, 30, 32, 34, 36, 37, 41, 48, 62]),
        "41-15": .init(partial: [2, 34]),
        "41-16": .init(full: [16...18], partial: [15]),

        // MARK: Luke (42)
        "42-2": .init(partial: [49]),
        "42-4": .init(full: [18...19, 24...27], partial: [4, 8, 12, 21, 23, 35, 43]),
        "42-5": .init(full: [23...24, 32...32, 35...35, 37...39], partial: [4, 10, 13, 14, 20, 22, 27, 31, 34, 36]),
        "42-6": .init(full: [4...4, 21...38, 40...49], partial: [3, 5, 8, 9, 10, 20, 39]),
        "42-7": .init(full: [23...23, 25...28, 32...35, 41...42, 45...47], partial: [9, 14, 22, 24, 31, 40, 43, 44, 48, 50]),
        "42-8": .init(full: [5...8, 11...18], partial: [10, 21, 22, 25, 30, 39, 45, 46, 48, 50, 52, 54]),
        "42-9": .init(full: [4...5, 24...27, 44...44, 56...56], partial: [3, 13, 14, 18, 20, 22, 23, 41, 48, 50, 55, 58, 59, 60, 62]),
        "42-10": .init(full: [3...16, 19...20, 22...22, 24...24, 31...36, 42...42], partial: [2, 18, 21, 23, 26, 28, 30, 37, 41]),
        "42-11": .init(full: [3...4, 6...13, 18...26, 30...36, 40...44, 47...52], partial: [2, 5, 17, 28, 29, 39, 46]),
        "42-12": .init(full: [2...12, 17...21, 23...40, 43...59], partial: [1, 14, 15, 16, 22, 42]),
        "42-13": .init(full: [3...5, 7...9, 16...16, 19...19, 21...21, 25...30, 33...35], partial: [2, 6, 12, 15, 18, 20, 24, 32]),
        "42-14": .init(full: [8...11, 13...14, 17...24, 26...35], partial: [3, 5, 12, 16]),
        "42-15": .init(full: [4...10, 12...32], partial: [11]),
        "42-16": .init(full: [2...13, 16...31], partial: [1, 15]),
        "42-17": .init(full: [2...4, 7...10, 18...18, 21...21, 23...37], partial: [1, 6, 14, 17, 19, 20, 22]),
        "42-18": .init(full: [3...5, 7...8, 10...14, 17...17, 20...20, 25...25, 30...33], partial: [2, 6, 16, 19, 22, 24, 27, 29, 41, 42]),
        "42-19": .init(full: [10...10, 13...27, 31...31, 43...44], partial: [5, 9, 12, 30, 40, 42, 46]),
        "42-20": .init(full: [4...4, 10...16, 18...18, 24...24, 35...38, 42...44, 46...47], partial: [3, 8, 9, 17, 23, 25, 34, 41]),
        "42-21": .init(full: [4...4, 6...6, 9...28, 30...36], partial: [3, 8, 29]),
        "42-22": .init(full: [11...12, 16...16, 18...18, 21...22, 26...30, 32...32, 37...37, 53...53, 68...69], partial: [8, 10, 15, 17, 19, 20, 25, 31, 34, 35, 36, 38, 40, 42, 46, 48, 51, 52, 67, 70]),
        "42-23": .init(full: [29...31], partial: [3, 28, 34, 43, 46]),
        "42-24": .init(full: [26...26, 39...39, 47...49], partial: [17, 19, 25, 36, 38, 41, 44, 46]),

        // MARK: John (43)
        "43-1": .init(partial: [38, 39, 42, 43, 47, 48, 50, 51]),
        "43-2": .init(partial: [4, 7, 8, 16, 19]),
        "43-3": .init(full: [6...8, 11...21], partial: [3, 5, 10]),
        "43-4": .init(full: [14...14, 18...18, 22...24, 35...38], partial: [7, 10, 13, 16, 17, 21, 26, 32, 34, 48, 50]),
        "43-5": .init(full: [20...47], partial: [6, 8, 14, 17, 19]),
        "43-6": .init(full: [27...27, 33...33, 36...40, 44...51, 54...58, 62...64], partial: [5, 10, 12, 20, 26, 29, 32, 35, 43, 53, 61, 65, 67, 70]),
        "43-7": .init(full: [7...8, 17...19, 22...24, 29...29, 34...34, 38...38], partial: [6, 16, 21, 28, 33, 37]),
        "43-8": .init(full: [15...18, 24...24, 26...26, 29...29, 32...32, 35...38, 40...40, 43...47, 50...51, 55...56], partial: [7, 10, 11, 12, 14, 19, 21, 23, 25, 28, 31, 34, 39, 41, 42, 49, 54, 58]),
        "43-9": .init(full: [4...5], partial: [3, 7, 35, 37, 39, 41]),
        "43-10": .init(full: [1...5, 8...18, 26...30, 35...38], partial: [7, 25, 32, 34]),
        "43-11": .init(full: [10...10, 15...15, 26...26, 42...42], partial: [4, 7, 9, 11, 14, 23, 25, 34, 39, 40, 41, 43, 44]),
        "43-12": .init(full: [8...8, 24...27, 31...32, 36...36, 45...50], partial: [7, 23, 28, 30, 35, 44]),
        "43-13": .init(full: [11...11, 13...20, 32...35], partial: [7, 8, 10, 12, 21, 26, 27, 31, 36, 38]),
        "43-14": .init(full: [1...4, 7...7, 10...21, 24...31], partial: [6, 9, 23]),
        "43-15": .init(full: [1...27]),
        "43-16": .init(full: [1...16, 20...28, 32...33], partial: [19, 31]),
        "43-17": .init(full: [2...26], partial: [1]),
        "43-18": .init(full: [21...21], partial: [4, 5, 7, 8, 11, 20, 23, 34, 36, 37]),
        "43-19": .init(partial: [11, 26, 27, 28, 30]),
        "43-20": .init(full: [23...23], partial: [15, 16, 17, 19, 21, 22, 27, 29]),
        "43-21": .init(full: [19...19], partial: [5, 6, 10, 12, 15, 16, 17, 18, 22]),

        // MARK: Acts (44)
        "44-1": .init(full: [5...5, 8...8], partial: [4, 7]),
        "44-9": .init(full: [6...6, 12...12, 16...16], partial: [4, 5, 10, 11, 15]),
        "44-18": .init(full: [10...10], partial: [9]),
        "44-20": .init(partial: [35]),
        "44-22": .init(partial: [7, 8, 10, 18, 21]),
        "44-23": .init(partial: [11]),
        "44-26": .init(full: [16...18], partial: [14, 15]),

        // MARK: Revelation (66)
        "66-1": .init(full: [8...8, 18...20], partial: [11, 17]),
        "66-2": .init(full: [1...29]),
        "66-3": .init(full: [1...22]),
        "66-16": .init(full: [15...15]),
        "66-21": .init(full: [7...8], partial: [5, 6]),
        "66-22": .init(full: [7...7, 12...16], partial: [20])
    ]
}

// MARK: - Interactive Satin Ribbon Bookmarks

struct BibleRibbonBookmark: Identifiable, Codable, Hashable {
    let id: Int // 0, 1, 2
    var bookNumber: Int
    var chapter: Int

    var referenceTitle: String {
        "\(BibleCanon.book(number: bookNumber).name) \(chapter)"
    }

    static let defaults: [BibleRibbonBookmark] = [
        .init(id: 0, bookNumber: 1, chapter: 1),    // Genesis 1
        .init(id: 1, bookNumber: 19, chapter: 23),  // Psalms 23
        .init(id: 2, bookNumber: 43, chapter: 1)    // John 1
    ]
}

// MARK: - Bible Models

struct BibleBookInfo: Identifiable, Hashable {
    let number: Int // 1..66
    let name: String
    let chapters: Int
    let testament: String // "OT" or "NT"
    var id: Int { number }
}

struct BibleVerse: Identifiable, Codable, Hashable {
    let number: Int
    let text: String
    var id: Int { number }
}

struct BibleReferenceNote: Identifiable, Hashable {
    let id = UUID()
    let verse: Int
    let kind: String // "Cross-Ref" or "KJV Note" or "Footnote"
    let label: String
    let detail: String
    let targetBookNumber: Int?
    let targetChapter: Int?
}

struct BibleSearchResult: Identifiable, Hashable {
    let id: String
    let bookNumber: Int
    let chapter: Int
    let verse: Int
    let text: String
    let translation: String

    var referenceTitle: String {
        "\(BibleCanon.book(number: bookNumber).name) \(chapter):\(verse)"
    }
}

// MARK: - Complete 66-Book Canon

enum BibleCanon {
    static let books: [BibleBookInfo] = [
        // Old Testament (1–39, 929 chapters)
        .init(number: 1, name: "Genesis", chapters: 50, testament: "OT"),
        .init(number: 2, name: "Exodus", chapters: 40, testament: "OT"),
        .init(number: 3, name: "Leviticus", chapters: 27, testament: "OT"),
        .init(number: 4, name: "Numbers", chapters: 36, testament: "OT"),
        .init(number: 5, name: "Deuteronomy", chapters: 34, testament: "OT"),
        .init(number: 6, name: "Joshua", chapters: 24, testament: "OT"),
        .init(number: 7, name: "Judges", chapters: 21, testament: "OT"),
        .init(number: 8, name: "Ruth", chapters: 4, testament: "OT"),
        .init(number: 9, name: "1 Samuel", chapters: 31, testament: "OT"),
        .init(number: 10, name: "2 Samuel", chapters: 24, testament: "OT"),
        .init(number: 11, name: "1 Kings", chapters: 22, testament: "OT"),
        .init(number: 12, name: "2 Kings", chapters: 25, testament: "OT"),
        .init(number: 13, name: "1 Chronicles", chapters: 29, testament: "OT"),
        .init(number: 14, name: "2 Chronicles", chapters: 36, testament: "OT"),
        .init(number: 15, name: "Ezra", chapters: 10, testament: "OT"),
        .init(number: 16, name: "Nehemiah", chapters: 13, testament: "OT"),
        .init(number: 17, name: "Esther", chapters: 10, testament: "OT"),
        .init(number: 18, name: "Job", chapters: 42, testament: "OT"),
        .init(number: 19, name: "Psalms", chapters: 150, testament: "OT"),
        .init(number: 20, name: "Proverbs", chapters: 31, testament: "OT"),
        .init(number: 21, name: "Ecclesiastes", chapters: 12, testament: "OT"),
        .init(number: 22, name: "Song of Solomon", chapters: 8, testament: "OT"),
        .init(number: 23, name: "Isaiah", chapters: 66, testament: "OT"),
        .init(number: 24, name: "Jeremiah", chapters: 52, testament: "OT"),
        .init(number: 25, name: "Lamentations", chapters: 5, testament: "OT"),
        .init(number: 26, name: "Ezekiel", chapters: 48, testament: "OT"),
        .init(number: 27, name: "Daniel", chapters: 12, testament: "OT"),
        .init(number: 28, name: "Hosea", chapters: 14, testament: "OT"),
        .init(number: 29, name: "Joel", chapters: 3, testament: "OT"),
        .init(number: 30, name: "Amos", chapters: 9, testament: "OT"),
        .init(number: 31, name: "Obadiah", chapters: 1, testament: "OT"),
        .init(number: 32, name: "Jonah", chapters: 4, testament: "OT"),
        .init(number: 33, name: "Micah", chapters: 7, testament: "OT"),
        .init(number: 34, name: "Nahum", chapters: 3, testament: "OT"),
        .init(number: 35, name: "Habakkuk", chapters: 3, testament: "OT"),
        .init(number: 36, name: "Zephaniah", chapters: 3, testament: "OT"),
        .init(number: 37, name: "Haggai", chapters: 2, testament: "OT"),
        .init(number: 38, name: "Zechariah", chapters: 14, testament: "OT"),
        .init(number: 39, name: "Malachi", chapters: 4, testament: "OT"),
        // New Testament (40–66, 260 chapters)
        .init(number: 40, name: "Matthew", chapters: 28, testament: "NT"),
        .init(number: 41, name: "Mark", chapters: 16, testament: "NT"),
        .init(number: 42, name: "Luke", chapters: 24, testament: "NT"),
        .init(number: 43, name: "John", chapters: 21, testament: "NT"),
        .init(number: 44, name: "Acts", chapters: 28, testament: "NT"),
        .init(number: 45, name: "Romans", chapters: 16, testament: "NT"),
        .init(number: 46, name: "1 Corinthians", chapters: 16, testament: "NT"),
        .init(number: 47, name: "2 Corinthians", chapters: 13, testament: "NT"),
        .init(number: 48, name: "Galatians", chapters: 6, testament: "NT"),
        .init(number: 49, name: "Ephesians", chapters: 6, testament: "NT"),
        .init(number: 50, name: "Philippians", chapters: 4, testament: "NT"),
        .init(number: 51, name: "Colossians", chapters: 4, testament: "NT"),
        .init(number: 52, name: "1 Thessalonians", chapters: 5, testament: "NT"),
        .init(number: 53, name: "2 Thessalonians", chapters: 3, testament: "NT"),
        .init(number: 54, name: "1 Timothy", chapters: 6, testament: "NT"),
        .init(number: 55, name: "2 Timothy", chapters: 4, testament: "NT"),
        .init(number: 56, name: "Titus", chapters: 3, testament: "NT"),
        .init(number: 57, name: "Philemon", chapters: 1, testament: "NT"),
        .init(number: 58, name: "Hebrews", chapters: 13, testament: "NT"),
        .init(number: 59, name: "James", chapters: 5, testament: "NT"),
        .init(number: 60, name: "1 Peter", chapters: 5, testament: "NT"),
        .init(number: 61, name: "2 Peter", chapters: 3, testament: "NT"),
        .init(number: 62, name: "1 John", chapters: 5, testament: "NT"),
        .init(number: 63, name: "2 John", chapters: 1, testament: "NT"),
        .init(number: 64, name: "3 John", chapters: 1, testament: "NT"),
        .init(number: 65, name: "Jude", chapters: 1, testament: "NT"),
        .init(number: 66, name: "Revelation", chapters: 22, testament: "NT")
    ]

    static let totalChapters: Int = books.reduce(0) { $0 + $1.chapters } // 1,189

    static func book(number: Int) -> BibleBookInfo {
        books.first { $0.number == number } ?? books[0]
    }

    /// Returns 0.0 (Genesis 1) through 1.0 (Revelation 22) for realistic page-edge thickness proportions.
    static func readingProgress(book: Int, chapter: Int) -> Double {
        var prior = 0
        for b in books {
            if b.number < book {
                prior += b.chapters
            } else {
                break
            }
        }
        let current = prior + max(1, chapter) - 1
        return min(max(Double(current) / Double(max(1, totalChapters - 1)), 0.0), 1.0)
    }

    /// Parses natural references like "John 3:16", "Rom 8", "1 Cor 13:4", "Ps 23", "Gen 1".
    static func parseReference(_ raw: String) -> (book: Int, chapter: Int, verse: Int?)? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let pattern = #"^([1-3]?\s*[A-Za-z][A-Za-z\s\.]+?)\s+(\d+)(?:[:\.,\s]+(\d+))?$"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: trimmed, range: NSRange(trimmed.startIndex..., in: trimmed)),
              let bookRange = Range(match.range(at: 1), in: trimmed),
              let chRange = Range(match.range(at: 2), in: trimmed),
              let chNum = Int(trimmed[chRange]) else {
            return nil
        }

        let bookQuery = trimmed[bookRange]
            .lowercased()
            .replacingOccurrences(of: ".", with: "")
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)

        let verseNum: Int?
        if match.range(at: 3).location != NSNotFound,
           let vRange = Range(match.range(at: 3), in: trimmed) {
            verseNum = Int(trimmed[vRange])
        } else {
            verseNum = nil
        }

        // Common abbreviations
        let aliases: [String: Int] = [
            "gen": 1, "ex": 2, "exod": 2, "lev": 3, "num": 4, "deut": 5, "dt": 5,
            "josh": 6, "judg": 7, "jdg": 7, "1 sam": 9, "1sam": 9, "2 sam": 10, "2sam": 10,
            "1 kgs": 11, "1kgs": 11, "1 ki": 11, "2 kgs": 12, "2kgs": 12, "2 ki": 12,
            "1 chr": 13, "1chr": 13, "2 chr": 14, "2chr": 14, "neh": 16, "est": 17,
            "ps": 19, "psa": 19, "psalm": 19, "prov": 20, "pr": 20, "eccl": 21, "ecc": 21,
            "song": 22, "sos": 22, "isa": 23, "jer": 24, "lam": 25, "ezek": 26, "dan": 27,
            "hos": 28, "obad": 31, "mic": 33, "nah": 34, "hab": 35, "zeph": 36, "hag": 37,
            "zech": 38, "mal": 39, "matt": 40, "mt": 40, "mk": 41, "lk": 42, "jn": 43,
            "rom": 45, "1 cor": 46, "1cor": 46, "2 cor": 47, "2cor": 47, "gal": 48,
            "eph": 49, "phil": 50, "php": 50, "col": 51, "1 thess": 52, "1thess": 52, "1 th": 52,
            "2 thess": 53, "2thess": 53, "2 th": 53, "1 tim": 54, "1tim": 54, "2 tim": 55, "2tim": 55,
            "tit": 56, "phlm": 57, "phm": 57, "heb": 58, "jas": 59, "jam": 59,
            "1 pet": 60, "1pet": 60, "2 pet": 61, "2pet": 61, "1 jn": 62, "1jn": 62,
            "2 jn": 63, "2jn": 63, "3 jn": 64, "3jn": 64, "rev": 66
        ]

        let matchedBook: BibleBookInfo?
        if let aliasNum = aliases[bookQuery] {
            matchedBook = book(number: aliasNum)
        } else {
            let compactQuery = bookQuery.replacingOccurrences(of: " ", with: "")
            matchedBook = books.first { b in
                let name = b.name.lowercased()
                let compactName = name.replacingOccurrences(of: " ", with: "")
                return name == bookQuery || name.hasPrefix(bookQuery) || compactName.hasPrefix(compactQuery)
            }
        }

        guard let target = matchedBook else { return nil }
        let clampedChapter = min(max(chNum, 1), target.chapters)
        return (target.number, clampedChapter, verseNum)
    }
}

// MARK: - Bible Store (Cached On-Demand Fetch + Highlights + Ribbons + Search + KJV References)

@Observable
final class BibleStore {
    private enum PrefKey {
        static let primaryTranslation = "seeker.bible.primaryTranslation"
        static let secondaryTranslation = "seeker.bible.secondaryTranslation"
        static let bookNumber = "seeker.bible.bookNumber"
        static let chapter = "seeker.bible.chapter"
        static let isVirtualBible = "seeker.bible.isVirtualBible"
        static let binding = "seeker.bible.binding"
        static let columnLayout = "seeker.bible.columnLayout"
        static let textFormat = "seeker.bible.textFormat"
    }

    var primaryTranslation: BibleTranslation {
        didSet { UserDefaults.standard.set(primaryTranslation.rawValue, forKey: PrefKey.primaryTranslation) }
    }
    var secondaryTranslation: BibleTranslation {
        didSet { UserDefaults.standard.set(secondaryTranslation.rawValue, forKey: PrefKey.secondaryTranslation) }
    }
    var selectedBookNumber: Int {
        didSet { UserDefaults.standard.set(selectedBookNumber, forKey: PrefKey.bookNumber) }
    }
    var selectedChapter: Int {
        didSet { UserDefaults.standard.set(selectedChapter, forKey: PrefKey.chapter) }
    }

    // Display Controls
    var isVirtualBible: Bool {
        didSet { UserDefaults.standard.set(isVirtualBible, forKey: PrefKey.isVirtualBible) }
    }
    var binding: HeirloomBinding {
        didSet { UserDefaults.standard.set(binding.rawValue, forKey: PrefKey.binding) }
    }
    var columnLayout: BibleColumnLayout {
        didSet { UserDefaults.standard.set(columnLayout.rawValue, forKey: PrefKey.columnLayout) }
    }
    var textFormat: BibleTextFormat {
        didSet { UserDefaults.standard.set(textFormat.rawValue, forKey: PrefKey.textFormat) }
    }
    var isSplitView: Bool = false
    var showReferencesSidebar: Bool = false
    var sidebarTab: BibleSidebarTab = .notes

    // Spread page navigation in Virtual Bible mode
    var spreadPageIndex: Int = 0
    var pendingJumpToLastSpread: Bool = false
    var focusedVerseNumber: Int? = nil

    // Loaded Verses
    var primaryVerses: [BibleVerse] = []
    var secondaryVerses: [BibleVerse] = []
    var isLoading: Bool = false
    var loadNotice: String? = nil
    var secondaryLoadNotice: String? = nil

    // Highlights, Margin Notes & Ribbons
    var highlights: [String: BibleVerseHighlight] = [:]
    var verseNotes: [String: BibleVerseNote] = [:]
    var ribbons: [BibleRibbonBookmark] = BibleRibbonBookmark.defaults

    // Offline Whole-Translation Download State
    var cachedChapterCounts: [BibleTranslation: Int] = [:]
    var downloadingTranslation: BibleTranslation? = nil
    var downloadCompletedCount: Int = 0
    var downloadTotalCount: Int = BibleCanon.totalChapters
    var downloadFailedCount: Int = 0
    var downloadStatusMessage: String? = nil

    // Fast Async Local Search State
    var searchResults: [BibleSearchResult] = []
    var isSearching: Bool = false

    private var memoryCache: [String: [BibleVerse]] = [:]
    private var primaryTask: URLSessionDataTask?
    private var secondaryTask: URLSessionDataTask?
    private var primaryRequestID: Int = 0
    private var secondaryRequestID: Int = 0
    private var downloadTask: Task<Void, Never>? = nil
    private var searchTask: Task<Void, Never>? = nil
    private let searchCorpusCache = BibleSearchCorpusCache()

    var currentBook: BibleBookInfo {
        BibleCanon.book(number: selectedBookNumber)
    }

    private var seekerDataDirectory: URL {
        let dir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Documents/Seeker", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private var cacheDirectory: URL {
        let dir = seekerDataDirectory.appendingPathComponent("BibleCache", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private var highlightsFileURL: URL {
        seekerDataDirectory.appendingPathComponent("bible-highlights.json")
    }

    private var verseNotesFileURL: URL {
        seekerDataDirectory.appendingPathComponent("bible-notes.json")
    }

    private var ribbonsFileURL: URL {
        seekerDataDirectory.appendingPathComponent("bible-ribbons.json")
    }

    init() {
        let defaults = UserDefaults.standard
        let savedPrimary = BibleTranslation.fromSavedRawValue(defaults.string(forKey: PrefKey.primaryTranslation)) ?? .kjv
        let savedSecondary = BibleTranslation.fromSavedRawValue(defaults.string(forKey: PrefKey.secondaryTranslation)) ?? .bsb
        let savedBook = defaults.object(forKey: PrefKey.bookNumber) as? Int ?? 43
        let bookInfo = BibleCanon.book(number: savedBook)
        let savedCh = defaults.object(forKey: PrefKey.chapter) as? Int ?? 1

        self.primaryTranslation = savedPrimary
        self.secondaryTranslation = savedSecondary
        self.selectedBookNumber = bookInfo.number
        self.selectedChapter = min(max(savedCh, 1), bookInfo.chapters)
        self.isVirtualBible = defaults.object(forKey: PrefKey.isVirtualBible) as? Bool ?? true
        self.binding = defaults.string(forKey: PrefKey.binding).flatMap(HeirloomBinding.init(rawValue:)) ?? .imperialBlue
        self.columnLayout = defaults.string(forKey: PrefKey.columnLayout).flatMap(BibleColumnLayout.init(rawValue:)) ?? .double
        self.textFormat = defaults.string(forKey: PrefKey.textFormat).flatMap(BibleTextFormat.init(rawValue:)) ?? .verseByVerse

        loadHighlightsFromDisk()
        loadVerseNotesFromDisk()
        loadRibbonsFromDisk()
        refreshCachedCounts()
        loadCurrentChapter()
    }

    // MARK: - Navigation

    func navigate(book: Int, chapter: Int, verse: Int? = nil, openAtLastSpread: Bool = false) {
        let info = BibleCanon.book(number: book)
        selectedBookNumber = info.number
        selectedChapter = min(max(chapter, 1), info.chapters)
        spreadPageIndex = 0
        pendingJumpToLastSpread = openAtLastSpread
        focusedVerseNumber = verse
        loadCurrentChapter()
    }

    func nextChapter() {
        let info = currentBook
        if selectedChapter < info.chapters {
            navigate(book: selectedBookNumber, chapter: selectedChapter + 1)
        } else if selectedBookNumber < 66 {
            navigate(book: selectedBookNumber + 1, chapter: 1)
        }
    }

    func previousChapter(openAtLastSpread: Bool = false) {
        if selectedChapter > 1 {
            navigate(book: selectedBookNumber, chapter: selectedChapter - 1, openAtLastSpread: openAtLastSpread)
        } else if selectedBookNumber > 1 {
            let prev = BibleCanon.book(number: selectedBookNumber - 1)
            navigate(book: prev.number, chapter: prev.chapters, openAtLastSpread: openAtLastSpread)
        }
    }

    var canGoPreviousChapter: Bool {
        selectedBookNumber > 1 || selectedChapter > 1
    }

    var canGoNextChapter: Bool {
        selectedBookNumber < 66 || selectedChapter < currentBook.chapters
    }

    // MARK: - Highlights API & Persistence

    func highlight(book: Int, chapter: Int, verse: Int) -> BibleVerseHighlight? {
        highlights[BibleVerseHighlight.key(book: book, chapter: chapter, verse: verse)]
    }

    func highlightForCurrentChapter(verse: Int) -> BibleVerseHighlight? {
        highlight(book: selectedBookNumber, chapter: selectedChapter, verse: verse)
    }

    func setHighlight(book: Int, chapter: Int, verse: Int, text: String, color: BibleHighlightColor) {
        let id = BibleVerseHighlight.key(book: book, chapter: chapter, verse: verse)
        let preview = text.count > 160 ? String(text.prefix(157)) + "…" : text
        highlights[id] = BibleVerseHighlight(
            id: id,
            bookNumber: book,
            chapter: chapter,
            verse: verse,
            color: color,
            versePreview: preview,
            translation: primaryTranslation.displayName,
            createdAt: Date()
        )
        saveHighlightsToDisk()
    }

    func removeHighlight(book: Int, chapter: Int, verse: Int) {
        let id = BibleVerseHighlight.key(book: book, chapter: chapter, verse: verse)
        highlights.removeValue(forKey: id)
        saveHighlightsToDisk()
    }

    func removeHighlight(id: String) {
        highlights.removeValue(forKey: id)
        saveHighlightsToDisk()
    }

    var sortedHighlights: [BibleVerseHighlight] {
        highlights.values.sorted { lhs, rhs in
            if lhs.bookNumber != rhs.bookNumber { return lhs.bookNumber < rhs.bookNumber }
            if lhs.chapter != rhs.chapter { return lhs.chapter < rhs.chapter }
            return lhs.verse < rhs.verse
        }
    }

    private func loadHighlightsFromDisk() {
        guard let data = try? Data(contentsOf: highlightsFileURL),
              let decoded = try? JSONDecoder().decode([BibleVerseHighlight].self, from: data) else {
            return
        }
        highlights = Dictionary(uniqueKeysWithValues: decoded.map { ($0.id, $0) })
    }

    private func saveHighlightsToDisk() {
        let items = sortedHighlights
        if let data = try? JSONEncoder().encode(items) {
            try? data.write(to: highlightsFileURL, options: .atomic)
        }
    }

    var highlightsForCurrentChapter: [BibleVerseHighlight] {
        sortedHighlights.filter { $0.bookNumber == selectedBookNumber && $0.chapter == selectedChapter }
    }

    // MARK: - Personal Verse Margin Notes API & Persistence

    func verseNote(book: Int, chapter: Int, verse: Int) -> BibleVerseNote? {
        verseNotes[BibleVerseNote.key(book: book, chapter: chapter, verse: verse)]
    }

    func verseNoteForCurrentChapter(verse: Int) -> BibleVerseNote? {
        verseNote(book: selectedBookNumber, chapter: selectedChapter, verse: verse)
    }

    func setVerseNote(book: Int, chapter: Int, verse: Int, verseText: String, noteText: String) {
        let cleaned = noteText.trimmingCharacters(in: .whitespacesAndNewlines)
        let id = BibleVerseNote.key(book: book, chapter: chapter, verse: verse)
        if cleaned.isEmpty {
            verseNotes.removeValue(forKey: id)
        } else {
            let preview = verseText.count > 160 ? String(verseText.prefix(157)) + "…" : verseText
            verseNotes[id] = BibleVerseNote(
                id: id,
                bookNumber: book,
                chapter: chapter,
                verse: verse,
                noteText: cleaned,
                versePreview: preview,
                translation: primaryTranslation.displayName,
                updatedAt: Date()
            )
        }
        saveVerseNotesToDisk()
    }

    func removeVerseNote(book: Int, chapter: Int, verse: Int) {
        let id = BibleVerseNote.key(book: book, chapter: chapter, verse: verse)
        verseNotes.removeValue(forKey: id)
        saveVerseNotesToDisk()
    }

    func removeVerseNote(id: String) {
        verseNotes.removeValue(forKey: id)
        saveVerseNotesToDisk()
    }

    var sortedVerseNotes: [BibleVerseNote] {
        verseNotes.values.sorted { lhs, rhs in
            if lhs.bookNumber != rhs.bookNumber { return lhs.bookNumber < rhs.bookNumber }
            if lhs.chapter != rhs.chapter { return lhs.chapter < rhs.chapter }
            return lhs.verse < rhs.verse
        }
    }

    var verseNotesForCurrentChapter: [BibleVerseNote] {
        sortedVerseNotes.filter { $0.bookNumber == selectedBookNumber && $0.chapter == selectedChapter }
    }

    private func loadVerseNotesFromDisk() {
        guard let data = try? Data(contentsOf: verseNotesFileURL),
              let decoded = try? JSONDecoder().decode([BibleVerseNote].self, from: data) else {
            return
        }
        verseNotes = Dictionary(uniqueKeysWithValues: decoded.map { ($0.id, $0) })
    }

    private func saveVerseNotesToDisk() {
        let items = sortedVerseNotes
        if let data = try? JSONEncoder().encode(items) {
            try? data.write(to: verseNotesFileURL, options: .atomic)
        }
    }

    /// Formats current chapter's or all Bible study notes & highlights into clean Markdown for Seeker Editor.
    func buildStudyMarkdown(currentChapterOnly: Bool) -> (suggestedTitle: String, markdown: String) {
        let notesList = currentChapterOnly ? verseNotesForCurrentChapter : sortedVerseNotes
        let highlightsList = currentChapterOnly ? highlightsForCurrentChapter : sortedHighlights
        let exportedDate = DateFormatter.localizedString(from: Date(), dateStyle: .medium, timeStyle: .short)

        let title: String
        var md: [String] = []

        if currentChapterOnly {
            title = "\(currentBook.name) \(selectedChapter) — Bible Study Notes"
            md.append("# \(title)")
            md.append("")
            md.append("- **Passage:** \(currentBook.name) \(selectedChapter) (\(primaryTranslation.fullName))")
            md.append("- **Exported:** \(exportedDate)")
            md.append("")
        } else {
            title = "Bible Study Notes"
            md.append("# Bible Study Notes")
            md.append("")
            md.append("- **Translation:** \(primaryTranslation.fullName)")
            md.append("- **Summary:** \(notesList.count) margin \(notesList.count == 1 ? "note" : "notes"), \(highlightsList.count) \(highlightsList.count == 1 ? "highlight" : "highlights")")
            md.append("- **Exported:** \(exportedDate)")
            md.append("")
        }

        if !notesList.isEmpty {
            md.append("## Margin Notes")
            md.append("")
            for item in notesList {
                md.append("### \(item.referenceTitle) (\(item.translation))")
                if !item.versePreview.isEmpty {
                    md.append("> \(item.versePreview)")
                    md.append("")
                }
                md.append(item.noteText)
                md.append("")
            }
        }

        if !highlightsList.isEmpty {
            md.append("## Highlighted Verses")
            md.append("")
            for hl in highlightsList {
                md.append("### \(hl.referenceTitle) — \(hl.color.displayName) (\(hl.translation))")
                md.append("> \(hl.versePreview)")
                md.append("")
            }
        }

        if notesList.isEmpty && highlightsList.isEmpty {
            md.append("_No margin notes or highlights recorded yet._")
            md.append("")
        }

        return (title, md.joined(separator: "\n"))
    }

    // MARK: - Offline Whole-Translation Downloader

    func cachedChapterCount(for translation: BibleTranslation) -> Int {
        cachedChapterCounts[translation] ?? 0
    }

    func isTranslationOfflineReady(_ translation: BibleTranslation) -> Bool {
        cachedChapterCount(for: translation) >= BibleCanon.totalChapters
    }

    func refreshCachedCounts() {
        let dir = cacheDirectory
        Task.detached(priority: .utility) { [weak self] in
            var counts: [BibleTranslation: Int] = [:]
            for t in BibleTranslation.allCases { counts[t] = 0 }

            if let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.fileSizeKey]) {
                for file in files where file.pathExtension == "json" {
                    let size = (try? file.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
                    guard size > 2 else { continue }
                    let stem = file.deletingPathExtension().lastPathComponent
                    for t in BibleTranslation.allCases {
                        if stem.hasPrefix("\(t.rawValue)-") {
                            counts[t, default: 0] += 1
                            break
                        }
                    }
                }
            }

            let finalCounts = counts
            await MainActor.run { [weak self] in
                self?.cachedChapterCounts = finalCounts
            }
        }
    }

    func startOfflineDownload(for translation: BibleTranslation) {
        if downloadingTranslation == translation { return }
        downloadTask?.cancel()
        downloadTask = nil

        let cacheDir = cacheDirectory
        let total = BibleCanon.totalChapters

        // Build complete ordered list of all 1,189 chapters
        var allTargets: [(book: Int, chapter: Int)] = []
        allTargets.reserveCapacity(total)
        for book in BibleCanon.books {
            for ch in 1...book.chapters {
                allTargets.append((book.number, ch))
            }
        }

        downloadingTranslation = translation
        downloadTotalCount = total
        downloadFailedCount = 0
        downloadStatusMessage = "Checking cached chapters…"

        downloadTask = Task.detached(priority: .utility) { [weak self] in
            var missing: [(book: Int, chapter: Int)] = []
            var alreadyCached = 0

            for target in allTargets {
                if Task.isCancelled { return }
                let key = "\(translation.rawValue)-\(target.book)-\(target.chapter)"
                let diskURL = cacheDir.appendingPathComponent("\(key).json")
                if let attrs = try? FileManager.default.attributesOfItem(atPath: diskURL.path),
                   let size = attrs[.size] as? Int, size > 2 {
                    alreadyCached += 1
                } else {
                    missing.append(target)
                }
            }

            let initialCached = alreadyCached
            let isAllCached = missing.isEmpty
            await MainActor.run { [weak self] in
                guard let self else { return }
                self.downloadCompletedCount = initialCached
                self.cachedChapterCounts[translation] = initialCached
                if isAllCached {
                    self.downloadingTranslation = nil
                    self.downloadStatusMessage = "\(translation.displayName) is Offline Ready"
                } else {
                    self.downloadStatusMessage = nil
                }
            }

            if missing.isEmpty { return }

            let queue = ChapterDownloadQueue(items: missing)
            let workerCount = 3
            let sessionConfig = URLSessionConfiguration.default
            sessionConfig.timeoutIntervalForRequest = 20
            sessionConfig.timeoutIntervalForResource = 40
            let session = URLSession(configuration: sessionConfig)

            await withTaskGroup(of: Void.self) { group in
                for _ in 0..<workerCount {
                    group.addTask { [weak self] in
                        while !Task.isCancelled {
                            guard let next = await queue.next() else { break }
                            let success = await Self.downloadAndCacheChapter(
                                session: session,
                                cacheDir: cacheDir,
                                translation: translation,
                                book: next.book,
                                chapter: next.chapter
                            )

                            if Task.isCancelled { break }

                            await MainActor.run { [weak self] in
                                guard let self, self.downloadingTranslation == translation else { return }
                                if success {
                                    self.downloadCompletedCount += 1
                                    self.cachedChapterCounts[translation] = self.downloadCompletedCount
                                } else {
                                    self.downloadFailedCount += 1
                                }
                            }

                            // Polite pacing (~60ms per worker) for the Free Use Bible API
                            try? await Task.sleep(for: .milliseconds(60))
                        }
                    }
                }
            }

            await self?.searchCorpusCache.invalidate(translation: translation)

            let wasCancelled = Task.isCancelled
            await MainActor.run { [weak self] in
                guard let self else { return }
                if self.downloadingTranslation == translation {
                    self.downloadingTranslation = nil
                }
                if wasCancelled {
                    self.downloadStatusMessage = "Paused (\(self.cachedChapterCount(for: translation)) / \(total) cached)"
                } else if self.downloadFailedCount > 0 {
                    self.downloadStatusMessage = "Cached \(self.downloadCompletedCount) / \(total) (\(self.downloadFailedCount) failed — click Resume to retry)"
                } else {
                    self.downloadStatusMessage = "\(translation.displayName) is Offline Ready"
                }
                self.refreshCachedCounts()
            }
        }
    }

    func cancelOfflineDownload() {
        guard let active = downloadingTranslation else { return }
        downloadTask?.cancel()
        downloadTask = nil
        downloadingTranslation = nil
        let cached = cachedChapterCount(for: active)
        downloadStatusMessage = "Paused (\(cached) / \(BibleCanon.totalChapters) cached)"
        refreshCachedCounts()
    }

    private static func downloadAndCacheChapter(
        session: URLSession,
        cacheDir: URL,
        translation: BibleTranslation,
        book: Int,
        chapter: Int
    ) async -> Bool {
        guard let url = HelloAOBibleAPI.chapterURL(
            translationID: translation.helloAOID,
            bookNumber: book,
            chapter: chapter
        ) else { return false }

        let key = "\(translation.rawValue)-\(book)-\(chapter)"
        let diskURL = cacheDir.appendingPathComponent("\(key).json")

        for attempt in 0..<2 {
            if Task.isCancelled { return false }
            do {
                let (data, response) = try await session.data(from: url)
                let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0
                if statusCode == 429 || (500...599).contains(statusCode) {
                    // Polite backoff before single retry
                    try? await Task.sleep(for: .milliseconds(attempt == 0 ? 900 : 1800))
                    continue
                }
                guard (200...299).contains(statusCode),
                      let decoded = HelloAOBibleAPI.decodeChapterVerses(from: data),
                      !decoded.isEmpty else {
                    return false
                }
                let cleaned = decoded.map { BibleVerse(number: $0.number, text: $0.text) }
                if let encoded = try? JSONEncoder().encode(cleaned) {
                    try encoded.write(to: diskURL, options: .atomic)
                    return true
                }
                return false
            } catch {
                if Task.isCancelled { return false }
                if attempt == 0 {
                    try? await Task.sleep(for: .milliseconds(600))
                }
            }
        }
        return false
    }

    // MARK: - Interactive Ribbon Bookmarks

    func setRibbon(_ index: Int, book: Int, chapter: Int) {
        guard ribbons.indices.contains(index) else { return }
        ribbons[index] = BibleRibbonBookmark(id: index, bookNumber: book, chapter: chapter)
        saveRibbonsToDisk()
    }

    func jumpToRibbon(_ index: Int) {
        guard ribbons.indices.contains(index) else { return }
        let r = ribbons[index]
        navigate(book: r.bookNumber, chapter: r.chapter)
    }

    private func loadRibbonsFromDisk() {
        guard let data = try? Data(contentsOf: ribbonsFileURL),
              let decoded = try? JSONDecoder().decode([BibleRibbonBookmark].self, from: data),
              decoded.count == 3 else {
            return
        }
        ribbons = decoded
    }

    private func saveRibbonsToDisk() {
        if let data = try? JSONEncoder().encode(ribbons) {
            try? data.write(to: ribbonsFileURL, options: .atomic)
        }
    }

    // MARK: - Fast Local Search (Current Chapter + Cached Chapters)

    /// Debounced, off-main-thread search across the current chapter and all cached offline chapters.
    func performSearch(query: String, limit: Int = 60) {
        searchTask?.cancel()
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else {
            searchResults = []
            isSearching = false
            return
        }

        let needle = trimmed.lowercased()
        let translation = primaryTranslation
        let curBook = selectedBookNumber
        let curChapter = selectedChapter
        let curVerses = primaryVerses
        let cacheDir = cacheDirectory
        let corpusCache = searchCorpusCache

        isSearching = true
        searchTask = Task.detached(priority: .userInitiated) { [weak self] in
            // Tiny debounce so rapid typing never queues redundant scans
            try? await Task.sleep(for: .milliseconds(100))
            if Task.isCancelled { return }

            var results: [BibleSearchResult] = []
            let curKey = "\(translation.rawValue)-\(curBook)-\(curChapter)"

            // 1. Always search currently displayed chapter first
            for v in curVerses where v.text.localizedCaseInsensitiveContains(needle) {
                results.append(BibleSearchResult(
                    id: "\(curKey)-\(v.number)",
                    bookNumber: curBook,
                    chapter: curChapter,
                    verse: v.number,
                    text: v.text,
                    translation: translation.displayName
                ))
                if results.count >= limit { break }
            }

            // 2. Search cached chapters in canonical order using the lazy in-memory corpus cache
            if results.count < limit {
                let entries = await corpusCache.chapters(for: translation, cacheDirectory: cacheDir)
                for entry in entries {
                    if Task.isCancelled { return }
                    if entry.book == curBook && entry.chapter == curChapter { continue }
                    for v in entry.verses where v.text.localizedCaseInsensitiveContains(needle) {
                        results.append(BibleSearchResult(
                            id: "\(translation.rawValue)-\(entry.book)-\(entry.chapter)-\(v.number)",
                            bookNumber: entry.book,
                            chapter: entry.chapter,
                            verse: v.number,
                            text: v.text,
                            translation: translation.displayName
                        ))
                        if results.count >= limit { break }
                    }
                    if results.count >= limit { break }
                }
            }

            if Task.isCancelled { return }
            let finalResults = results
            await MainActor.run { [weak self] in
                guard let self else { return }
                self.searchResults = finalResults
                self.isSearching = false
            }
        }
    }

    func searchCachedVerses(query: String, limit: Int = 45) -> [BibleSearchResult] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return [] }
        let needle = trimmed.lowercased()

        var results: [BibleSearchResult] = []
        var visitedKeys = Set<String>()

        // 1. Always search the currently displayed chapter first
        let curKey = cacheKey(primaryTranslation, selectedBookNumber, selectedChapter)
        visitedKeys.insert(curKey)
        for v in primaryVerses where v.text.lowercased().contains(needle) {
            results.append(BibleSearchResult(
                id: "\(curKey)-\(v.number)",
                bookNumber: selectedBookNumber,
                chapter: selectedChapter,
                verse: v.number,
                text: v.text,
                translation: primaryTranslation.displayName
            ))
            if results.count >= limit { return results }
        }

        // 2. Search in-memory cache & disk cache for the active primary translation
        let prefix = "\(primaryTranslation.rawValue)-"
        if let files = try? FileManager.default.contentsOfDirectory(at: cacheDirectory, includingPropertiesForKeys: nil) {
            let matchingFiles = files
                .filter { $0.pathExtension == "json" && $0.deletingPathExtension().lastPathComponent.hasPrefix(prefix) }
                .sorted { $0.lastPathComponent < $1.lastPathComponent }

            for file in matchingFiles {
                let stem = file.deletingPathExtension().lastPathComponent
                if visitedKeys.contains(stem) { continue }
                visitedKeys.insert(stem)

                let parts = stem.split(separator: "-")
                guard parts.count == 3,
                      let bNum = Int(parts[1]),
                      let cNum = Int(parts[2]) else { continue }

                let verses: [BibleVerse]
                if let mem = memoryCache[stem] {
                    verses = mem
                } else if let data = try? Data(contentsOf: file),
                          let decoded = try? JSONDecoder().decode([BibleVerse].self, from: data) {
                    verses = decoded
                } else {
                    continue
                }

                for v in verses where v.text.lowercased().contains(needle) {
                    results.append(BibleSearchResult(
                        id: "\(stem)-\(v.number)",
                        bookNumber: bNum,
                        chapter: cNum,
                        verse: v.number,
                        text: v.text,
                        translation: primaryTranslation.displayName
                    ))
                    if results.count >= limit { return results }
                }
            }
        }

        return results
    }

    // MARK: - Chapter Loading & Offline Cache

    func loadCurrentChapter() {
        loadNotice = nil
        secondaryLoadNotice = nil
        let b = selectedBookNumber
        let c = selectedChapter
        let t1 = primaryTranslation
        let t2 = secondaryTranslation
        let needSplit = isSplitView

        // Cancel any superseded network fetches
        primaryTask?.cancel()
        primaryTask = nil
        primaryRequestID += 1
        let reqID1 = primaryRequestID

        if let cachedPrimary = cachedVersesSynchronously(translation: t1, book: b, chapter: c) {
            primaryVerses = cachedPrimary
            isLoading = false
        } else {
            // Clear stale text from previous chapter immediately so headers and text never mismatch
            primaryVerses = []
            isLoading = true
            primaryTask = fetchRemoteChapter(translation: t1, book: b, chapter: c) { [weak self] verses, notice in
                guard let self, self.primaryRequestID == reqID1,
                      self.selectedBookNumber == b, self.selectedChapter == c, self.primaryTranslation == t1 else { return }
                self.primaryVerses = verses
                self.loadNotice = notice
                self.isLoading = (self.secondaryTask != nil)
            }
        }

        secondaryTask?.cancel()
        secondaryTask = nil
        secondaryRequestID += 1
        let reqID2 = secondaryRequestID

        if needSplit {
            if let cachedSecondary = cachedVersesSynchronously(translation: t2, book: b, chapter: c) {
                secondaryVerses = cachedSecondary
            } else {
                secondaryVerses = []
                isLoading = true
                secondaryTask = fetchRemoteChapter(translation: t2, book: b, chapter: c) { [weak self] verses, notice in
                    guard let self, self.secondaryRequestID == reqID2,
                          self.selectedBookNumber == b, self.selectedChapter == c, self.secondaryTranslation == t2 else { return }
                    self.secondaryVerses = verses
                    self.secondaryLoadNotice = notice
                    self.isLoading = (self.primaryTask != nil)
                }
            }
        } else {
            secondaryVerses = []
        }
    }

    private func cacheKey(_ t: BibleTranslation, _ b: Int, _ c: Int) -> String {
        "\(t.rawValue)-\(b)-\(c)"
    }

    private func cachedVersesSynchronously(translation: BibleTranslation, book: Int, chapter: Int) -> [BibleVerse]? {
        let key = cacheKey(translation, book, chapter)
        if let mem = memoryCache[key], !mem.isEmpty {
            return mem
        }
        let diskURL = cacheDirectory.appendingPathComponent("\(key).json")
        if let data = try? Data(contentsOf: diskURL),
           let decoded = try? JSONDecoder().decode([BibleVerse].self, from: data),
           !decoded.isEmpty {
            memoryCache[key] = decoded
            return decoded
        }
        return nil
    }

    private func fetchRemoteChapter(
        translation: BibleTranslation,
        book: Int,
        chapter: Int,
        completion: @escaping ([BibleVerse], String?) -> Void
    ) -> URLSessionDataTask? {
        let key = cacheKey(translation, book, chapter)
        let diskURL = cacheDirectory.appendingPathComponent("\(key).json")
        guard let url = HelloAOBibleAPI.chapterURL(
            translationID: translation.helloAOID,
            bookNumber: book,
            chapter: chapter
        ) else {
            if let builtIn = Self.builtInChapter(translation: translation, book: book, chapter: chapter) {
                completion(builtIn, "Showing offline sample (connect to load full chapter)")
            } else {
                completion([], "Invalid Bible URL")
            }
            return nil
        }

        let task = URLSession.shared.dataTask(with: url) { [weak self] data, response, error in
            if let urlErr = error as? URLError, urlErr.code == .cancelled {
                return
            }
            DispatchQueue.main.async {
                guard let self else { return }
                if self.primaryTask?.originalRequest?.url == url { self.primaryTask = nil }
                if self.secondaryTask?.originalRequest?.url == url { self.secondaryTask = nil }

                let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0
                if (200...299).contains(statusCode),
                   let data,
                   let decoded = HelloAOBibleAPI.decodeChapterVerses(from: data),
                   !decoded.isEmpty {
                    let cleaned = decoded.map { BibleVerse(number: $0.number, text: $0.text) }
                    let existedOnDisk = FileManager.default.fileExists(atPath: diskURL.path)
                    self.memoryCache[key] = cleaned
                    if let encoded = try? JSONEncoder().encode(cleaned) {
                        try? encoded.write(to: diskURL, options: .atomic)
                        if !existedOnDisk {
                            self.cachedChapterCounts[translation, default: 0] += 1
                            Task.detached(priority: .utility) { [corpus = self.searchCorpusCache] in
                                await corpus.invalidate(translation: translation)
                            }
                        }
                    }
                    completion(cleaned, nil)
                } else if let builtIn = Self.builtInChapter(translation: translation, book: book, chapter: chapter) {
                    // Built-in offline fallback only when network/HTTP fails; never write partial sample to disk cache
                    completion(builtIn, "Showing offline sample (connect to load full chapter)")
                } else {
                    let msg = error?.localizedDescription ?? "Connect to the internet once to cache \(translation.displayName) \(BibleCanon.book(number: book).name) \(chapter)."
                    completion([], msg)
                }
            }
        }
        task.resume()
        return task
    }

    // MARK: - KJV Cross-References & Study Notes

    var kjvReferencesForCurrentChapter: [BibleReferenceNote] {
        let key = "\(selectedBookNumber)-\(selectedChapter)"
        return Self.curatedKJVReferences[key] ?? []
    }

    private static let curatedKJVReferences: [String: [BibleReferenceNote]] = [
        "1-1": [
            .init(verse: 1, kind: "Cross-Ref", label: "John 1:1–3", detail: "In the beginning was the Word, and the Word was with God, and the Word was God.", targetBookNumber: 43, targetChapter: 1),
            .init(verse: 1, kind: "Cross-Ref", label: "Hebrews 11:3", detail: "Through faith we understand that the worlds were framed by the word of God.", targetBookNumber: 58, targetChapter: 11),
            .init(verse: 2, kind: "KJV Note", label: "“without form”", detail: "Heb. tohu wa-bohu — wasteland, empty, and unformed before God's creative word.", targetBookNumber: nil, targetChapter: nil),
            .init(verse: 3, kind: "Cross-Ref", label: "2 Corinthians 4:6", detail: "For God, who commanded the light to shine out of darkness, hath shined in our hearts.", targetBookNumber: 47, targetChapter: 4),
            .init(verse: 26, kind: "KJV Note", label: "“Let us make man”", detail: "Plural deliberation of the Godhead; compare Genesis 3:22, 11:7, and Isaiah 6:8.", targetBookNumber: 23, targetChapter: 6),
            .init(verse: 27, kind: "Cross-Ref", label: "Matthew 19:4", detail: "He which made them at the beginning made them male and female.", targetBookNumber: 40, targetChapter: 19)
        ],
        "19-23": [
            .init(verse: 1, kind: "Cross-Ref", label: "John 10:11", detail: "I am the good shepherd: the good shepherd giveth his life for the sheep.", targetBookNumber: 43, targetChapter: 10),
            .init(verse: 1, kind: "Cross-Ref", label: "Isaiah 40:11", detail: "He shall feed his flock like a shepherd: he shall gather the lambs with his arm.", targetBookNumber: 23, targetChapter: 40),
            .init(verse: 2, kind: "KJV Note", label: "“green pastures”", detail: "Heb. pastures of tender grass; “still waters” — Heb. waters of quietness / rest.", targetBookNumber: nil, targetChapter: nil),
            .init(verse: 4, kind: "KJV Note", label: "“shadow of death”", detail: "Heb. tsalmaveth — deepest gloom or mortal peril.", targetBookNumber: nil, targetChapter: nil),
            .init(verse: 6, kind: "Cross-Ref", label: "Psalm 27:4", detail: "That I may dwell in the house of the LORD all the days of my life.", targetBookNumber: 19, targetChapter: 27)
        ],
        "20-3": [
            .init(verse: 5, kind: "Cross-Ref", label: "Psalm 37:5", detail: "Commit thy way unto the LORD; trust also in him; and he shall bring it to pass.", targetBookNumber: 19, targetChapter: 37),
            .init(verse: 6, kind: "KJV Note", label: "“direct thy paths”", detail: "Heb. make smooth or straight thy ways.", targetBookNumber: nil, targetChapter: nil),
            .init(verse: 11, kind: "Cross-Ref", label: "Hebrews 12:5–6", detail: "My son, despise not thou the chastening of the Lord.", targetBookNumber: 58, targetChapter: 12)
        ],
        "40-5": [
            .init(verse: 3, kind: "Cross-Ref", label: "Isaiah 57:15", detail: "I dwell in the high and holy place, with him also that is of a contrite and humble spirit.", targetBookNumber: 23, targetChapter: 57),
            .init(verse: 5, kind: "Cross-Ref", label: "Psalm 37:11", detail: "But the meek shall inherit the earth; and shall delight themselves in the abundance of peace.", targetBookNumber: 19, targetChapter: 37),
            .init(verse: 8, kind: "Cross-Ref", label: "Psalm 24:3–4", detail: "He that hath clean hands, and a pure heart.", targetBookNumber: 19, targetChapter: 24),
            .init(verse: 14, kind: "Cross-Ref", label: "John 8:12", detail: "I am the light of the world: he that followeth me shall not walk in darkness.", targetBookNumber: 43, targetChapter: 8)
        ],
        "43-1": [
            .init(verse: 1, kind: "Cross-Ref", label: "Genesis 1:1", detail: "In the beginning God created the heaven and the earth.", targetBookNumber: 1, targetChapter: 1),
            .init(verse: 1, kind: "KJV Note", label: "“the Word”", detail: "Gk. Logos — the eternal self-expression and wisdom of God (cf. Rev. 19:13).", targetBookNumber: 66, targetChapter: 19),
            .init(verse: 3, kind: "Cross-Ref", label: "Colossians 1:16", detail: "For by him were all things created, that are in heaven, and that are in earth.", targetBookNumber: 51, targetChapter: 1),
            .init(verse: 5, kind: "KJV Note", label: "“comprehended”", detail: "Gk. katelaben — either “grasped/understood” or “overcame/extinguished.”", targetBookNumber: nil, targetChapter: nil),
            .init(verse: 14, kind: "KJV Note", label: "“dwelt among us”", detail: "Gk. eskenosen — literally “pitched His tabernacle / tented among us” (cf. Exodus 40:34).", targetBookNumber: 2, targetChapter: 40),
            .init(verse: 29, kind: "Cross-Ref", label: "Isaiah 53:7", detail: "He is brought as a lamb to the slaughter.", targetBookNumber: 23, targetChapter: 53)
        ],
        "43-3": [
            .init(verse: 3, kind: "KJV Note", label: "“born again”", detail: "1611 margin: “Or, from above” (Gk. anothen carries both senses).", targetBookNumber: nil, targetChapter: nil),
            .init(verse: 14, kind: "Cross-Ref", label: "Numbers 21:9", detail: "Moses made a serpent of brass, and put it upon a pole.", targetBookNumber: 4, targetChapter: 21),
            .init(verse: 16, kind: "Cross-Ref", label: "Romans 5:8", detail: "God commendeth his love toward us, in that, while we were yet sinners, Christ died for us.", targetBookNumber: 45, targetChapter: 5),
            .init(verse: 16, kind: "Cross-Ref", label: "1 John 4:9", detail: "In this was manifested the love of God toward us, because that God sent his only begotten Son.", targetBookNumber: 62, targetChapter: 4)
        ],
        "45-8": [
            .init(verse: 1, kind: "Cross-Ref", label: "John 5:24", detail: "He that heareth my word... shall not come into condemnation.", targetBookNumber: 43, targetChapter: 5),
            .init(verse: 15, kind: "KJV Note", label: "“Abba, Father”", detail: "Aramaic term of intimate filial trust used by Jesus in Mark 14:36.", targetBookNumber: 41, targetChapter: 14),
            .init(verse: 28, kind: "Cross-Ref", label: "Genesis 50:20", detail: "God meant it unto good, to bring to pass, as it is this day.", targetBookNumber: 1, targetChapter: 50),
            .init(verse: 38, kind: "Cross-Ref", label: "John 10:28–29", detail: "Neither shall any man pluck them out of my hand.", targetBookNumber: 43, targetChapter: 10)
        ],
        "46-13": [
            .init(verse: 1, kind: "KJV Note", label: "“charity”", detail: "Gk. agape — self-giving, covenantal love; rendered “charity” in the 1611 Authorized Version from Latin caritas.", targetBookNumber: nil, targetChapter: nil),
            .init(verse: 4, kind: "Cross-Ref", label: "Proverbs 10:12", detail: "Hatred stirreth up strifes: but love covereth all sins.", targetBookNumber: 20, targetChapter: 10),
            .init(verse: 12, kind: "KJV Note", label: "“through a glass, darkly”", detail: "1611 margin: “in a riddle” — referring to polished bronze mirrors of Corinth.", targetBookNumber: nil, targetChapter: nil)
        ],
        "49-2": [
            .init(verse: 8, kind: "Cross-Ref", label: "Romans 3:24", detail: "Being justified freely by his grace through the redemption that is in Christ Jesus.", targetBookNumber: 45, targetChapter: 3),
            .init(verse: 10, kind: "KJV Note", label: "“workmanship”", detail: "Gk. poiema — a crafted work or poem, created in Christ Jesus unto good works.", targetBookNumber: nil, targetChapter: nil),
            .init(verse: 14, kind: "Cross-Ref", label: "Isaiah 9:6", detail: "His name shall be called Wonderful, Counsellor, The mighty God, The everlasting Father, The Prince of Peace.", targetBookNumber: 23, targetChapter: 9)
        ],
        "66-21": [
            .init(verse: 1, kind: "Cross-Ref", label: "Isaiah 65:17", detail: "For, behold, I create new heavens and a new earth.", targetBookNumber: 23, targetChapter: 65),
            .init(verse: 4, kind: "Cross-Ref", label: "Isaiah 25:8", detail: "He will swallow up death in victory; and the Lord GOD will wipe away tears from off all faces.", targetBookNumber: 23, targetChapter: 25),
            .init(verse: 6, kind: "Cross-Ref", label: "Revelation 1:8", detail: "I am Alpha and Omega, the beginning and the ending, saith the Lord.", targetBookNumber: 66, targetChapter: 1)
        ]
    ]

    // MARK: - Built-In Offline Starter Passages (KJV & BSB Public Domain)

    private static func builtInChapter(translation: BibleTranslation, book: Int, chapter: Int) -> [BibleVerse]? {
        let key = "\(translation.rawValue)-\(book)-\(chapter)"
        return offlineChapters[key]
    }

    private static let offlineChapters: [String: [BibleVerse]] = [
        "KJV-1-1": [
            .init(number: 1, text: "In the beginning God created the heaven and the earth."),
            .init(number: 2, text: "And the earth was without form, and void; and darkness was upon the face of the deep. And the Spirit of God moved upon the face of the waters."),
            .init(number: 3, text: "And God said, Let there be light: and there was light."),
            .init(number: 4, text: "And God saw the light, that it was good: and God divided the light from the darkness."),
            .init(number: 5, text: "And God called the light Day, and the darkness he called Night. And the evening and the morning were the first day.")
        ],
        "KJV-19-23": [
            .init(number: 1, text: "The LORD is my shepherd; I shall not want."),
            .init(number: 2, text: "He maketh me to lie down in green pastures: he leadeth me beside the still waters."),
            .init(number: 3, text: "He restoreth my soul: he leadeth me in the paths of righteousness for his name's sake."),
            .init(number: 4, text: "Yea, though I walk through the valley of the shadow of death, I will fear no evil: for thou art with me; thy rod and thy staff they comfort me."),
            .init(number: 5, text: "Thou preparest a table before me in the presence of mine enemies: thou anointest my head with oil; my cup runneth over."),
            .init(number: 6, text: "Surely goodness and mercy shall follow me all the days of my life: and I will dwell in the house of the LORD for ever.")
        ],
        "BSB-19-23": [
            .init(number: 1, text: "The LORD is my shepherd; I shall not want."),
            .init(number: 2, text: "He makes me lie down in green pastures; He leads me beside quiet waters."),
            .init(number: 3, text: "He restores my soul; He guides me in the paths of righteousness for the sake of His name."),
            .init(number: 4, text: "Even though I walk through the valley of the shadow of death, I will fear no evil, for You are with me; Your rod and Your staff, they comfort me."),
            .init(number: 5, text: "You prepare a table before me in the presence of my enemies. You anoint my head with oil; my cup overflows."),
            .init(number: 6, text: "Surely goodness and mercy will follow me all the days of my life, and I will dwell in the house of the LORD forever.")
        ],
        "KJV-43-1": [
            .init(number: 1, text: "In the beginning was the Word, and the Word was with God, and the Word was God."),
            .init(number: 2, text: "The same was in the beginning with God."),
            .init(number: 3, text: "All things were made by him; and without him was not any thing made that was made."),
            .init(number: 4, text: "In him was life; and the life was the light of men."),
            .init(number: 5, text: "And the light shineth in darkness; and the darkness comprehended it not."),
            .init(number: 6, text: "There was a man sent from God, whose name was John."),
            .init(number: 7, text: "The same came for a witness, to bear witness of the Light, that all men through him might believe."),
            .init(number: 8, text: "He was not that Light, but was sent to bear witness of that Light."),
            .init(number: 9, text: "That was the true Light, which lighteth every man that cometh into the world."),
            .init(number: 10, text: "He was in the world, and the world was made by him, and the world knew him not."),
            .init(number: 11, text: "He came unto his own, and his own received him not."),
            .init(number: 12, text: "But as many as received him, to them gave he power to become the sons of God, even to them that believe on his name:"),
            .init(number: 13, text: "Which were born, not of blood, nor of the will of the flesh, nor of the will of man, but of God."),
            .init(number: 14, text: "And the Word was made flesh, and dwelt among us, (and we beheld his glory, the glory as of the only begotten of the Father,) full of grace and truth."),
            .init(number: 15, text: "John bare witness of him, and cried, saying, This was he of whom I spake, He that cometh after me is preferred before me: for he was before me."),
            .init(number: 16, text: "And of his fulness have all we received, and grace for grace."),
            .init(number: 17, text: "For the law was given by Moses, but grace and truth came by Jesus Christ."),
            .init(number: 18, text: "No man hath seen God at any time; the only begotten Son, which is in the bosom of the Father, he hath declared him.")
        ],
        "BSB-43-1": [
            .init(number: 1, text: "In the beginning was the Word, and the Word was with God, and the Word was God."),
            .init(number: 2, text: "He was with God in the beginning."),
            .init(number: 3, text: "Through Him all things were made, and without Him nothing was made that has been made."),
            .init(number: 4, text: "In Him was life, and that life was the light of men."),
            .init(number: 5, text: "The Light shines in the darkness, and the darkness has not overcome it."),
            .init(number: 6, text: "There came a man who was sent from God. His name was John."),
            .init(number: 7, text: "He came as a witness to testify about the Light, so that through him everyone might believe."),
            .init(number: 8, text: "He himself was not the Light, but he came to testify about the Light."),
            .init(number: 9, text: "The true Light who gives light to every man was coming into the world."),
            .init(number: 10, text: "He was in the world, and though the world was made through Him, the world did not recognize Him."),
            .init(number: 11, text: "He came to His own, and His own did not receive Him."),
            .init(number: 12, text: "But to all who did receive Him, to those who believed in His name, He gave the right to become children of God—"),
            .init(number: 13, text: "children born not of blood, nor of the desire or will of man, but born of God."),
            .init(number: 14, text: "The Word became flesh and made His dwelling among us. We have seen His glory, the glory of the one and only Son from the Father, full of grace and truth."),
            .init(number: 15, text: "John testified concerning Him. He cried out, saying, “This is He of whom I said, ‘He who comes after me has surpassed me because He was before me.’”"),
            .init(number: 16, text: "From His fullness we have all received grace upon grace."),
            .init(number: 17, text: "For the law was given through Moses; grace and truth came through Jesus Christ."),
            .init(number: 18, text: "No one has ever seen God, but the one and only Son, who is Himself God and is at the Father’s side, has made Him known.")
        ]
    ]
}

// MARK: - Concurrency Helpers for Background Download & Fast Whole-Bible Search

private actor ChapterDownloadQueue {
    private let items: [(book: Int, chapter: Int)]
    private var index: Int = 0

    init(items: [(book: Int, chapter: Int)]) {
        self.items = items
    }

    func next() -> (book: Int, chapter: Int)? {
        guard index < items.count else { return nil }
        let item = items[index]
        index += 1
        return item
    }
}

private struct CachedChapterEntry: Sendable {
    let book: Int
    let chapter: Int
    let verses: [BibleVerse]
}

private actor BibleSearchCorpusCache {
    private var cache: [BibleTranslation: [CachedChapterEntry]] = [:]

    func invalidate(translation: BibleTranslation) {
        cache.removeValue(forKey: translation)
    }

    func chapters(for translation: BibleTranslation, cacheDirectory: URL) -> [CachedChapterEntry] {
        if let existing = cache[translation] {
            return existing
        }

        let prefix = "\(translation.rawValue)-"
        guard let files = try? FileManager.default.contentsOfDirectory(
            at: cacheDirectory,
            includingPropertiesForKeys: nil
        ) else {
            return []
        }

        var parsed: [(book: Int, chapter: Int, url: URL)] = []
        for file in files where file.pathExtension == "json" {
            let stem = file.deletingPathExtension().lastPathComponent
            guard stem.hasPrefix(prefix) else { continue }
            let parts = stem.split(separator: "-")
            guard parts.count == 3,
                  let bNum = Int(parts[1]),
                  let cNum = Int(parts[2]) else { continue }
            parsed.append((bNum, cNum, file))
        }

        // Canonical book & chapter order (Genesis 1 -> Revelation 22)
        parsed.sort { lhs, rhs in
            if lhs.book != rhs.book { return lhs.book < rhs.book }
            return lhs.chapter < rhs.chapter
        }

        let decoder = JSONDecoder()
        var entries: [CachedChapterEntry] = []
        entries.reserveCapacity(parsed.count)

        for item in parsed {
            if let data = try? Data(contentsOf: item.url),
               let verses = try? decoder.decode([BibleVerse].self, from: data),
               !verses.isEmpty {
                entries.append(CachedChapterEntry(book: item.book, chapter: item.chapter, verses: verses))
            }
        }

        cache[translation] = entries
        return entries
    }
}
