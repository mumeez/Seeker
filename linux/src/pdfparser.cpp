#include "pdfparser.h"

#include <poppler-qt6.h>

#include <QDir>
#include <QFileInfo>
#include <QMutexLocker>
#include <QRegularExpression>
#include <QSaveFile>
#include <QUrl>
#include <QUrlQuery>

#include <algorithm>
#include <cmath>

namespace {

QMutex &registryMutex() {
    static QMutex mutex;
    return mutex;
}

QHash<QString, QString> &bookPathRegistry() {
    static QHash<QString, QString> registry;
    return registry;
}

QMutex &popplerRenderMutex() {
    static QMutex mutex;
    return mutex;
}

void collectOutlineRecursive(const QVector<Poppler::OutlineItem> &items,
                             int level,
                             int pageCount,
                             QVector<TocEntry> &outToc) {
    for (const Poppler::OutlineItem &item : items) {
        if (item.isNull()) {
            continue;
        }
        const QString title = item.name().trimmed();
        int pageIndex = -1;
        if (const auto dest = item.destination()) {
            const int oneBased = dest->pageNumber();
            if (oneBased >= 1 && pageCount > 0) {
                pageIndex = std::clamp(oneBased - 1, 0, pageCount - 1);
            }
        }
        if (!title.isEmpty() && pageIndex >= 0) {
            outToc.append(TocEntry{title, pageIndex, level});
        }
        if (item.hasChildren()) {
            collectOutlineRecursive(item.children(), level + 1, pageCount, outToc);
        }
    }
}

QString saveThumbnailAtomic(const QImage &img, const QString &coverCacheDir, const QString &bookId) {
    if (img.isNull() || coverCacheDir.isEmpty() || bookId.isEmpty()) {
        return QString();
    }
    QImage scaled = img;
    constexpr int kMaxDim = 520;
    if (scaled.width() > kMaxDim || scaled.height() > kMaxDim) {
        scaled = scaled.scaled(kMaxDim, kMaxDim, Qt::KeepAspectRatio, Qt::SmoothTransformation);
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
    if (!scaled.save(&saveFile, "PNG")) {
        saveFile.cancelWriting();
        return QString();
    }
    if (!saveFile.commit()) {
        return QString();
    }
    return outPath;
}

} // namespace

PdfDocumentInfo PdfParser::parseMetadata(const QString &filePath,
                                         const QString &coverCacheDir,
                                         const QString &bookId) {
    PdfDocumentInfo info;
    const QFileInfo fi(filePath);
    if (!fi.exists() || !fi.isFile()) {
        info.error = QStringLiteral("PDF file does not exist: %1").arg(filePath);
        return info;
    }

    QMutexLocker locker(&popplerRenderMutex());
    std::unique_ptr<Poppler::Document> doc = Poppler::Document::load(filePath);
    if (!doc) {
        info.error = QStringLiteral("Could not load PDF document: %1").arg(filePath);
        return info;
    }
    if (doc->isLocked()) {
        info.error = QStringLiteral("PDF document is password-protected.");
        return info;
    }

    doc->setRenderHint(Poppler::Document::Antialiasing, true);
    doc->setRenderHint(Poppler::Document::TextAntialiasing, true);

    info.pageCount = doc->numPages();
    if (info.pageCount <= 0) {
        info.error = QStringLiteral("PDF document has no pages.");
        return info;
    }

    const QString rawTitle = doc->title().trimmed();
    const QString rawAuthor = doc->author().trimmed();
    info.title = rawTitle.isEmpty() ? fi.completeBaseName() : rawTitle;
    info.author = rawAuthor.isEmpty() ? QStringLiteral("Unknown Author") : rawAuthor;

    collectOutlineRecursive(doc->outline(), 0, info.pageCount, info.toc);
    if (info.toc.isEmpty()) {
        // Generate lightweight page TOC markers (every page for short PDFs, or every 5 pages for long PDFs)
        const int step = (info.pageCount <= 30) ? 1 : (info.pageCount <= 150 ? 5 : 10);
        for (int p = 0; p < info.pageCount; p += step) {
            info.toc.append(TocEntry{QStringLiteral("Page %1").arg(p + 1), p, 0});
        }
    }

    if (!coverCacheDir.isEmpty() && !bookId.isEmpty()) {
        if (std::unique_ptr<Poppler::Page> firstPage = doc->page(0)) {
            const QSizeF ptSize = firstPage->pageSizeF();
            double dpi = 96.0;
            if (ptSize.width() > 0.0 && ptSize.height() > 0.0) {
                const double maxPt = std::max(ptSize.width(), ptSize.height());
                dpi = std::clamp((520.0 / maxPt) * 72.0, 48.0, 144.0);
            }
            const QImage thumb = firstPage->renderToImage(dpi, dpi);
            info.coverPath = saveThumbnailAtomic(thumb, coverCacheDir, bookId);
        }
    }

    info.ok = true;
    return info;
}

QString PdfParser::formatPageTextToHtml(const QString &plainText) {
    QString normalized = plainText;
    normalized.replace(QStringLiteral("\r\n"), QStringLiteral("\n"));
    normalized.replace(QLatin1Char('\r'), QLatin1Char('\n'));

    static const QRegularExpression paraSplitRe(QStringLiteral("\\n\\s*\\n+"));
    const QStringList rawParas = normalized.split(paraSplitRe, Qt::SkipEmptyParts);

    QString html;
    for (const QString &p : rawParas) {
        QString cleaned = p.trimmed();
        if (cleaned.isEmpty()) {
            continue;
        }
        // Reflow single line breaks inside a paragraph cleanly for E-Ink reading
        static const QRegularExpression softWrapRe(QStringLiteral("(?<!-)\\n"));
        cleaned.replace(QStringLiteral("-\n"), QString());
        cleaned.replace(softWrapRe, QStringLiteral(" "));
        static const QRegularExpression multiSpaceRe(QStringLiteral("[ \\t]{2,}"));
        cleaned.replace(multiSpaceRe, QStringLiteral(" "));

        html.append(QStringLiteral("<p>"));
        html.append(cleaned.toHtmlEscaped());
        html.append(QStringLiteral("</p>\n"));
    }

    if (html.isEmpty()) {
        html = QStringLiteral("<p><em>No extractable text on this page.</em></p>");
    }
    return html;
}

PdfPageText PdfParser::extractPageText(const QString &filePath, int pageIndex) {
    PdfPageText out;
    if (filePath.isEmpty() || pageIndex < 0) {
        return out;
    }

    QMutexLocker locker(&popplerRenderMutex());
    std::unique_ptr<Poppler::Document> doc = Poppler::Document::load(filePath);
    if (!doc || doc->isLocked() || pageIndex >= doc->numPages()) {
        return out;
    }

    std::unique_ptr<Poppler::Page> page = doc->page(pageIndex);
    if (!page) {
        return out;
    }

    out.plainText = page->text(QRectF()).trimmed();
    out.html = formatPageTextToHtml(out.plainText);
    return out;
}

QVector<QString> PdfParser::extractAllPageTexts(const QString &filePath) {
    QVector<QString> pages;
    if (filePath.isEmpty()) {
        return pages;
    }

    QMutexLocker locker(&popplerRenderMutex());
    std::unique_ptr<Poppler::Document> doc = Poppler::Document::load(filePath);
    if (!doc || doc->isLocked()) {
        return pages;
    }

    const int n = doc->numPages();
    pages.reserve(n);
    for (int i = 0; i < n; ++i) {
        std::unique_ptr<Poppler::Page> page = doc->page(i);
        pages.append(page ? page->text(QRectF()).trimmed() : QString());
    }
    return pages;
}

QImage PdfParser::renderPage(const QString &filePath, int pageIndex, double dpi) {
    if (filePath.isEmpty() || pageIndex < 0) {
        return QImage();
    }

    const double clampedDpi = std::clamp(dpi, 72.0, 300.0);

    QMutexLocker locker(&popplerRenderMutex());
    std::unique_ptr<Poppler::Document> doc = Poppler::Document::load(filePath);
    if (!doc || doc->isLocked() || pageIndex >= doc->numPages()) {
        return QImage();
    }

    doc->setRenderHint(Poppler::Document::Antialiasing, true);
    doc->setRenderHint(Poppler::Document::TextAntialiasing, true);

    std::unique_ptr<Poppler::Page> page = doc->page(pageIndex);
    if (!page) {
        return QImage();
    }
    return page->renderToImage(clampedDpi, clampedDpi);
}

// MARK: - PdfPageImageProvider

PdfPageImageProvider::PdfPageImageProvider(int maxCacheKb)
    : QQuickImageProvider(QQuickImageProvider::Image),
      m_cache(std::max(1024, maxCacheKb)) {}

void PdfPageImageProvider::registerBook(const QString &bookId, const QString &filePath) {
    if (bookId.isEmpty() || filePath.isEmpty()) {
        return;
    }
    QMutexLocker locker(&registryMutex());
    bookPathRegistry().insert(bookId, filePath);
}

void PdfPageImageProvider::unregisterBook(const QString &bookId) {
    QMutexLocker locker(&registryMutex());
    bookPathRegistry().remove(bookId);
}

QString PdfPageImageProvider::bookFilePath(const QString &bookId) {
    QMutexLocker locker(&registryMutex());
    return bookPathRegistry().value(bookId);
}

void PdfPageImageProvider::clearRegistry() {
    QMutexLocker locker(&registryMutex());
    bookPathRegistry().clear();
}

void PdfPageImageProvider::clearCache() {
    QMutexLocker locker(&m_cacheMutex);
    m_cache.clear();
}

QImage PdfPageImageProvider::requestImage(const QString &id, QSize *size, const QSize &requestedSize) {
    // Parse "<bookId>/<pageIndex>[?dpi=150]"
    QString pathPart = id;
    double explicitDpi = 0.0;

    const qsizetype qIdx = id.indexOf(QLatin1Char('?'));
    if (qIdx >= 0) {
        pathPart = id.left(qIdx);
        const QUrlQuery query(id.mid(qIdx + 1));
        if (query.hasQueryItem(QStringLiteral("dpi"))) {
            bool ok = false;
            const double parsed = query.queryItemValue(QStringLiteral("dpi")).toDouble(&ok);
            if (ok && parsed > 0.0) {
                explicitDpi = std::clamp(parsed, 72.0, 300.0);
            }
        }
    }

    const qsizetype slashIdx = pathPart.lastIndexOf(QLatin1Char('/'));
    if (slashIdx <= 0 || slashIdx + 1 >= pathPart.size()) {
        if (size) {
            *size = QSize();
        }
        return QImage();
    }

    const QString bookId = QUrl::fromPercentEncoding(pathPart.left(slashIdx).toUtf8());
    bool pageOk = false;
    const int pageIndex = pathPart.mid(slashIdx + 1).toInt(&pageOk);
    if (!pageOk || pageIndex < 0) {
        if (size) {
            *size = QSize();
        }
        return QImage();
    }

    const QString filePath = bookFilePath(bookId);
    if (filePath.isEmpty()) {
        if (size) {
            *size = QSize();
        }
        return QImage();
    }

    const int reqW = requestedSize.width() > 0 ? requestedSize.width() : 0;
    const int reqH = requestedSize.height() > 0 ? requestedSize.height() : 0;
    const QString cacheKey = QStringLiteral("%1|%2|%3x%4|%5")
                                 .arg(bookId)
                                 .arg(pageIndex)
                                 .arg(reqW)
                                 .arg(reqH)
                                 .arg(static_cast<int>(std::round(explicitDpi)));

    {
        QMutexLocker locker(&m_cacheMutex);
        if (const QImage *cached = m_cache.object(cacheKey)) {
            if (size) {
                *size = cached->size();
            }
            return *cached;
        }
    }

    double renderDpi = explicitDpi > 0.0 ? explicitDpi : 150.0;
    QImage rendered;
    {
        QMutexLocker locker(&popplerRenderMutex());
        std::unique_ptr<Poppler::Document> doc = Poppler::Document::load(filePath);
        if (!doc || doc->isLocked() || pageIndex >= doc->numPages()) {
            if (size) {
                *size = QSize();
            }
            return QImage();
        }
        doc->setRenderHint(Poppler::Document::Antialiasing, true);
        doc->setRenderHint(Poppler::Document::TextAntialiasing, true);

        std::unique_ptr<Poppler::Page> page = doc->page(pageIndex);
        if (!page) {
            if (size) {
                *size = QSize();
            }
            return QImage();
        }

        if (explicitDpi <= 0.0 && (reqW > 0 || reqH > 0)) {
            const QSizeF ptSize = page->pageSizeF();
            if (ptSize.width() > 0.0 && ptSize.height() > 0.0) {
                double scaleDpi = 150.0;
                if (reqW > 0 && reqH > 0) {
                    const double dpiX = (static_cast<double>(reqW) / ptSize.width()) * 72.0;
                    const double dpiY = (static_cast<double>(reqH) / ptSize.height()) * 72.0;
                    scaleDpi = std::min(dpiX, dpiY);
                } else if (reqW > 0) {
                    scaleDpi = (static_cast<double>(reqW) / ptSize.width()) * 72.0;
                } else {
                    scaleDpi = (static_cast<double>(reqH) / ptSize.height()) * 72.0;
                }
                renderDpi = std::clamp(scaleDpi, 72.0, 300.0);
            }
        }
        rendered = page->renderToImage(renderDpi, renderDpi);
    }

    if (rendered.isNull()) {
        if (size) {
            *size = QSize();
        }
        return QImage();
    }

    if (size) {
        *size = rendered.size();
    }

    const int costKb = std::max<int>(1, static_cast<int>(rendered.sizeInBytes() / 1024));
    {
        QMutexLocker locker(&m_cacheMutex);
        m_cache.insert(cacheKey, new QImage(rendered), costKb);
    }

    return rendered;
}
