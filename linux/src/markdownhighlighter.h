#pragma once

#include <QColor>
#include <QSyntaxHighlighter>

// Live Markdown styling for the editors: headings grow and go bold, list
// markers and task boxes take the accent colour, quotes and rules fade, and
// inline bold/italic/code/strike is shown while typing.
class MarkdownHighlighter : public QSyntaxHighlighter {
    Q_OBJECT

public:
    explicit MarkdownHighlighter(QTextDocument *document);

    void setColors(const QColor &ink, const QColor &accent, const QColor &muted);

protected:
    void highlightBlock(const QString &text) override;

private:
    QFont headingFont(int level) const;

    QColor m_ink;
    QColor m_accent;
    QColor m_muted;
};
