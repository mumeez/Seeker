import Foundation
import SwiftUI

// MARK: - Bible Translations & Schuyler-Inspired Bindings

enum BibleTranslation: String, CaseIterable, Identifiable, Codable {
    case kjv1611 = "KJV"
    case bsb = "BSB"
    case nlt = "NLT"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .kjv1611: return "1611 KJV"
        case .bsb: return "BSB"
        case .nlt: return "NLT"
        }
    }

    var fullName: String {
        switch self {
        case .kjv1611: return "King James Version (1611)"
        case .bsb: return "Berean Standard Bible"
        case .nlt: return "New Living Translation"
        }
    }

    var apiCode: String {
        switch self {
        case .kjv1611: return "KJV"
        case .bsb: return "BSB"
        case .nlt: return "NLT"
        }
    }
}

enum SchuylerBinding: String, CaseIterable, Identifiable {
    case imperialBlue = "Imperial Blue"
    case britishTan = "British Tan"
    case firebrickRed = "Firebrick Red"
    case blackGoatskin = "Black Goatskin"
    case forestGreen = "Forest Green"

    var id: String { rawValue }

    var leatherColors: [Color] {
        switch self {
        case .imperialBlue: return [Color(hex: "#1A2E4C"), Color(hex: "#101E33")]
        case .britishTan: return [Color(hex: "#8A4B24"), Color(hex: "#5E3114")]
        case .firebrickRed: return [Color(hex: "#6E1E24"), Color(hex: "#481014")]
        case .blackGoatskin: return [Color(hex: "#232325"), Color(hex: "#101012")]
        case .forestGreen: return [Color(hex: "#1C3F2F"), Color(hex: "#10281D")]
        }
    }

    var goldFoil: Color {
        switch self {
        case .britishTan: return Color(hex: "#E8C678")
        default: return Color(hex: "#E5C168")
        }
    }

    var artGiltEdge: Color {
        Color(hex: "#A82A2A") // Classic Schuyler red-under-gold art-gilt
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
    let kind: String // "Cross-Ref" or "1611 Note" or "Footnote"
    let label: String
    let detail: String
    let targetBookNumber: Int?
    let targetChapter: Int?
}

// MARK: - Complete 66-Book Canon

enum BibleCanon {
    static let books: [BibleBookInfo] = [
        // Old Testament (1–39)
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
        // New Testament (40–66)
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

    static func book(number: Int) -> BibleBookInfo {
        books.first { $0.number == number } ?? books[0]
    }
}

// MARK: - Bible Store (Cached On-Demand Fetch + Built-In Offline Chapters + KJV References)

@Observable
final class BibleStore {
    var primaryTranslation: BibleTranslation = .kjv1611
    var secondaryTranslation: BibleTranslation = .bsb
    var selectedBookNumber: Int = 43 // John
    var selectedChapter: Int = 1

    // Display Controls
    var isVirtualBible: Bool = true
    var binding: SchuylerBinding = .imperialBlue
    var columnLayout: BibleColumnLayout = .double
    var textFormat: BibleTextFormat = .verseByVerse
    var isSplitView: Bool = false
    var showReferencesSidebar: Bool = false
    var showBibleControls: Bool = false

    // Spread page navigation in Virtual Bible mode
    var spreadPageIndex: Int = 0
    var pageTurnNonce: Int = 0
    var lastTurnDirection: Int = 1

    // Loaded Verses
    var primaryVerses: [BibleVerse] = []
    var secondaryVerses: [BibleVerse] = []
    var isLoading: Bool = false
    var loadNotice: String? = nil

    private var memoryCache: [String: [BibleVerse]] = [:]

    var currentBook: BibleBookInfo {
        BibleCanon.book(number: selectedBookNumber)
    }

    private var cacheDirectory: URL {
        let dir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Documents/Seeker/BibleCache", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    init() {
        loadCurrentChapter()
    }

    func navigate(book: Int, chapter: Int) {
        let info = BibleCanon.book(number: book)
        selectedBookNumber = info.number
        selectedChapter = min(max(chapter, 1), info.chapters)
        spreadPageIndex = 0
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

    func previousChapter() {
        if selectedChapter > 1 {
            navigate(book: selectedBookNumber, chapter: selectedChapter - 1)
        } else if selectedBookNumber > 1 {
            let prev = BibleCanon.book(number: selectedBookNumber - 1)
            navigate(book: prev.number, chapter: prev.chapters)
        }
    }

    func loadCurrentChapter() {
        loadNotice = nil
        let b = selectedBookNumber
        let c = selectedChapter
        let t1 = primaryTranslation
        let t2 = secondaryTranslation
        let needSplit = isSplitView

        fetchChapter(translation: t1, book: b, chapter: c) { [weak self] verses, notice in
            guard let self, self.selectedBookNumber == b, self.selectedChapter == c, self.primaryTranslation == t1 else { return }
            self.primaryVerses = verses
            if let notice { self.loadNotice = notice }
        }

        if needSplit {
            fetchChapter(translation: t2, book: b, chapter: c) { [weak self] verses, _ in
                guard let self, self.selectedBookNumber == b, self.selectedChapter == c, self.secondaryTranslation == t2 else { return }
                self.secondaryVerses = verses
            }
        }
    }

    private func cacheKey(_ t: BibleTranslation, _ b: Int, _ c: Int) -> String {
        "\(t.rawValue)-\(b)-\(c)"
    }

    private func fetchChapter(
        translation: BibleTranslation,
        book: Int,
        chapter: Int,
        completion: @escaping ([BibleVerse], String?) -> Void
    ) {
        let key = cacheKey(translation, book, chapter)

        // 1. Memory cache
        if let cached = memoryCache[key] {
            completion(cached, nil)
            return
        }

        // 2. Disk cache (~/Documents/Seeker/BibleCache/)
        let diskURL = cacheDirectory.appendingPathComponent("\(key).json")
        if let data = try? Data(contentsOf: diskURL),
           let decoded = try? JSONDecoder().decode([BibleVerse].self, from: data),
           !decoded.isEmpty {
            memoryCache[key] = decoded
            completion(decoded, nil)
            return
        }

        // 3. Built-in offline fallback check (show immediately if available while network refreshes or offline)
        let builtIn = Self.builtInChapter(translation: translation, book: book, chapter: chapter)
        if let builtIn {
            memoryCache[key] = builtIn
            completion(builtIn, nil)
            return
        }

        // 4. Fetch on-demand from bolls.life API and cache to disk for permanent offline use
        isLoading = true
        let urlStr = "https://bolls.life/get-text/\(translation.apiCode)/\(book)/\(chapter)/"
        guard let url = URL(string: urlStr) else {
            isLoading = false
            completion([], "Invalid Bible URL")
            return
        }

        URLSession.shared.dataTask(with: url) { [weak self] data, _, error in
            DispatchQueue.main.async {
                guard let self else { return }
                self.isLoading = false
                if let data,
                   let raw = try? JSONDecoder().decode([BollsVerseDTO].self, from: data),
                   !raw.isEmpty {
                    let cleaned = raw.map { dto in
                        BibleVerse(number: dto.verse, text: Self.stripHTML(dto.text))
                    }.sorted { $0.number < $1.number }
                    self.memoryCache[key] = cleaned
                    if let encoded = try? JSONEncoder().encode(cleaned) {
                        try? encoded.write(to: diskURL, options: .atomic)
                    }
                    completion(cleaned, nil)
                } else {
                    let msg = error?.localizedDescription ?? "Connect to the internet once to cache \(translation.displayName) \(BibleCanon.book(number: book).name) \(chapter)."
                    completion([], msg)
                }
            }
        }.resume()
    }

    private struct BollsVerseDTO: Decodable {
        let verse: Int
        let text: String
    }

    private static func stripHTML(_ raw: String) -> String {
        raw
            .replacingOccurrences(of: #"<S>\d+</S>"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"<[^>]+>"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: "&nbsp;", with: " ")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - KJV Cross-References & 1611 Study Footnotes

    var kjvReferencesForCurrentChapter: [BibleReferenceNote] {
        let key = "\(selectedBookNumber)-\(selectedChapter)"
        if let curated = Self.curatedKJVReferences[key] {
            return curated
        }
        // Provide helpful chapter-level study metadata for any KJV chapter
        let book = currentBook
        return [
            BibleReferenceNote(
                verse: 1,
                kind: "1611 Note",
                label: "\(book.name) \(selectedChapter)",
                detail: "Authorized King James Version (1611) · \(book.testament == "OT" ? "Old Testament" : "New Testament"). Select Genesis 1, Psalm 23, Proverbs 3, John 1, John 3, or Romans 8 for full curated cross-references and 1611 marginal notes.",
                targetBookNumber: nil,
                targetChapter: nil
            )
        ]
    }

    private static let curatedKJVReferences: [String: [BibleReferenceNote]] = [
        "1-1": [
            .init(verse: 1, kind: "Cross-Ref", label: "John 1:1–3", detail: "In the beginning was the Word, and the Word was with God, and the Word was God.", targetBookNumber: 43, targetChapter: 1),
            .init(verse: 1, kind: "Cross-Ref", label: "Hebrews 11:3", detail: "Through faith we understand that the worlds were framed by the word of God.", targetBookNumber: 58, targetChapter: 11),
            .init(verse: 2, kind: "1611 Note", label: "“without form”", detail: "Heb. tohu wa-bohu — wasteland, empty, and unformed before God's creative word.", targetBookNumber: nil, targetChapter: nil),
            .init(verse: 3, kind: "Cross-Ref", label: "2 Corinthians 4:6", detail: "For God, who commanded the light to shine out of darkness, hath shined in our hearts.", targetBookNumber: 47, targetChapter: 4),
            .init(verse: 26, kind: "1611 Note", label: "“Let us make man”", detail: "Plural deliberation of the Godhead; compare Genesis 3:22, 11:7, and Isaiah 6:8.", targetBookNumber: 23, targetChapter: 6),
            .init(verse: 27, kind: "Cross-Ref", label: "Matthew 19:4", detail: "He which made them at the beginning made them male and female.", targetBookNumber: 40, targetChapter: 19)
        ],
        "19-23": [
            .init(verse: 1, kind: "Cross-Ref", label: "John 10:11", detail: "I am the good shepherd: the good shepherd giveth his life for the sheep.", targetBookNumber: 43, targetChapter: 10),
            .init(verse: 1, kind: "Cross-Ref", label: "Isaiah 40:11", detail: "He shall feed his flock like a shepherd: he shall gather the lambs with his arm.", targetBookNumber: 23, targetChapter: 40),
            .init(verse: 2, kind: "1611 Note", label: "“green pastures”", detail: "Heb. pastures of tender grass; “still waters” — Heb. waters of quietness / rest.", targetBookNumber: nil, targetChapter: nil),
            .init(verse: 4, kind: "1611 Note", label: "“shadow of death”", detail: "Heb. tsalmaveth — deepest gloom or mortal peril.", targetBookNumber: nil, targetChapter: nil),
            .init(verse: 6, kind: "Cross-Ref", label: "Psalm 27:4", detail: "That I may dwell in the house of the LORD all the days of my life.", targetBookNumber: 19, targetChapter: 27)
        ],
        "20-3": [
            .init(verse: 5, kind: "Cross-Ref", label: "Psalm 37:5", detail: "Commit thy way unto the LORD; trust also in him; and he shall bring it to pass.", targetBookNumber: 19, targetChapter: 37),
            .init(verse: 6, kind: "1611 Note", label: "“direct thy paths”", detail: "Heb. make smooth or straight thy ways.", targetBookNumber: nil, targetChapter: nil),
            .init(verse: 11, kind: "Cross-Ref", label: "Hebrews 12:5–6", detail: "My son, despise not thou the chastening of the Lord.", targetBookNumber: 58, targetChapter: 12)
        ],
        "43-1": [
            .init(verse: 1, kind: "Cross-Ref", label: "Genesis 1:1", detail: "In the beginning God created the heaven and the earth.", targetBookNumber: 1, targetChapter: 1),
            .init(verse: 1, kind: "1611 Note", label: "“the Word”", detail: "Gk. Logos — the eternal self-expression and wisdom of God (cf. Rev. 19:13).", targetBookNumber: 66, targetChapter: 19),
            .init(verse: 3, kind: "Cross-Ref", label: "Colossians 1:16", detail: "For by him were all things created, that are in heaven, and that are in earth.", targetBookNumber: 51, targetChapter: 1),
            .init(verse: 5, kind: "1611 Note", label: "“comprehended”", detail: "Gk. katelaben — either “grasped/understood” or “overcame/extinguished.”", targetBookNumber: nil, targetChapter: nil),
            .init(verse: 14, kind: "1611 Note", label: "“dwelt among us”", detail: "Gk. eskenosen — literally “pitched His tabernacle / tented among us” (cf. Exodus 40:34).", targetBookNumber: 2, targetChapter: 40),
            .init(verse: 29, kind: "Cross-Ref", label: "Isaiah 53:7", detail: "He is brought as a lamb to the slaughter.", targetBookNumber: 23, targetChapter: 53)
        ],
        "43-3": [
            .init(verse: 3, kind: "1611 Note", label: "“born again”", detail: "1611 margin: “Or, from above” (Gk. anothen carries both senses).", targetBookNumber: nil, targetChapter: nil),
            .init(verse: 14, kind: "Cross-Ref", label: "Numbers 21:9", detail: "Moses made a serpent of brass, and put it upon a pole.", targetBookNumber: 4, targetChapter: 21),
            .init(verse: 16, kind: "Cross-Ref", label: "Romans 5:8", detail: "God commendeth his love toward us, in that, while we were yet sinners, Christ died for us.", targetBookNumber: 45, targetChapter: 5),
            .init(verse: 16, kind: "Cross-Ref", label: "1 John 4:9", detail: "In this was manifested the love of God toward us, because that God sent his only begotten Son.", targetBookNumber: 62, targetChapter: 4)
        ],
        "45-8": [
            .init(verse: 1, kind: "Cross-Ref", label: "John 5:24", detail: "He that heareth my word... shall not come into condemnation.", targetBookNumber: 43, targetChapter: 5),
            .init(verse: 15, kind: "1611 Note", label: "“Abba, Father”", detail: "Aramaic term of intimate filial trust used by Jesus in Mark 14:36.", targetBookNumber: 41, targetChapter: 14),
            .init(verse: 28, kind: "Cross-Ref", label: "Genesis 50:20", detail: "God meant it unto good, to bring to pass, as it is this day.", targetBookNumber: 1, targetChapter: 50),
            .init(verse: 38, kind: "Cross-Ref", label: "John 10:28–29", detail: "Neither shall any man pluck them out of my hand.", targetBookNumber: 43, targetChapter: 10)
        ]
    ]

    // MARK: - Built-In Offline Starter Passages (KJV & BSB)

    private static func builtInChapter(translation: BibleTranslation, book: Int, chapter: Int) -> [BibleVerse]? {
        let key = "\(translation.rawValue)-\(book)-\(chapter)"
        return offlineChapters[key]
    }

    private static let offlineChapters: [String: [BibleVerse]] = [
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
