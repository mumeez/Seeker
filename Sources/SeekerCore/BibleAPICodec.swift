import Foundation

/// Decoded verse returned by the Free Use Bible API (`bible.helloao.org`).
public struct DecodedBibleVerse: Equatable, Hashable, Sendable {
    public let number: Int
    public let text: String

    public init(number: Int, text: String) {
        self.number = number
        self.text = text
    }
}

/// Pure-Swift client/decoder for the Free Use Bible API (`https://bible.helloao.org`).
public enum HelloAOBibleAPI {
    /// Standard 3-letter USFM book identifiers ordered 1 (Genesis) through 66 (Revelation).
    public static let usfmBookCodes: [String] = [
        // Old Testament (1–39)
        "GEN", "EXO", "LEV", "NUM", "DEU", "JOS", "JDG", "RUT", "1SA", "2SA",
        "1KI", "2KI", "1CH", "2CH", "EZR", "NEH", "EST", "JOB", "PSA", "PRO",
        "ECC", "SNG", "ISA", "JER", "LAM", "EZK", "DAN", "HOS", "JOL", "AMO",
        "OBA", "JON", "MIC", "NAM", "HAB", "ZEP", "HAG", "ZEC", "MAL",
        // New Testament (40–66)
        "MAT", "MRK", "LUK", "JHN", "ACT", "ROM", "1CO", "2CO", "GAL", "EPH",
        "PHP", "COL", "1TH", "2TH", "1TI", "2TI", "TIT", "PHM", "HEB", "JAS",
        "1PE", "2PE", "1JN", "2JN", "3JN", "JUD", "REV"
    ]

    public static func usfmCode(forBookNumber number: Int) -> String? {
        guard number >= 1, number <= usfmBookCodes.count else { return nil }
        return usfmBookCodes[number - 1]
    }

    public static func chapterURL(translationID: String, bookNumber: Int, chapter: Int) -> URL? {
        guard chapter >= 1, let usfm = usfmCode(forBookNumber: bookNumber) else { return nil }
        return URL(string: "https://bible.helloao.org/api/\(translationID)/\(usfm)/\(chapter).json")
    }

    /// Decodes a HelloAO chapter JSON payload (supports both standard `.json` and `.simple.json` formats).
    public static func decodeChapterVerses(from data: Data) -> [DecodedBibleVerse]? {
        guard let root = try? JSONDecoder().decode(ChapterResponse.self, from: data) else {
            return nil
        }

        var versesByNumber: [Int: String] = [:]
        for item in root.chapter.content {
            guard item.type == "verse", let number = item.number else { continue }
            let rawText: String
            if let direct = item.text {
                rawText = direct
            } else if let parts = item.content {
                rawText = flattenVerseParts(parts)
            } else {
                continue
            }

            let cleaned = normalizeWhitespace(rawText)
            guard !cleaned.isEmpty else { continue }
            if let existing = versesByNumber[number] {
                versesByNumber[number] = normalizeWhitespace(existing + " " + cleaned)
            } else {
                versesByNumber[number] = cleaned
            }
        }

        let sorted = versesByNumber
            .map { DecodedBibleVerse(number: $0.key, text: $0.value) }
            .sorted { $0.number < $1.number }
        return sorted.isEmpty ? nil : sorted
    }

    private static func flattenVerseParts(_ parts: [VerseContentPart]) -> String {
        var chunks: [String] = []
        for part in parts {
            switch part {
            case .text(let str):
                chunks.append(str)
            case .styledText(let str):
                chunks.append(str)
            case .lineBreak:
                chunks.append(" ")
            case .ignored:
                break
            }
        }
        return chunks.joined(separator: " ")
    }

    private static func normalizeWhitespace(_ text: String) -> String {
        var s = text
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        // Clean up spaces inserted immediately before punctuation when joining inline spans
        s = s.replacingOccurrences(of: #"\s+([,.;:!?)\]}”’])"#, with: "$1", options: .regularExpression)
        s = s.replacingOccurrences(of: #"([(\[{“‘])\s+"#, with: "$1", options: .regularExpression)
        return s
    }

    // MARK: - HelloAO Wire DTOs

    private struct ChapterResponse: Decodable {
        let chapter: ChapterBody
    }

    private struct ChapterBody: Decodable {
        let content: [ChapterItem]
    }

    private struct ChapterItem: Decodable {
        let type: String
        let number: Int?
        let text: String?
        let content: [VerseContentPart]?
    }

    private enum VerseContentPart: Decodable {
        case text(String)
        case styledText(String)
        case lineBreak
        case ignored

        private enum CodingKeys: String, CodingKey {
            case text
            case lineBreak
            case noteId
            case heading
        }

        init(from decoder: Decoder) throws {
            if let single = try? decoder.singleValueContainer(),
               let str = try? single.decode(String.self) {
                self = .text(str)
                return
            }

            let container = try decoder.container(keyedBy: CodingKeys.self)
            if let text = try? container.decode(String.self, forKey: .text) {
                self = .styledText(text)
            } else if (try? container.decode(Bool.self, forKey: .lineBreak)) == true {
                self = .lineBreak
            } else {
                // Skip footnote markers (`noteId`), embedded headings, or unknown metadata objects
                self = .ignored
            }
        }
    }
}
