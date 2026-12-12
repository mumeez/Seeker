#pragma once

#include "epubparser.h"

#include <QCache>
#include <QHash>
#include <QImage>
#include <QMutex>
#include <QQuickImageProvider>
#include <QString>
#include <QVector>

struct PdfDocumentInfo {
    bool ok = false;
    QString error;
    QString title;
    QString author;
    int pageCount = 0;
    QString coverPath;
    QVector<TocEntry> toc;
};

struct PdfPageText {
    QString plainText;
    QString html;
};

class PdfParser {
public:
    /// Parses PDF metadata, outline/TOC, and optionally renders page 0 cover thumbnail to coverCacheDir/<bookId>.png.
    static PdfDocumentInfo parseMetadata(const QString &filePath,
                                         const QString &coverCacheDir = QString(),
                                         const QString &bookId = QString());

    /// Extracts plain text and E-Ink reflow HTML for a single 0-based page index.
    static PdfPageText extractPageText(const QString &filePath, int pageIndex);

    /// Extracts plain text for every page (indexed 0..pageCount-1) for fast full-text search.
    static QVector<QString> extractAllPageTexts(const QString &filePath);

    /// Renders a single 0-based PDF page to a QImage at the given DPI (clamped to [72, 300]).
    static QImage renderPage(const QString &filePath, int pageIndex, double dpi = 150.0);

    /// Formats extracted PDF page text into clean Qt Quick Text.RichText HTML for E-Ink reflow mode.
    static QString formatPageTextToHtml(const QString &plainText);
};

/// Qt Quick image provider registered as "pdfpage" -> image://pdfpage/<bookId>/<pageIndex>
/// Thread-safe, high-DPI on-demand renderer with LRU QImage cache.
class PdfPageImageProvider : public QQuickImageProvider {
public:
    static constexpr const char *kProviderName = "pdfpage";

    explicit PdfPageImageProvider(int maxCacheKb = 65536);
    ~PdfPageImageProvider() override = default;

    QImage requestImage(const QString &id, QSize *size, const QSize &requestedSize) override;

    /// Global thread-safe registry mapping bookId -> local PDF filePath.
    static void registerBook(const QString &bookId, const QString &filePath);
    static void unregisterBook(const QString &bookId);
    static QString bookFilePath(const QString &bookId);
    static void clearRegistry();

    void clearCache();

private:
    QMutex m_cacheMutex;
    QCache<QString, QImage> m_cache; // Cost is image size in KB
};
