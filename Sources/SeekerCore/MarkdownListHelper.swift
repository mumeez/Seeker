import Foundation

/// Pure-Swift helper for CommonMark/GFM list & checkbox input handling in the Markdown editor.
/// Preserves standard `- `, `* `, `+ ` list markers in the underlying file text (never rewrites them to Unicode `• `).
public enum MarkdownListHelper {
    public struct LineReplacement: Equatable, Sendable {
        public let replaceLengthFromIndent: Int
        public let indentLength: Int
        public let replacement: String
        public let cursorOffsetFromReplaceStart: Int
    }

    /// Evaluates whether inserting `inserted` at the end of `beforeCursor` on the current line
    /// should trigger a Markdown shortcut expansion (checkboxes only — standard bullet markers are preserved verbatim).
    public static func expansionForInsertedCharacter(
        _ inserted: String,
        beforeCursor: String
    ) -> LineReplacement? {
        if inserted == "]" {
            // Instant checkbox expansion: "-[", "-[ ", "[" at start of line -> "- [ ] "
            if let indent = firstCapture(#"^(\s*)(?:[-*+•]\s*\[|\[)\s?$"#, in: beforeCursor) {
                return LineReplacement(
                    replaceLengthFromIndent: beforeCursor.count - indent.count,
                    indentLength: indent.count,
                    replacement: "- [ ] ",
                    cursorOffsetFromReplaceStart: 6
                )
            }
            return nil
        }

        if inserted == " ", !beforeCursor.isEmpty {
            // Convert "-[]", "-[ ]", "[]" + space -> "- [ ] "
            if let indent = firstCapture(#"^(\s*)(?:[-*+•]\s*|\b)\[\s?\]$"#, in: beforeCursor) {
                return LineReplacement(
                    replaceLengthFromIndent: beforeCursor.count - indent.count,
                    indentLength: indent.count,
                    replacement: "- [ ] ",
                    cursorOffsetFromReplaceStart: 6
                )
            }
            // Deliberately do NOT rewrite "-", "*", "+" into Unicode "• " so files stay standard CommonMark/GFM.
            return nil
        }

        return nil
    }

    private static func firstCapture(_ pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(location: 0, length: (text as NSString).length)),
              match.numberOfRanges > 1 else {
            return nil
        }
        return (text as NSString).substring(with: match.range(at: 1))
    }
}
