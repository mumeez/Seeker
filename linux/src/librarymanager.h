#pragma once

#include "epubparser.h"

#include <QObject>
#include <QString>
#include <QVariantList>
#include <QVariantMap>
#include <QVector>

class LibraryManager : public QObject {
    Q_OBJECT

    Q_PROPERTY(QVariantList books READ books NOTIFY libraryChanged)
    Q_PROPERTY(QVariantMap activeBook READ activeBook NOTIFY activeBookChanged)
    Q_PROPERTY(bool hasActiveBook READ hasActiveBook NOTIFY activeBookChanged)
    Q_PROPERTY(QVariantList activeToc READ activeToc NOTIFY activeBookChanged)

    Q_PROPERTY(int currentChapterIndex READ currentChapterIndex NOTIFY chapterChanged)
    Q_PROPERTY(int chapterCount READ chapterCount NOTIFY activeBookChanged)
    Q_PROPERTY(QString currentChapterTitle READ currentChapterTitle NOTIFY chapterChanged)
    Q_PROPERTY(QString currentChapterHtml READ currentChapterHtml NOTIFY chapterChanged)
    Q_PROPERTY(QString currentChapterPlainText READ currentChapterPlainText NOTIFY chapterChanged)
    Q_PROPERTY(QString nextChapterTitle READ nextChapterTitle NOTIFY chapterChanged)
    Q_PROPERTY(QString nextChapterHtml READ nextChapterHtml NOTIFY chapterChanged)

    Q_PROPERTY(bool activeBookIsPdf READ activeBookIsPdf NOTIFY activeBookChanged)
    Q_PROPERTY(QString activeBookId READ activeBookId NOTIFY activeBookChanged)
    Q_PROPERTY(double scrollFraction READ scrollFraction WRITE setScrollFraction NOTIFY scrollFractionChanged)

    Q_PROPERTY(QVariantList activeBookmarks READ activeBookmarks NOTIFY annotationsChanged)
    Q_PROPERTY(QVariantList activeHighlights READ activeHighlights NOTIFY annotationsChanged)
    Q_PROPERTY(bool currentChapterBookmarked READ currentChapterBookmarked NOTIFY annotationsChanged)
    Q_PROPERTY(QVariantList searchResults READ searchResults NOTIFY searchResultsChanged)

    Q_PROPERTY(bool bookSpreadMode READ bookSpreadMode WRITE setBookSpreadMode NOTIFY bookSpreadModeChanged)
    Q_PROPERTY(QString lastOpenedBookId READ lastOpenedBookId NOTIFY libraryChanged)
    Q_PROPERTY(QString libraryDir READ libraryDir NOTIFY libraryChanged)
    Q_PROPERTY(QString linkedDir READ linkedDir NOTIFY libraryChanged)
    Q_PROPERTY(QString lastError READ lastError NOTIFY lastErrorChanged)

public:
    explicit LibraryManager(const QString &libraryDir = QString(),
                            const QString &linkedDir = QString(),
                            QObject *parent = nullptr);
    ~LibraryManager() override = default;

    QVariantList books() const;
    QVariantMap activeBook() const;
    bool hasActiveBook() const { return !m_activeBookId.isEmpty(); }
    QVariantList activeToc() const;

    int currentChapterIndex() const { return m_currentChapterIndex; }
    int chapterCount() const;
    QString currentChapterTitle() const;
    QString currentChapterHtml() const;
    QString currentChapterPlainText() const;
    QString nextChapterTitle() const;
    QString nextChapterHtml() const;

    bool activeBookIsPdf() const;
    QString activeBookId() const { return m_activeBookId; }
    double scrollFraction() const { return m_scrollFraction; }

    QVariantList activeBookmarks() const;
    QVariantList activeHighlights() const;
    bool currentChapterBookmarked() const;
    QVariantList searchResults() const { return m_searchResults; }

    bool bookSpreadMode() const { return m_bookSpreadMode; }
    QString lastOpenedBookId() const { return m_lastOpenedBookId; }
    QString libraryDir() const { return m_libraryDir; }
    QString linkedDir() const { return m_linkedDir; }
    QString lastError() const { return m_lastError; }

    Q_INVOKABLE void refreshLibrary();
    Q_INVOKABLE void setDirectories(const QString &libraryDir, const QString &linkedDir);
    Q_INVOKABLE QString importFile(const QString &filePath);
    Q_INVOKABLE int importFolder(const QString &folderPath);
    Q_INVOKABLE bool openBook(const QString &bookId);
    Q_INVOKABLE void closeBook();
    Q_INVOKABLE bool removeBook(const QString &bookId);

    Q_INVOKABLE void goToChapter(int index);
    Q_INVOKABLE void nextChapter();
    Q_INVOKABLE void prevChapter();
    Q_INVOKABLE void setScrollFraction(double fraction);
    Q_INVOKABLE void setBookSpreadMode(bool enabled);

    Q_INVOKABLE bool toggleBookmark();
    Q_INVOKABLE QString addHighlight(const QString &quote,
                                     const QString &note = QString(),
                                     const QString &color = QStringLiteral("#F4D06F"));
    Q_INVOKABLE bool removeHighlight(const QString &id);
    Q_INVOKABLE QString exportAnnotationsToMarkdown(const QString &outputPath = QString()) const;
    Q_INVOKABLE QVariantList searchInActiveBook(const QString &query);
    Q_INVOKABLE void clearSearch();

signals:
    void libraryChanged();
    void activeBookChanged();
    void chapterChanged();
    void scrollFractionChanged();
    void annotationsChanged();
    void searchResultsChanged();
    void bookSpreadModeChanged();
    void lastErrorChanged();

private:
    struct BookRecord {
        QString id;
        QString title;
        QString author;
        QString format; // "epub", "pdf", "txt", "md"
        QString filePath;
        QString sourceFilePath;
        QString coverPath;
        int chapterCount = 1;
        int currentChapter = 0;
        double scrollFraction = 0.0;
        QString dateAddedIso;
        QString lastOpenedIso;
        bool isLinked = false;
    };

    struct BookmarkRecord {
        QString id;
        QString bookId;
        int chapterIndex = 0;
        QString chapterTitle;
        QString snippet;
        QString createdIso;
    };

    struct HighlightRecord {
        QString id;
        QString bookId;
        int chapterIndex = 0;
        QString chapterTitle;
        QString quote;
        QString note;
        QString color;
        QString createdIso;
    };

    static QString normalizeLocalPath(const QString &rawPath);
    static QString canonicalPath(const QString &path);
    static bool isSupportedExtension(const QString &ext);
    static QStringList discoverBookFiles(const QString &rootDir);

    QString indexFilePath() const;
    QString annotationsFilePath() const;
    QString coversDirPath() const;

    void ensureDirectories();
    void loadIndex();
    void saveIndex() const;
    void loadAnnotations();
    void saveAnnotations() const;
    void syncLinkedFolder();
    void registerAllPdfBooks();

    QString importSingleInternal(const QString &localPath, bool isLinked, bool saveImmediately);
    int findBookIndex(const QString &bookId) const;
    QVariantMap bookRecordToMap(const BookRecord &rec) const;
    void loadActivePdfChapter(int pageIndex);
    void setLastError(const QString &error);

    QString m_libraryDir;
    QString m_linkedDir;

    QVector<BookRecord> m_books;
    QVector<BookmarkRecord> m_bookmarks;
    QVector<HighlightRecord> m_highlights;

    QString m_lastOpenedBookId;
    bool m_bookSpreadMode = false;
    QString m_lastError;

    // Active book state
    QString m_activeBookId;
    bool m_activeIsPdf = false;
    int m_currentChapterIndex = 0;
    int m_activeChapterCount = 0;
    double m_scrollFraction = 0.0;

    QVector<BookChapter> m_activeChapters;
    QVector<TocEntry> m_activeToc;
    QVector<QString> m_activePdfPageTexts; // Lazy cache for PDF full-text search
    QString m_activePdfCurrentPlain;
    QString m_activePdfCurrentHtml;
    QString m_activePdfNextHtml;

    QVariantList m_searchResults;
};
