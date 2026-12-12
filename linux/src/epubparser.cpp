#include "epubparser.h"

#include <md4c-html.h>
#include <zip.h>

#include <QBuffer>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QHash>
#include <QImage>
#include <QRegularExpression>
#include <QSaveFile>
#include <QSet>
#include <QUrl>
#include <QXmlStreamReader>

#include <algorithm>
#include <memory>

namespace {

struct ZipCloser {
    void operator()(zip_t *z) const noexcept {
        if (z) {
            zip_close(z);
        }
    }
};

struct ZipFileCloser {
    void operator()(zip_file_t *zf) const noexcept {
        if (zf) {
            zip_fclose(zf);
        }
    }
};

using UniqueZip = std::unique_ptr<zip_t, ZipCloser>;
using UniqueZipFile = std::unique_ptr<zip_file_t, ZipFileCloser>;

struct ManifestItem {
    QString id;
    QString href;
    QString mediaType;
    QString properties;
};

struct OpfPackage {
    QString title;
    QString author;
    QString coverId;
    QString coverHref;
    QString ncxId;
    QString ncxHref;
    QString navHref;
    QHash<QString, ManifestItem> manifest;
    QStringList spineIdRefs;
};

struct RawTocItem {
    QString title;
    QString href;
    int level = 0;
};

QString normalizeHref(const QString &href) {
    QString noFrag = href.section(QLatin1Char('#'), 0, 0);
    QString decoded = QUrl::fromPercentEncoding(noFrag.toUtf8());
    decoded.replace(QLatin1Char('\\'), QLatin1Char('/'));
    while (decoded.startsWith(QLatin1Char('/'))) {
        decoded.remove(0, 1);
    }
    return decoded.trimmed();
}

QString decodeHtmlEntities(QString text) {
    static const QPair<QLatin1String, QString> kNamed[] = {
        {QLatin1String("&nbsp;"), QStringLiteral(" ")},
        {QLatin1String("&mdash;"), QStringLiteral("\u2014")},
        {QLatin1String("&ndash;"), QStringLiteral("\u2013")},
        {QLatin1String("&hellip;"), QStringLiteral("\u2026")},
        {QLatin1String("&lsquo;"), QStringLiteral("\u2018")},
        {QLatin1String("&rsquo;"), QStringLiteral("\u2019")},
        {QLatin1String("&ldquo;"), QStringLiteral("\u201C")},
        {QLatin1String("&rdquo;"), QStringLiteral("\u201D")},
        {QLatin1String("&copy;"), QStringLiteral("\u00A9")},
        {QLatin1String("&times;"), QStringLiteral("\u00D7")},
        {QLatin1String("&quot;"), QStringLiteral("\"")},
        {QLatin1String("&apos;"), QStringLiteral("'")},
        {QLatin1String("&#39;"), QStringLiteral("'")},
        {QLatin1String("&lt;"), QStringLiteral("<")},
        {QLatin1String("&gt;"), QStringLiteral(">")},
        {QLatin1String("&amp;"), QStringLiteral("&")},
    };

    if (text.contains(QStringLiteral("&#"))) {
        static const QRegularExpression numEntityRe(QStringLiteral("&#(x?[0-9A-Fa-f]+);"));
        QRegularExpressionMatchIterator it = numEntityRe.globalMatch(text);
        QVector<QRegularExpressionMatch> matches;
        while (it.hasNext()) {
            matches.append(it.next());
        }
        for (int i = matches.size() - 1; i >= 0; --i) {
            const auto &m = matches[i];
            const QString codeStr = m.captured(1);
            bool ok = false;
            uint codePoint = 0;
            if (codeStr.startsWith(QLatin1Char('x'), Qt::CaseInsensitive)) {
                codePoint = codeStr.mid(1).toUInt(&ok, 16);
            } else {
                codePoint = codeStr.toUInt(&ok, 10);
            }
            if (ok && codePoint > 0 && codePoint <= 0x10FFFF && (codePoint < 0xD800 || codePoint > 0xDFFF)) {
                const char32_t codepoint = static_cast<char32_t>(codePoint);
                const QString replacement = QString::fromUcs4(&codepoint, 1);
                text.replace(m.capturedStart(), m.capturedLength(), replacement);
            }
        }
    }

    for (const auto &pair : kNamed) {
        if (text.contains(pair.first)) {
            text.replace(pair.first, pair.second);
        }
    }
    return text;
}

QString stripHtmlToPlain(const QString &html) {
    QString s = html;
    static const QRegularExpression brRe(QStringLiteral("<br\\s*/?>"), QRegularExpression::CaseInsensitiveOption);
    static const QRegularExpression blockEndRe(QStringLiteral("</(p|div|h[1-6]|blockquote|li|tr)>"), QRegularExpression::CaseInsensitiveOption);
    static const QRegularExpression tagRe(QStringLiteral("<[^>]+>"));
    static const QRegularExpression hSpaceRe(QStringLiteral("[ \\t\\r]+"));
    static const QRegularExpression multiNlRe(QStringLiteral("\\n\\s*\\n+"));

    s.replace(brRe, QStringLiteral("\n"));
    s.replace(blockEndRe, QStringLiteral("\n\n"));
    s.remove(tagRe);
    s = decodeHtmlEntities(s);
    s.replace(hSpaceRe, QStringLiteral(" "));
    s.replace(multiNlRe, QStringLiteral("\n\n"));
    return s.trimmed();
}

struct InlineSpan {
    QString text;
    bool italic = false;
    bool bold = false;
    bool code = false;
};

QVector<InlineSpan> parseInlineSpans(const QString &rawInner) {
    static const QRegularExpression tagRe(QStringLiteral("<[^>]+>"));
    static const QRegularExpression hSpaceRe(QStringLiteral("[ \\t\\r]+"));
    static const QRegularExpression nlSpaceAfterRe(QStringLiteral("\\n[ \\t]+"));
    static const QRegularExpression nlSpaceBeforeRe(QStringLiteral("[ \\t]+\\n"));
    static const QRegularExpression multiNlRe(QStringLiteral("\\n{2,}"));
    static const QRegularExpression multiSpaceRe(QStringLiteral(" {2,}"));

    QVector<InlineSpan> spans;
    int italicDepth = 0;
    int boldDepth = 0;
    int codeDepth = 0;

    auto appendText = [&](QString slice) {
        if (slice.isEmpty()) {
            return;
        }
        slice = decodeHtmlEntities(slice);
        slice.replace(hSpaceRe, QStringLiteral(" "));
        slice.replace(nlSpaceAfterRe, QStringLiteral("\n"));
        slice.replace(nlSpaceBeforeRe, QStringLiteral("\n"));
        slice.replace(multiNlRe, QStringLiteral("\n"));
        if (slice.isEmpty()) {
            return;
        }
        const bool isItalic = italicDepth > 0;
        const bool isBold = boldDepth > 0;
        const bool isCode = codeDepth > 0;

        if (!spans.isEmpty() && spans.last().italic == isItalic &&
            spans.last().bold == isBold && spans.last().code == isCode) {
            spans.last().text.append(slice);
            spans.last().text.replace(multiSpaceRe, QStringLiteral(" "));
        } else {
            if (!spans.isEmpty() && spans.last().text.endsWith(QLatin1Char(' ')) &&
                slice.startsWith(QLatin1Char(' '))) {
                slice.remove(0, 1);
            }
            if (!slice.isEmpty()) {
                spans.append(InlineSpan{slice, isItalic, isBold, isCode});
            }
        }
    };

    qsizetype cursor = 0;
    QRegularExpressionMatchIterator it = tagRe.globalMatch(rawInner);
    while (it.hasNext()) {
        const QRegularExpressionMatch m = it.next();
        if (m.capturedStart() > cursor) {
            appendText(rawInner.mid(cursor, m.capturedStart() - cursor));
        }
        cursor = m.capturedEnd();

        QString inner = m.captured(0).mid(1, m.capturedLength() - 2).trimmed();
        if (inner.isEmpty() || inner.startsWith(QLatin1Char('!')) || inner.startsWith(QLatin1Char('?'))) {
            continue;
        }
        const bool isClosing = inner.startsWith(QLatin1Char('/'));
        const bool isSelfClosing = inner.endsWith(QLatin1Char('/'));
        if (isClosing) {
            inner.remove(0, 1);
        }
        QString tagName;
        for (const QChar ch : inner) {
            if (ch.isSpace() || ch == QLatin1Char('/')) {
                break;
            }
            tagName.append(ch.toLower());
        }

        if (tagName == QLatin1String("br")) {
            appendText(QStringLiteral("\n"));
        } else if (tagName == QLatin1String("em") || tagName == QLatin1String("i")) {
            if (isClosing) {
                italicDepth = std::max(0, italicDepth - 1);
            } else if (!isSelfClosing) {
                ++italicDepth;
            }
        } else if (tagName == QLatin1String("strong") || tagName == QLatin1String("b")) {
            if (isClosing) {
                boldDepth = std::max(0, boldDepth - 1);
            } else if (!isSelfClosing) {
                ++boldDepth;
            }
        } else if (tagName == QLatin1String("code") || tagName == QLatin1String("tt")) {
            if (isClosing) {
                codeDepth = std::max(0, codeDepth - 1);
            } else if (!isSelfClosing) {
                ++codeDepth;
            }
        }
    }

    if (cursor < rawInner.size()) {
        appendText(rawInner.mid(cursor));
    }

    // Trim leading whitespace on first span
    while (!spans.isEmpty()) {
        static const QRegularExpression leadWs(QStringLiteral("^\\s+"));
        spans.first().text.remove(leadWs);
        if (spans.first().text.isEmpty()) {
            spans.removeFirst();
        } else {
            break;
        }
    }
    // Trim trailing whitespace on last span
    while (!spans.isEmpty()) {
        static const QRegularExpression trailWs(QStringLiteral("\\s+$"));
        spans.last().text.remove(trailWs);
        if (spans.last().text.isEmpty()) {
            spans.removeLast();
        } else {
            break;
        }
    }

    return spans;
}

QString spansToRichHtml(const QVector<InlineSpan> &spans) {
    QString out;
    for (const auto &span : spans) {
        QString escaped = span.text.toHtmlEscaped();
        escaped.replace(QLatin1Char('\n'), QStringLiteral("<br/>"));
        if (span.code) {
            escaped = QStringLiteral("<code>") + escaped + QStringLiteral("</code>");
        }
        if (span.italic) {
            escaped = QStringLiteral("<em>") + escaped + QStringLiteral("</em>");
        }
        if (span.bold) {
            escaped = QStringLiteral("<b>") + escaped + QStringLiteral("</b>");
        }
        out.append(escaped);
    }
    return out;
}

QString spansToPlain(const QVector<InlineSpan> &spans) {
    QString out;
    for (const auto &span : spans) {
        out.append(span.text);
    }
    return out;
}

struct ArchiveIndex {
    QHash<QString, zip_uint64_t> exact;
    QHash<QString, QString> lowerToExact;
    QStringList orderedPaths;
};

bool buildValidatedArchiveIndex(zip_t *archive, ArchiveIndex &index, QString &errorOut) {
    const zip_int64_t count = zip_get_num_entries(archive, 0);
    if (count < 0) {
        errorOut = QStringLiteral("Failed to inspect ZIP archive entries.");
        return false;
    }

    for (zip_int64_t i = 0; i < count; ++i) {
        const char *rawName = zip_get_name(archive, static_cast<zip_uint64_t>(i), ZIP_FL_ENC_GUESS);
        if (!rawName) {
            errorOut = QStringLiteral("EPUB archive contains an unreadable entry name.");
            return false;
        }
        const QString name = QString::fromUtf8(rawName);
        if (!EpubParser::isSafeArchivePath(name)) {
            errorOut = QStringLiteral("Rejected unsafe archive entry path (Zip-Slip protection): %1").arg(name);
            return false;
        }
        QString normalized = name;
        normalized.replace(QLatin1Char('\\'), QLatin1Char('/'));
        index.exact.insert(normalized, static_cast<zip_uint64_t>(i));
        index.lowerToExact.insert(normalized.toLower(), normalized);
        index.orderedPaths.append(normalized);
    }
    return true;
}

QString findEntryInIndex(const ArchiveIndex &index, const QString &candidate) {
    if (candidate.isEmpty()) {
        return QString();
    }
    if (index.exact.contains(candidate)) {
        return candidate;
    }
    const QString lower = candidate.toLower();
    if (index.lowerToExact.contains(lower)) {
        return index.lowerToExact.value(lower);
    }
    return QString();
}

bool readEntryBytes(zip_t *archive,
                    const ArchiveIndex &index,
                    const QString &entryPath,
                    QByteArray &outBytes,
                    QString &errorOut) {
    outBytes.clear();
    const QString resolvedName = findEntryInIndex(index, entryPath);
    if (resolvedName.isEmpty()) {
        errorOut = QStringLiteral("Archive entry not found: %1").arg(entryPath);
        return false;
    }
    const zip_uint64_t idx = index.exact.value(resolvedName);

    zip_stat_t st;
    zip_stat_init(&st);
    if (zip_stat_index(archive, idx, 0, &st) == 0) {
        if ((st.valid & ZIP_STAT_SIZE) &&
            st.size > static_cast<zip_uint64_t>(EpubParser::kMaxEntryBytes)) {
            errorOut = QStringLiteral("Archive entry exceeds 32MB safety limit: %1").arg(resolvedName);
            return false;
        }
    }

    UniqueZipFile zf(zip_fopen_index(archive, idx, 0));
    if (!zf) {
        errorOut = QStringLiteral("Could not open archive entry: %1").arg(resolvedName);
        return false;
    }

    char buffer[65536];
    qint64 totalRead = 0;
    for (;;) {
        const zip_int64_t n = zip_fread(zf.get(), buffer, sizeof(buffer));
        if (n < 0) {
            errorOut = QStringLiteral("Error reading archive entry: %1").arg(resolvedName);
            outBytes.clear();
            return false;
        }
        if (n == 0) {
            break;
        }
        totalRead += n;
        if (totalRead > EpubParser::kMaxEntryBytes) {
            errorOut = QStringLiteral("Archive entry exceeded 32MB safety limit during decompression: %1").arg(resolvedName);
            outBytes.clear();
            return false;
        }
        outBytes.append(buffer, static_cast<qsizetype>(n));
    }
    return true;
}

QString parseContainerXml(const QByteArray &data) {
    QXmlStreamReader xml(data);
    while (!xml.atEnd()) {
        xml.readNext();
        if (xml.isStartElement() && xml.name().compare(QLatin1String("rootfile"), Qt::CaseInsensitive) == 0) {
            const QString fullPath = xml.attributes().value(QLatin1String("full-path")).toString().trimmed();
            if (!fullPath.isEmpty()) {
                return fullPath;
            }
        }
    }
    return QString();
}

OpfPackage parseOpfXml(const QByteArray &data) {
    OpfPackage pkg;
    QXmlStreamReader xml(data);

    while (!xml.atEnd()) {
        xml.readNext();
        if (!xml.isStartElement()) {
            continue;
        }
        const QString local = xml.name().toString().toLower();
        if (local == QLatin1String("title")) {
            const QString text = xml.readElementText(QXmlStreamReader::IncludeChildElements).trimmed();
            if (pkg.title.isEmpty() && !text.isEmpty()) {
                pkg.title = text;
            }
        } else if (local == QLatin1String("creator")) {
            const QString text = xml.readElementText(QXmlStreamReader::IncludeChildElements).trimmed();
            if (pkg.author.isEmpty() && !text.isEmpty()) {
                pkg.author = text;
            }
        } else if (local == QLatin1String("meta")) {
            const auto attrs = xml.attributes();
            const QString name = attrs.value(QLatin1String("name")).toString().trimmed().toLower();
            const QString content = attrs.value(QLatin1String("content")).toString().trimmed();
            if (name == QLatin1String("cover") && !content.isEmpty()) {
                pkg.coverId = content;
            }
        } else if (local == QLatin1String("item")) {
            const auto attrs = xml.attributes();
            ManifestItem item;
            item.id = attrs.value(QLatin1String("id")).toString().trimmed();
            item.href = attrs.value(QLatin1String("href")).toString().trimmed();
            item.mediaType = attrs.value(QLatin1String("media-type")).toString().trimmed();
            item.properties = attrs.value(QLatin1String("properties")).toString().trimmed();
            if (!item.id.isEmpty() && !item.href.isEmpty()) {
                pkg.manifest.insert(item.id, item);
                const QStringList props = item.properties.split(QLatin1Char(' '), Qt::SkipEmptyParts);
                if (props.contains(QLatin1String("cover-image"), Qt::CaseInsensitive)) {
                    pkg.coverHref = item.href;
                }
                if (props.contains(QLatin1String("nav"), Qt::CaseInsensitive)) {
                    pkg.navHref = item.href;
                }
                if (item.mediaType.compare(QLatin1String("application/x-dtbncx+xml"), Qt::CaseInsensitive) == 0) {
                    pkg.ncxHref = item.href;
                }
            }
        } else if (local == QLatin1String("spine")) {
            const QString tocId = xml.attributes().value(QLatin1String("toc")).toString().trimmed();
            if (!tocId.isEmpty()) {
                pkg.ncxId = tocId;
            }
        } else if (local == QLatin1String("itemref")) {
            const QString idref = xml.attributes().value(QLatin1String("idref")).toString().trimmed();
            if (!idref.isEmpty()) {
                pkg.spineIdRefs.append(idref);
            }
        }
    }

    if (pkg.coverHref.isEmpty() && !pkg.coverId.isEmpty() && pkg.manifest.contains(pkg.coverId)) {
        pkg.coverHref = pkg.manifest.value(pkg.coverId).href;
    }
    if (pkg.ncxHref.isEmpty() && !pkg.ncxId.isEmpty() && pkg.manifest.contains(pkg.ncxId)) {
        pkg.ncxHref = pkg.manifest.value(pkg.ncxId).href;
    }

    return pkg;
}

QVector<RawTocItem> parseNcxToc(const QByteArray &data) {
    QVector<RawTocItem> items;
    QXmlStreamReader xml(data);
    int navPointDepth = 0;

    QString pendingTitle;
    QString pendingHref;
    int pendingLevel = 0;
    bool inNavLabel = false;

    auto flushPending = [&]() {
        if (!pendingTitle.isEmpty() && !pendingHref.isEmpty()) {
            items.append(RawTocItem{pendingTitle, pendingHref, std::max(0, pendingLevel - 1)});
        }
        pendingTitle.clear();
        pendingHref.clear();
    };

    while (!xml.atEnd()) {
        xml.readNext();
        if (xml.isStartElement()) {
            const QString local = xml.name().toString().toLower();
            if (local == QLatin1String("navpoint")) {
                flushPending();
                ++navPointDepth;
                pendingLevel = navPointDepth;
            } else if (local == QLatin1String("navlabel")) {
                inNavLabel = true;
            } else if (local == QLatin1String("text") && inNavLabel) {
                const QString t = xml.readElementText(QXmlStreamReader::IncludeChildElements).trimmed();
                if (!t.isEmpty() && pendingTitle.isEmpty()) {
                    pendingTitle = t;
                }
            } else if (local == QLatin1String("content")) {
                const QString src = xml.attributes().value(QLatin1String("src")).toString().trimmed();
                if (!src.isEmpty() && pendingHref.isEmpty()) {
                    pendingHref = src;
                }
                flushPending();
            }
        } else if (xml.isEndElement()) {
            const QString local = xml.name().toString().toLower();
            if (local == QLatin1String("navlabel")) {
                inNavLabel = false;
            } else if (local == QLatin1String("navpoint")) {
                flushPending();
                navPointDepth = std::max(0, navPointDepth - 1);
            }
        }
    }
    return items;
}

QVector<RawTocItem> parseNavToc(const QByteArray &data) {
    QVector<RawTocItem> items;
    const QString html = QString::fromUtf8(data);

    // Prefer the <nav ... toc ...> section if present
    QString target = html;
    static const QRegularExpression navTocRe(
        QStringLiteral("<nav[^>]*toc[^>]*>([\\s\\S]*?)</nav>"),
        QRegularExpression::CaseInsensitiveOption);
    const QRegularExpressionMatch navMatch = navTocRe.match(html);
    if (navMatch.hasMatch()) {
        target = navMatch.captured(1);
    }

    static const QRegularExpression linkRe(
        QStringLiteral("<a[^>]*href\\s*=\\s*[\"']([^\"']+)[\"'][^>]*>([\\s\\S]*?)</a>"),
        QRegularExpression::CaseInsensitiveOption);
    QRegularExpressionMatchIterator it = linkRe.globalMatch(target);
    while (it.hasNext()) {
        const QRegularExpressionMatch m = it.next();
        const QString href = m.captured(1).trimmed();
        const QString title = stripHtmlToPlain(m.captured(2)).simplified();
        if (!href.isEmpty() && !title.isEmpty()) {
            items.append(RawTocItem{title, href, 0});
        }
    }
    return items;
}

QString markdownToHtml(const QString &markdown) {
    const QByteArray utf8 = markdown.toUtf8();
    QByteArray htmlOut;
    htmlOut.reserve(utf8.size() * 2 + 64);

    auto callback = [](const MD_CHAR *text, MD_SIZE size, void *userdata) {
        auto *out = static_cast<QByteArray *>(userdata);
        out->append(text, static_cast<qsizetype>(size));
    };

    const unsigned parserFlags = MD_DIALECT_GITHUB | MD_FLAG_NOHTMLBLOCKS | MD_FLAG_NOHTMLSPANS;
    md_html(utf8.constData(), static_cast<MD_SIZE>(utf8.size()), callback, &htmlOut, parserFlags, 0);
    return QString::fromUtf8(htmlOut);
}

QString plainTextToRichHtml(const QString &text) {
    QString normalized = text;
    normalized.replace(QStringLiteral("\r\n"), QStringLiteral("\n"));
    normalized.replace(QLatin1Char('\r'), QLatin1Char('\n'));

    static const QRegularExpression paraSplitRe(QStringLiteral("\\n\\s*\\n+"));
    const QStringList paragraphs = normalized.split(paraSplitRe, Qt::SkipEmptyParts);

    QString html;
    for (const QString &p : paragraphs) {
        const QString trimmed = p.trimmed();
        if (trimmed.isEmpty()) {
            continue;
        }
        QString escaped = trimmed.toHtmlEscaped();
        escaped.replace(QLatin1Char('\n'), QStringLiteral("<br/>"));
        html.append(QStringLiteral("<p>"));
        html.append(escaped);
        html.append(QStringLiteral("</p>\n"));
    }
    return html;
}

ParsedBook parseMarkdownBook(const QString &filePath) {
    ParsedBook result;
    result.format = QStringLiteral("md");

    QFile file(filePath);
    if (!file.open(QIODevice::ReadOnly)) {
        result.error = QStringLiteral("Could not open Markdown file: %1").arg(filePath);
        return result;
    }
    if (file.size() > EpubParser::kMaxEntryBytes) {
        result.error = QStringLiteral("Markdown file exceeds 32MB limit.");
        return result;
    }

    QString content = QString::fromUtf8(file.readAll());
    content.replace(QStringLiteral("\r\n"), QStringLiteral("\n"));
    content.replace(QLatin1Char('\r'), QLatin1Char('\n'));

    const QFileInfo fi(filePath);
    result.title = fi.completeBaseName().isEmpty() ? QStringLiteral("Untitled") : fi.completeBaseName();
    result.author = QStringLiteral("Markdown Document");

    const QStringList lines = content.split(QLatin1Char('\n'));
    static const QRegularExpression h1Re(QStringLiteral("^#\\s+(.+)$"));
    static const QRegularExpression h2Re(QStringLiteral("^##\\s+(.+)$"));

    // Determine whether to split on H1 or H2
    int h1Count = 0;
    int h2Count = 0;
    bool inFence = false;
    for (const QString &line : lines) {
        const QString trimmed = line.trimmed();
        if (trimmed.startsWith(QStringLiteral("```")) || trimmed.startsWith(QStringLiteral("~~~"))) {
            inFence = !inFence;
            continue;
        }
        if (inFence) {
            continue;
        }
        if (h1Re.match(line).hasMatch()) {
            ++h1Count;
        } else if (h2Re.match(line).hasMatch()) {
            ++h2Count;
        }
    }

    const QRegularExpression *splitRe = nullptr;
    if (h1Count >= 2) {
        splitRe = &h1Re;
    } else if (h1Count == 0 && h2Count >= 2) {
        splitRe = &h2Re;
    } else if (h1Count == 1 && h2Count >= 2) {
        // First H1 is book title; split chapters on H2
        splitRe = &h2Re;
    }

    // Extract book title from first H1 if present
    inFence = false;
    for (const QString &line : lines) {
        const QString trimmed = line.trimmed();
        if (trimmed.startsWith(QStringLiteral("```")) || trimmed.startsWith(QStringLiteral("~~~"))) {
            inFence = !inFence;
            continue;
        }
        if (inFence) {
            continue;
        }
        const QRegularExpressionMatch m = h1Re.match(line);
        if (m.hasMatch()) {
            const QString heading = m.captured(1).trimmed();
            if (!heading.isEmpty()) {
                result.title = heading;
            }
            break;
        }
    }

    if (!splitRe) {
        BookChapter ch;
        ch.title = result.title;
        ch.html = markdownToHtml(content);
        ch.plainText = stripHtmlToPlain(ch.html);
        if (ch.plainText.isEmpty()) {
            ch.plainText = content.trimmed();
        }
        result.chapters.append(ch);
    } else {
        QString currentTitle;
        QStringList currentLines;
        inFence = false;

        auto flushSection = [&]() {
            const QString sectionMd = currentLines.join(QLatin1Char('\n')).trimmed();
            if (sectionMd.isEmpty()) {
                return;
            }
            BookChapter ch;
            ch.title = currentTitle.isEmpty()
                           ? (result.chapters.isEmpty() ? result.title : QStringLiteral("Section %1").arg(result.chapters.size() + 1))
                           : currentTitle;
            ch.html = markdownToHtml(sectionMd);
            ch.plainText = stripHtmlToPlain(ch.html);
            if (ch.plainText.isEmpty()) {
                ch.plainText = sectionMd;
            }
            result.chapters.append(ch);
            currentLines.clear();
        };

        for (const QString &line : lines) {
            const QString trimmed = line.trimmed();
            if (trimmed.startsWith(QStringLiteral("```")) || trimmed.startsWith(QStringLiteral("~~~"))) {
                inFence = !inFence;
                currentLines.append(line);
                continue;
            }
            if (!inFence) {
                const QRegularExpressionMatch m = splitRe->match(line);
                if (m.hasMatch()) {
                    flushSection();
                    currentTitle = m.captured(1).trimmed();
                    currentLines.append(line);
                    continue;
                }
            }
            currentLines.append(line);
        }
        flushSection();
    }

    if (result.chapters.isEmpty()) {
        BookChapter ch;
        ch.title = result.title;
        ch.html = QStringLiteral("<p></p>");
        result.chapters.append(ch);
    }

    for (int i = 0; i < result.chapters.size(); ++i) {
        result.toc.append(TocEntry{result.chapters[i].title, i, 0});
    }
    result.ok = true;
    return result;
}

ParsedBook parsePlainTextBook(const QString &filePath) {
    ParsedBook result;
    result.format = QStringLiteral("txt");

    QFile file(filePath);
    if (!file.open(QIODevice::ReadOnly)) {
        result.error = QStringLiteral("Could not open text file: %1").arg(filePath);
        return result;
    }
    if (file.size() > EpubParser::kMaxEntryBytes) {
        result.error = QStringLiteral("Text file exceeds 32MB limit.");
        return result;
    }

    QString content = QString::fromUtf8(file.readAll());
    content.replace(QStringLiteral("\r\n"), QStringLiteral("\n"));
    content.replace(QLatin1Char('\r'), QLatin1Char('\n'));

    const QFileInfo fi(filePath);
    result.title = fi.completeBaseName().isEmpty() ? QStringLiteral("Untitled") : fi.completeBaseName();
    result.author = QStringLiteral("Text Document");

    // Detect chapter boundaries like "Chapter 1", "CHAPTER I", "PART 2", etc.
    static const QRegularExpression chapterRe(
        QStringLiteral("^\\s*((?:CHAPTER|PART|BOOK|SECTION)\\s+[0-9IVXLCDM]+(?:\\s*[:.\\-\u2014].*)?)\\s*$"),
        QRegularExpression::CaseInsensitiveOption);

    const QStringList lines = content.split(QLatin1Char('\n'));
    QVector<int> chapterLineIndices;
    QStringList chapterTitles;
    for (int i = 0; i < lines.size(); ++i) {
        const QRegularExpressionMatch m = chapterRe.match(lines[i]);
        if (m.hasMatch()) {
            const bool prevBlank = (i == 0) || lines[i - 1].trimmed().isEmpty();
            if (prevBlank) {
                chapterLineIndices.append(i);
                chapterTitles.append(m.captured(1).trimmed());
            }
        }
    }

    if (chapterLineIndices.size() >= 2) {
        // Optional front matter before first chapter
        if (chapterLineIndices.first() > 0) {
            const QString preface = lines.mid(0, chapterLineIndices.first()).join(QLatin1Char('\n')).trimmed();
            if (!preface.isEmpty()) {
                BookChapter ch;
                ch.title = QStringLiteral("Introduction");
                ch.html = QStringLiteral("<h2>Introduction</h2>\n") + plainTextToRichHtml(preface);
                ch.plainText = preface;
                result.chapters.append(ch);
            }
        }

        for (int c = 0; c < chapterLineIndices.size(); ++c) {
            const int startLine = chapterLineIndices[c];
            const int endLine = (c + 1 < chapterLineIndices.size()) ? chapterLineIndices[c + 1] : lines.size();
            const QString heading = chapterTitles[c];
            const QString body = lines.mid(startLine + 1, endLine - startLine - 1).join(QLatin1Char('\n')).trimmed();

            BookChapter ch;
            ch.title = heading;
            ch.html = QStringLiteral("<h2>") + heading.toHtmlEscaped() + QStringLiteral("</h2>\n") + plainTextToRichHtml(body);
            ch.plainText = body.isEmpty() ? heading : (heading + QStringLiteral("\n\n") + body);
            result.chapters.append(ch);
        }
    } else {
        BookChapter ch;
        ch.title = result.title;
        ch.html = plainTextToRichHtml(content);
        ch.plainText = content.trimmed();
        result.chapters.append(ch);
    }

    for (int i = 0; i < result.chapters.size(); ++i) {
        result.toc.append(TocEntry{result.chapters[i].title, i, 0});
    }
    result.ok = true;
    return result;
}

QByteArray extractCoverBytes(zip_t *archive,
                             const ArchiveIndex &index,
                             const OpfPackage &opf,
                             const QString &opfDir) {
    QByteArray data;
    QString err;

    if (!opf.coverHref.isEmpty()) {
        const QString resolved = EpubParser::resolveArchivePath(opfDir, opf.coverHref);
        if (!resolved.isEmpty() && readEntryBytes(archive, index, resolved, data, err) && !data.isEmpty()) {
            return data;
        }
    }

    for (auto it = opf.manifest.constBegin(); it != opf.manifest.constEnd(); ++it) {
        const ManifestItem &item = it.value();
        if (item.mediaType.startsWith(QLatin1String("image/"), Qt::CaseInsensitive) &&
            (item.id.contains(QLatin1String("cover"), Qt::CaseInsensitive) ||
             item.href.contains(QLatin1String("cover"), Qt::CaseInsensitive))) {
            const QString resolved = EpubParser::resolveArchivePath(opfDir, item.href);
            if (!resolved.isEmpty() && readEntryBytes(archive, index, resolved, data, err) && !data.isEmpty()) {
                return data;
            }
        }
    }
    return QByteArray();
}

} // namespace

bool EpubParser::isSafeArchivePath(const QString &entryPath) {
    if (entryPath.isEmpty() || entryPath.contains(QChar(0))) {
        return false;
    }
    const QString decoded = QUrl::fromPercentEncoding(entryPath.toUtf8());
    if (decoded.isEmpty() || decoded.contains(QChar(0))) {
        return false;
    }

    auto checkRaw = [](const QString &raw) -> bool {
        if (raw.startsWith(QLatin1Char('/')) || raw.startsWith(QLatin1Char('\\'))) {
            return false;
        }
        // Reject Windows drive letters like "C:/..." or "C:\..."
        if (raw.size() >= 2 && raw[0].isLetter() && raw[1] == QLatin1Char(':')) {
            return false;
        }
        QString normalized = raw;
        normalized.replace(QLatin1Char('\\'), QLatin1Char('/'));
        const QStringList parts = normalized.split(QLatin1Char('/'), Qt::SkipEmptyParts);
        for (const QString &part : parts) {
            if (part == QLatin1String("..")) {
                return false;
            }
        }
        return true;
    };

    return checkRaw(entryPath) && checkRaw(decoded);
}

QString EpubParser::resolveArchivePath(const QString &baseDir, const QString &relativeHref) {
    const QString noFrag = relativeHref.section(QLatin1Char('#'), 0, 0).trimmed();
    if (noFrag.isEmpty() || noFrag.contains(QChar(0))) {
        return QString();
    }
    QString decoded = QUrl::fromPercentEncoding(noFrag.toUtf8()).trimmed();
    if (decoded.isEmpty() || decoded.contains(QChar(0))) {
        return QString();
    }
    decoded.replace(QLatin1Char('\\'), QLatin1Char('/'));
    if (decoded.startsWith(QLatin1Char('/'))) {
        return QString();
    }
    if (decoded.size() >= 2 && decoded[0].isLetter() && decoded[1] == QLatin1Char(':')) {
        return QString();
    }

    QStringList stack;
    if (!baseDir.isEmpty()) {
        QString baseNorm = baseDir;
        baseNorm.replace(QLatin1Char('\\'), QLatin1Char('/'));
        for (const QString &part : baseNorm.split(QLatin1Char('/'), Qt::SkipEmptyParts)) {
            if (part == QLatin1String("..")) {
                return QString();
            }
            if (part != QLatin1String(".")) {
                stack.append(part);
            }
        }
    }

    for (const QString &part : decoded.split(QLatin1Char('/'), Qt::SkipEmptyParts)) {
        if (part == QLatin1String(".")) {
            continue;
        }
        if (part == QLatin1String("..")) {
            if (stack.isEmpty()) {
                return QString(); // Attempted escape above archive root
            }
            stack.removeLast();
        } else {
            stack.append(part);
        }
    }

    if (stack.isEmpty()) {
        return QString();
    }
    const QString joined = stack.join(QLatin1Char('/'));
    return isSafeArchivePath(joined) ? joined : QString();
}

QString EpubParser::saveCoverToCache(const QByteArray &imageData,
                                     const QString &coverCacheDir,
                                     const QString &bookId) {
    if (imageData.isEmpty() || coverCacheDir.isEmpty() || bookId.isEmpty()) {
        return QString();
    }
    QImage img = QImage::fromData(imageData);
    if (img.isNull()) {
        return QString();
    }

    constexpr int kMaxDim = 520;
    if (img.width() > kMaxDim || img.height() > kMaxDim) {
        img = img.scaled(kMaxDim, kMaxDim, Qt::KeepAspectRatio, Qt::SmoothTransformation);
    }

    QDir dir(coverCacheDir);
    if (!dir.exists() && !dir.mkpath(QStringLiteral("."))) {
        return QString();
    }

    QString safeId = bookId;
    static const QRegularExpression unsafeChars(QStringLiteral("[^A-Za-z0-9_\\-]"));
    safeId.replace(unsafeChars, QStringLiteral("_"));

    const QString outPath = dir.filePath(safeId + QStringLiteral(".png"));
    QSaveFile saveFile(outPath);
    saveFile.setDirectWriteFallback(false);
    if (!saveFile.open(QIODevice::WriteOnly)) {
        return QString();
    }
    if (!img.save(&saveFile, "PNG")) {
        saveFile.cancelWriting();
        return QString();
    }
    if (!saveFile.commit()) {
        return QString();
    }
    return outPath;
}

void EpubParser::extractChapterContent(const QString &rawXhtml,
                                       QString &outTitle,
                                       QString &outRichHtml,
                                       QString &outPlainText) {
    outTitle.clear();
    outRichHtml.clear();
    outPlainText.clear();

    QString working = rawXhtml;

    // Extract <body> if present
    static const QRegularExpression bodyRe(
        QStringLiteral("<body[^>]*>([\\s\\S]*?)</body>"),
        QRegularExpression::CaseInsensitiveOption);
    const QRegularExpressionMatch bodyMatch = bodyRe.match(working);
    if (bodyMatch.hasMatch()) {
        working = bodyMatch.captured(1);
    }

    // Strip non-content blocks
    static const QRegularExpression stripScriptRe(QStringLiteral("<script[^>]*>[\\s\\S]*?</script>"), QRegularExpression::CaseInsensitiveOption);
    static const QRegularExpression stripStyleRe(QStringLiteral("<style[^>]*>[\\s\\S]*?</style>"), QRegularExpression::CaseInsensitiveOption);
    static const QRegularExpression stripHeadRe(QStringLiteral("<head[^>]*>[\\s\\S]*?</head>"), QRegularExpression::CaseInsensitiveOption);
    static const QRegularExpression stripNavRe(QStringLiteral("<nav[^>]*>[\\s\\S]*?</nav>"), QRegularExpression::CaseInsensitiveOption);
    static const QRegularExpression stripSvgRe(QStringLiteral("<svg[^>]*>[\\s\\S]*?</svg>"), QRegularExpression::CaseInsensitiveOption);

    working.remove(stripScriptRe);
    working.remove(stripStyleRe);
    working.remove(stripHeadRe);
    working.remove(stripNavRe);
    working.remove(stripSvgRe);

    static const QRegularExpression blockRe(
        QStringLiteral("<(h1|h2|h3|h4|p|blockquote|li|div|pre)(?:\\s[^>]*)?>([\\s\\S]*?)</\\1>|<hr\\s*/?>"),
        QRegularExpression::CaseInsensitiveOption);
    static const QRegularExpression nestedBlockRe(
        QStringLiteral("<(p|h1|h2|h3|h4|div|blockquote|pre)\\b"),
        QRegularExpression::CaseInsensitiveOption);

    QStringList plainBlocks;
    QRegularExpressionMatchIterator it = blockRe.globalMatch(working);
    while (it.hasNext()) {
        const QRegularExpressionMatch m = it.next();
        const QString full = m.captured(0);
        if (full.startsWith(QLatin1String("<hr"), Qt::CaseInsensitive)) {
            outRichHtml.append(QStringLiteral("<hr/>\n"));
            continue;
        }

        const QString tag = m.captured(1).toLower();
        const QString inner = m.captured(2);

        if (tag == QLatin1String("div") && nestedBlockRe.match(inner).hasMatch()) {
            continue;
        }

        const QVector<InlineSpan> spans = parseInlineSpans(inner);
        const QString plain = spansToPlain(spans).trimmed();
        if (plain.isEmpty()) {
            continue;
        }
        const QString richInner = spansToRichHtml(spans);

        if (tag == QLatin1String("h1")) {
            if (outTitle.isEmpty()) {
                outTitle = plain;
            }
            outRichHtml.append(QStringLiteral("<h1>") + richInner + QStringLiteral("</h1>\n"));
            plainBlocks.append(plain);
        } else if (tag == QLatin1String("h2")) {
            if (outTitle.isEmpty()) {
                outTitle = plain;
            }
            outRichHtml.append(QStringLiteral("<h2>") + richInner + QStringLiteral("</h2>\n"));
            plainBlocks.append(plain);
        } else if (tag == QLatin1String("h3") || tag == QLatin1String("h4")) {
            if (outTitle.isEmpty()) {
                outTitle = plain;
            }
            outRichHtml.append(QStringLiteral("<h3>") + richInner + QStringLiteral("</h3>\n"));
            plainBlocks.append(plain);
        } else if (tag == QLatin1String("blockquote")) {
            outRichHtml.append(QStringLiteral("<blockquote><p><em>") + richInner + QStringLiteral("</em></p></blockquote>\n"));
            plainBlocks.append(plain);
        } else if (tag == QLatin1String("li")) {
            outRichHtml.append(QStringLiteral("<p>&bull; ") + richInner + QStringLiteral("</p>\n"));
            plainBlocks.append(QStringLiteral("\u2022 ") + plain);
        } else if (tag == QLatin1String("pre")) {
            outRichHtml.append(QStringLiteral("<pre>") + plain.toHtmlEscaped() + QStringLiteral("</pre>\n"));
            plainBlocks.append(plain);
        } else {
            outRichHtml.append(QStringLiteral("<p>") + richInner + QStringLiteral("</p>\n"));
            plainBlocks.append(plain);
        }
    }

    // Fallback when XHTML uses custom tags without standard p/h/div wrappers
    if (plainBlocks.isEmpty()) {
        const QString fallbackPlain = stripHtmlToPlain(working);
        if (!fallbackPlain.isEmpty()) {
            outRichHtml = plainTextToRichHtml(fallbackPlain);
            plainBlocks.append(fallbackPlain);
        }
    }

    outPlainText = plainBlocks.join(QStringLiteral("\n\n"));
}

BookMetadata EpubParser::parseMetadata(const QString &filePath,
                                       const QString &coverCacheDir,
                                       const QString &bookId) {
    BookMetadata meta;
    const QFileInfo fi(filePath);
    if (!fi.exists() || !fi.isFile()) {
        meta.error = QStringLiteral("File does not exist: %1").arg(filePath);
        return meta;
    }

    const QString ext = fi.suffix().toLower();
    if (ext == QLatin1String("txt") || ext == QLatin1String("md")) {
        const ParsedBook parsed = (ext == QLatin1String("md"))
                                      ? parseMarkdownBook(filePath)
                                      : parsePlainTextBook(filePath);
        meta.ok = parsed.ok;
        meta.error = parsed.error;
        meta.title = parsed.title;
        meta.author = parsed.author;
        meta.format = parsed.format;
        meta.chapterCount = std::max<int>(1, static_cast<int>(parsed.chapters.size()));
        return meta;
    }

    meta.format = QStringLiteral("epub");
    int zipErr = 0;
    UniqueZip archive(zip_open(filePath.toUtf8().constData(), ZIP_RDONLY, &zipErr));
    if (!archive) {
        meta.error = QStringLiteral("Could not open EPUB archive (libzip error %1).").arg(zipErr);
        return meta;
    }

    ArchiveIndex index;
    if (!buildValidatedArchiveIndex(archive.get(), index, meta.error)) {
        return meta;
    }

    // Locate OPF via META-INF/container.xml or fallback to first .opf entry
    QString opfPath;
    QByteArray containerBytes;
    QString tmpErr;
    if (readEntryBytes(archive.get(), index, QStringLiteral("META-INF/container.xml"), containerBytes, tmpErr)) {
        const QString rawOpf = parseContainerXml(containerBytes);
        if (!rawOpf.isEmpty()) {
            const QString safeOpf = resolveArchivePath(QString(), rawOpf);
            if (!safeOpf.isEmpty()) {
                opfPath = findEntryInIndex(index, safeOpf);
            }
        }
    }
    if (opfPath.isEmpty()) {
        for (const QString &entry : index.orderedPaths) {
            if (entry.endsWith(QLatin1String(".opf"), Qt::CaseInsensitive)) {
                opfPath = entry;
                break;
            }
        }
    }
    if (opfPath.isEmpty()) {
        meta.error = QStringLiteral("No OPF package document found inside EPUB.");
        return meta;
    }

    QByteArray opfBytes;
    if (!readEntryBytes(archive.get(), index, opfPath, opfBytes, meta.error)) {
        return meta;
    }

    const OpfPackage opf = parseOpfXml(opfBytes);
    const QString opfDir = opfPath.contains(QLatin1Char('/'))
                               ? opfPath.left(opfPath.lastIndexOf(QLatin1Char('/')))
                               : QString();

    meta.title = opf.title.isEmpty() ? fi.completeBaseName() : opf.title;
    meta.author = opf.author.isEmpty() ? QStringLiteral("Unknown Author") : opf.author;
    meta.chapterCount = std::max<int>(1, static_cast<int>(opf.spineIdRefs.size()));
    meta.coverImageData = extractCoverBytes(archive.get(), index, opf, opfDir);
    if (!meta.coverImageData.isEmpty() && !coverCacheDir.isEmpty() && !bookId.isEmpty()) {
        meta.coverPath = saveCoverToCache(meta.coverImageData, coverCacheDir, bookId);
    }
    meta.ok = true;
    return meta;
}

ParsedBook EpubParser::parseBook(const QString &filePath,
                                 const QString &coverCacheDir,
                                 const QString &bookId) {
    ParsedBook result;
    const QFileInfo fi(filePath);
    if (!fi.exists() || !fi.isFile()) {
        result.error = QStringLiteral("File does not exist: %1").arg(filePath);
        return result;
    }

    const QString ext = fi.suffix().toLower();
    if (ext == QLatin1String("md")) {
        return parseMarkdownBook(filePath);
    }
    if (ext == QLatin1String("txt")) {
        return parsePlainTextBook(filePath);
    }

    result.format = QStringLiteral("epub");
    int zipErr = 0;
    UniqueZip archive(zip_open(filePath.toUtf8().constData(), ZIP_RDONLY, &zipErr));
    if (!archive) {
        result.error = QStringLiteral("Could not open EPUB archive (libzip error %1).").arg(zipErr);
        return result;
    }

    ArchiveIndex index;
    if (!buildValidatedArchiveIndex(archive.get(), index, result.error)) {
        return result;
    }

    // 1. Locate OPF
    QString opfPath;
    QByteArray containerBytes;
    QString tmpErr;
    if (readEntryBytes(archive.get(), index, QStringLiteral("META-INF/container.xml"), containerBytes, tmpErr)) {
        const QString rawOpf = parseContainerXml(containerBytes);
        if (!rawOpf.isEmpty()) {
            const QString safeOpf = resolveArchivePath(QString(), rawOpf);
            if (!safeOpf.isEmpty()) {
                opfPath = findEntryInIndex(index, safeOpf);
            }
        }
    }
    if (opfPath.isEmpty()) {
        for (const QString &entry : index.orderedPaths) {
            if (entry.endsWith(QLatin1String(".opf"), Qt::CaseInsensitive)) {
                opfPath = entry;
                break;
            }
        }
    }
    if (opfPath.isEmpty()) {
        result.error = QStringLiteral("No OPF package document found inside EPUB.");
        return result;
    }

    QByteArray opfBytes;
    if (!readEntryBytes(archive.get(), index, opfPath, opfBytes, result.error)) {
        return result;
    }

    const OpfPackage opf = parseOpfXml(opfBytes);
    const QString opfDir = opfPath.contains(QLatin1Char('/'))
                               ? opfPath.left(opfPath.lastIndexOf(QLatin1Char('/')))
                               : QString();

    result.title = opf.title.isEmpty() ? fi.completeBaseName() : opf.title;
    result.author = opf.author.isEmpty() ? QStringLiteral("Unknown Author") : opf.author;

    // 2. Cover image
    result.coverImageData = extractCoverBytes(archive.get(), index, opf, opfDir);
    if (!result.coverImageData.isEmpty() && !coverCacheDir.isEmpty() && !bookId.isEmpty()) {
        result.coverPath = saveCoverToCache(result.coverImageData, coverCacheDir, bookId);
    }

    // 3. Parse NCX / EPUB 3 NAV TOC
    QVector<RawTocItem> rawToc;
    QString tocBaseDir = opfDir;
    if (!opf.ncxHref.isEmpty()) {
        const QString ncxPath = resolveArchivePath(opfDir, opf.ncxHref);
        QByteArray ncxBytes;
        if (!ncxPath.isEmpty() && readEntryBytes(archive.get(), index, ncxPath, ncxBytes, tmpErr)) {
            rawToc = parseNcxToc(ncxBytes);
            tocBaseDir = ncxPath.contains(QLatin1Char('/'))
                             ? ncxPath.left(ncxPath.lastIndexOf(QLatin1Char('/')))
                             : QString();
        }
    }
    if (rawToc.isEmpty() && !opf.navHref.isEmpty()) {
        const QString navPath = resolveArchivePath(opfDir, opf.navHref);
        QByteArray navBytes;
        if (!navPath.isEmpty() && readEntryBytes(archive.get(), index, navPath, navBytes, tmpErr)) {
            rawToc = parseNavToc(navBytes);
            tocBaseDir = navPath.contains(QLatin1Char('/'))
                             ? navPath.left(navPath.lastIndexOf(QLatin1Char('/')))
                             : QString();
        }
    }

    QHash<QString, QString> tocTitlesByFullPath;
    QHash<QString, QString> tocTitlesByBasename;
    for (const RawTocItem &item : rawToc) {
        const QString resolved = resolveArchivePath(tocBaseDir, item.href);
        if (!resolved.isEmpty() && !tocTitlesByFullPath.contains(resolved.toLower())) {
            tocTitlesByFullPath.insert(resolved.toLower(), item.title);
        }
        const QString base = QFileInfo(normalizeHref(item.href)).fileName().toLower();
        if (!base.isEmpty() && !tocTitlesByBasename.contains(base)) {
            tocTitlesByBasename.insert(base, item.title);
        }
    }

    // 4. Parse spine chapters
    QHash<QString, int> chapterIndexByFullPath;
    QHash<QString, int> chapterIndexByBasename;

    for (const QString &idref : opf.spineIdRefs) {
        if (!opf.manifest.contains(idref)) {
            continue;
        }
        const ManifestItem &item = opf.manifest.value(idref);
        const QString lowerMedia = item.mediaType.toLower();
        if (!lowerMedia.contains(QLatin1String("html")) && !lowerMedia.contains(QLatin1String("xml"))) {
            continue;
        }

        const QString resolvedEntry = resolveArchivePath(opfDir, item.href);
        if (resolvedEntry.isEmpty()) {
            continue;
        }
        QByteArray chapterBytes;
        if (!readEntryBytes(archive.get(), index, resolvedEntry, chapterBytes, tmpErr)) {
            continue;
        }

        const QString rawHtml = QString::fromUtf8(chapterBytes);
        QString extractedTitle;
        QString richHtml;
        QString plainText;
        extractChapterContent(rawHtml, extractedTitle, richHtml, plainText);
        if (plainText.isEmpty() && richHtml.isEmpty()) {
            continue;
        }

        const QString lowerFull = resolvedEntry.toLower();
        const QString lowerBase = QFileInfo(resolvedEntry).fileName().toLower();
        QString chapterTitle = tocTitlesByFullPath.value(lowerFull);
        if (chapterTitle.isEmpty()) {
            chapterTitle = tocTitlesByBasename.value(lowerBase);
        }
        if (chapterTitle.isEmpty()) {
            chapterTitle = extractedTitle;
        }
        if (chapterTitle.isEmpty()) {
            chapterTitle = QStringLiteral("Chapter %1").arg(result.chapters.size() + 1);
        }

        const int chIdx = static_cast<int>(result.chapters.size());
        chapterIndexByFullPath.insert(lowerFull, chIdx);
        if (!chapterIndexByBasename.contains(lowerBase)) {
            chapterIndexByBasename.insert(lowerBase, chIdx);
        }

        BookChapter ch;
        ch.title = chapterTitle;
        ch.html = richHtml;
        ch.plainText = plainText;
        ch.href = resolvedEntry;
        result.chapters.append(ch);
    }

    if (result.chapters.isEmpty()) {
        BookChapter fallback;
        fallback.title = result.title;
        fallback.plainText = QStringLiteral("This book did not contain readable XHTML text chapters (it may be DRM-protected or image-only).");
        fallback.html = QStringLiteral("<p>") + fallback.plainText.toHtmlEscaped() + QStringLiteral("</p>");
        result.chapters.append(fallback);
    }

    // 5. Build structured TOC mapped to chapter indices
    if (!rawToc.isEmpty()) {
        for (const RawTocItem &item : rawToc) {
            const QString resolved = resolveArchivePath(tocBaseDir, item.href);
            int targetIdx = -1;
            if (!resolved.isEmpty() && chapterIndexByFullPath.contains(resolved.toLower())) {
                targetIdx = chapterIndexByFullPath.value(resolved.toLower());
            } else {
                const QString base = QFileInfo(normalizeHref(item.href)).fileName().toLower();
                if (chapterIndexByBasename.contains(base)) {
                    targetIdx = chapterIndexByBasename.value(base);
                }
            }
            if (targetIdx >= 0) {
                result.toc.append(TocEntry{item.title, targetIdx, item.level});
            }
        }
    }
    if (result.toc.isEmpty()) {
        for (int i = 0; i < result.chapters.size(); ++i) {
            result.toc.append(TocEntry{result.chapters[i].title, i, 0});
        }
    }

    result.ok = true;
    return result;
}
