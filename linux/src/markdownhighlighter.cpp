#include "markdownhighlighter.h"

#include <QFont>
#include <QRegularExpression>
#include <QTextDocument>

namespace {

const int kFenceState = 1;

// Heading, list and quote markers: the punctuation is dimmed so the words
// read like prose, while the line itself keeps the text colour.
QTextCharFormat markerFormat(const QColor &color, bool bold)
{
    QTextCharFormat format;
    format.setForeground(color);
    if (bold)
        format.setFontWeight(QFont::DemiBold);
    return format;
}

} // namespace

MarkdownHighlighter::MarkdownHighlighter(QTextDocument *document)
    : QSyntaxHighlighter(document)
{
}

void MarkdownHighlighter::setColors(const QColor &ink, const QColor &accent, const QColor &muted)
{
    if (m_ink == ink && m_accent == accent && m_muted == muted)
        return;
    m_ink = ink;
    m_accent = accent;
    m_muted = muted;
    rehighlight();
}

QFont MarkdownHighlighter::headingFont(int level) const
{
    static const double scale[6] = { 1.60, 1.38, 1.22, 1.12, 1.06, 1.0 };
    QFont font = document()->defaultFont();
    const double factor = scale[qBound(1, level, 6) - 1];
    if (font.pixelSize() > 0)
        font.setPixelSize(qMax(9, qRound(font.pixelSize() * factor)));
    else
        font.setPointSizeF(qMax(7.0, font.pointSizeF() * factor));
    font.setBold(true);
    return font;
}

void MarkdownHighlighter::highlightBlock(const QString &text)
{
    static const QRegularExpression fenceRe(QStringLiteral("^\\s{0,3}(`{3,}|~{3,})"));
    static const QRegularExpression headingRe(QStringLiteral("^(\\s{0,3})(#{1,6})(\\s+)(.*)$"));
    static const QRegularExpression setextRe(QStringLiteral("^\\s{0,3}(=+|-{2,})\\s*$"));
    static const QRegularExpression quoteRe(QStringLiteral("^(\\s{0,3}(?:>\\s?)+)"));
    static const QRegularExpression taskRe(QStringLiteral("^(\\s*)([-*+])(\\s+)(\\[[ xX]\\])(\\s+)"));
    static const QRegularExpression bulletRe(QStringLiteral("^(\\s*)([-*+])(\\s+)"));
    static const QRegularExpression orderedRe(QStringLiteral("^(\\s*)(\\d{1,9}[.)])(\\s+)"));
    static const QRegularExpression ruleRe(
        QStringLiteral("^\\s{0,3}(?:(?:-\\s*){3,}|(?:\\*\\s*){3,}|(?:_\\s*){3,})$"));
    static const QRegularExpression codeRe(QStringLiteral("`([^`\\n]+)`"));
    static const QRegularExpression boldRe(QStringLiteral("(\\*\\*|__)(.+?)\\1"));
    static const QRegularExpression italicRe(QStringLiteral("(^|[^*_\\w])(\\*|_)([^*_\\n]+)(\\*|_)"));
    static const QRegularExpression strikeRe(QStringLiteral("~~(.+?)~~"));

    const int previous = previousBlockState();

    // Fenced code: everything until the closing fence stays monospaced.
    const auto fenceMatch = fenceRe.match(text);
    if (fenceMatch.hasMatch()) {
        QTextCharFormat format;
        format.setForeground(m_muted);
        format.setFontFamilies({ QStringLiteral("monospace") });
        setFormat(0, static_cast<int>(text.length()), format);
        setCurrentBlockState(previous == kFenceState ? 0 : kFenceState);
        return;
    }
    if (previous == kFenceState) {
        QTextCharFormat format;
        format.setForeground(m_muted);
        format.setFontFamilies({ QStringLiteral("monospace") });
        setFormat(0, static_cast<int>(text.length()), format);
        setCurrentBlockState(kFenceState);
        return;
    }
    setCurrentBlockState(0);

    // A line of --- under a title is a heading rule, not a horizontal rule.
    const auto setext = setextRe.match(text);
    if (setext.hasMatch()) {
        setFormat(0, static_cast<int>(text.length()), markerFormat(m_muted, false));
        return;
    }

    const auto heading = headingRe.match(text);
    if (heading.hasMatch()) {
        const int level = static_cast<int>(heading.captured(2).length());
        setFormat(0, static_cast<int>(text.length()), headingFont(level));

        QTextCharFormat hashFormat = markerFormat(m_accent, true);
        hashFormat.setFont(headingFont(level));
        setFormat(heading.capturedStart(2), heading.capturedLength(2), hashFormat);
        return;
    }

    if (ruleRe.match(text).hasMatch()) {
        setFormat(0, static_cast<int>(text.length()), markerFormat(m_muted, false));
        return;
    }

    const auto quote = quoteRe.match(text);
    if (quote.hasMatch()) {
        QTextCharFormat format;
        format.setForeground(m_muted);
        format.setFontItalic(true);
        setFormat(0, static_cast<int>(text.length()), format);
        return;
    }

    const auto task = taskRe.match(text);
    if (task.hasMatch()) {
        QTextCharFormat boxFormat = markerFormat(m_accent, true);
        setFormat(task.capturedStart(2), task.capturedLength(2) + task.capturedLength(3), boxFormat);
        setFormat(task.capturedStart(4), task.capturedLength(4), boxFormat);
    } else {
        const auto bullet = bulletRe.match(text);
        const auto ordered = orderedRe.match(text);
        if (bullet.hasMatch()) {
            setFormat(bullet.capturedStart(2), bullet.capturedLength(2) + bullet.capturedLength(3),
                      markerFormat(m_accent, true));
        } else if (ordered.hasMatch()) {
            setFormat(ordered.capturedStart(2), ordered.capturedLength(2) + ordered.capturedLength(3),
                      markerFormat(m_accent, true));
        }
    }

    // Inline runs, last one wins on overlap, which reads well enough in a
    // plain editor.
    QTextCharFormat mono;
    mono.setFontFamilies({ QStringLiteral("monospace") });
    mono.setForeground(m_muted);
    for (auto it = codeRe.globalMatch(text); it.hasNext();) {
        const auto match = it.next();
        setFormat(match.capturedStart(), match.capturedLength(), mono);
    }

    QTextCharFormat bold;
    bold.setFontWeight(QFont::Bold);
    for (auto it = boldRe.globalMatch(text); it.hasNext();) {
        const auto match = it.next();
        setFormat(match.capturedStart(), match.capturedLength(), bold);
    }

    QTextCharFormat italic;
    italic.setFontItalic(true);
    for (auto it = italicRe.globalMatch(text); it.hasNext();) {
        const auto match = it.next();
        setFormat(match.capturedStart(2), match.capturedLength(2) + match.capturedLength(3)
                                             + match.capturedLength(4),
                  italic);
    }

    QTextCharFormat strike;
    strike.setFontStrikeOut(true);
    strike.setForeground(m_muted);
    for (auto it = strikeRe.globalMatch(text); it.hasNext();) {
        const auto match = it.next();
        setFormat(match.capturedStart(), match.capturedLength(), strike);
    }
}
