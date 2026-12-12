#pragma once

#include <QByteArray>
#include <QString>
#include <QVector>

struct BookChapter {
    QString title;
    QString html;
    QString plainText;
    QString href;
};

struct TocEntry {
    QString title;
    int index = 0;
    int level = 0;
};

struct BookMetadata {
    bool ok = false;
    QString error;
    QString title;
    QString author;
    QString format; // "epub", "pdf", "txt", "md"
    QString coverPath;
    QByteArray coverImageData;
    int chapterCount = 1;
};

struct ParsedBook {
    bool ok = false;
    QString error;
    QString title;
    QString author;
    QString format;
    QString coverPath;
    QByteArray coverImageData;
    QVector<BookChapter> chapters;
    QVector<TocEntry> toc;
};

class EpubParser {
public:
    static constexpr qint64 kMaxEntryBytes = 32LL * 1024LL * 1024LL; // 32 MB zip-bomb cap

    /// Strictly validates an archive path against Zip-Slip (rejects "..", leading "/", "\", drive letters, NUL).
    static bool isSafeArchivePath(const QString &entryPath);

    /// Resolves a relative href against a directory inside the archive, rejecting any escape above root.
    static QString resolveArchivePath(const QString &baseDir, const QString &relativeHref);

    /// Lightweight metadata + cover extraction (does not parse XHTML chapters).
    /// Supports .epub, .txt, and .md files.
    static BookMetadata parseMetadata(const QString &filePath,
                                      const QString &coverCacheDir = QString(),
                                      const QString &bookId = QString());

    /// Full book parse returning metadata, cover, chapters (RichText HTML + plainText), and TOC.
    /// Supports .epub, .txt, and .md files.
    static ParsedBook parseBook(const QString &filePath,
                                const QString &coverCacheDir = QString(),
                                const QString &bookId = QString());

    /// Saves cover image bytes (downsampled to max 520px) atomically into coverCacheDir/<bookId>.png.
    /// Returns saved file path on success, or empty string on failure.
    static QString saveCoverToCache(const QByteArray &imageData,
                                    const QString &coverCacheDir,
                                    const QString &bookId);

    /// Converts XHTML chapter markup to clean Qt Quick Text.RichText HTML and searchable plain text.
    static void extractChapterContent(const QString &rawXhtml,
                                      QString &outTitle,
                                      QString &outRichHtml,
                                      QString &outPlainText);
};
