#pragma once

#include <QHash>
#include <QObject>
#include <QPointer>
#include <QString>
#include <QVariantList>
#include <QVariantMap>

class QNetworkAccessManager;
class QNetworkReply;

class BibleManager : public QObject {
    Q_OBJECT

    Q_PROPERTY(QVariantList books READ books CONSTANT)
    Q_PROPERTY(QVariantList translations READ translations CONSTANT)
    Q_PROPERTY(QVariantList bindings READ bindings CONSTANT)

    Q_PROPERTY(QString currentTranslation READ currentTranslation NOTIFY translationChanged)
    Q_PROPERTY(QString secondaryTranslation READ secondaryTranslation NOTIFY secondaryTranslationChanged)
    Q_PROPERTY(int currentBookNumber READ currentBookNumber NOTIFY chapterChanged)
    Q_PROPERTY(QString currentBookName READ currentBookName NOTIFY chapterChanged)
    Q_PROPERTY(int currentChapter READ currentChapter NOTIFY chapterChanged)
    Q_PROPERTY(int currentChapterCount READ currentChapterCount NOTIFY chapterChanged)
    Q_PROPERTY(double readingProgress READ readingProgress NOTIFY chapterChanged)

    Q_PROPERTY(QVariantList verses READ verses NOTIFY versesChanged)
    Q_PROPERTY(QVariantList secondaryVerses READ secondaryVerses NOTIFY secondaryVersesChanged)
    Q_PROPERTY(bool loading READ loading NOTIFY loadingChanged)
    Q_PROPERTY(QString errorMessage READ errorMessage NOTIFY errorMessageChanged)

    Q_PROPERTY(QVariantList ribbons READ ribbons NOTIFY ribbonsChanged)
    Q_PROPERTY(QVariantList crossReferences READ crossReferences NOTIFY chapterChanged)
    Q_PROPERTY(QVariantList searchResults READ searchResults NOTIFY searchResultsChanged)
    Q_PROPERTY(QVariantMap verseHighlights READ verseHighlights NOTIFY verseHighlightsChanged)
    Q_PROPERTY(QVariantMap verseNotes READ verseNotes NOTIFY verseNotesChanged)

public:
    explicit BibleManager(const QString &dataDir = QString(), QObject *parent = nullptr);
    ~BibleManager() override;

    QVariantList books() const { return m_books; }
    QVariantList translations() const { return m_translations; }
    QVariantList bindings() const { return m_bindings; }

    QString currentTranslation() const { return m_currentTranslation; }
    QString secondaryTranslation() const { return m_secondaryTranslation; }
    int currentBookNumber() const { return m_currentBookNumber; }
    QString currentBookName() const;
    int currentChapter() const { return m_currentChapter; }
    int currentChapterCount() const;
    double readingProgress() const;

    QVariantList verses() const { return m_verses; }
    QVariantList secondaryVerses() const { return m_secondaryVerses; }
    bool loading() const { return m_loading; }
    QString errorMessage() const { return m_errorMessage; }

    QVariantList ribbons() const { return m_ribbons; }
    QVariantList crossReferences() const;
    QVariantList searchResults() const { return m_searchResults; }
    QVariantMap verseHighlights() const { return m_verseHighlights; }
    QVariantMap verseNotes() const { return m_verseNotes; }

    Q_INVOKABLE void selectBook(int bookNumber);
    Q_INVOKABLE void selectChapter(int chapter);
    Q_INVOKABLE void selectBookAndChapter(int bookNumber, int chapter);
    Q_INVOKABLE void nextChapter();
    Q_INVOKABLE void prevChapter();
    Q_INVOKABLE void setTranslation(const QString &slug);
    Q_INVOKABLE void setSecondaryTranslation(const QString &slug);

    Q_INVOKABLE void setRibbonToCurrent(int index);
    Q_INVOKABLE void jumpToRibbon(int index);

    Q_INVOKABLE void setVerseHighlight(int bookNumber, int chapter, int verse, const QString &color);
    Q_INVOKABLE void setVerseNote(int bookNumber, int chapter, int verse, const QString &note);
    Q_INVOKABLE QVariantList currentChapterHighlights() const;
    Q_INVOKABLE QVariantList currentChapterNotes() const;
    Q_INVOKABLE QVariantMap bindingByName(const QString &name) const;
    Q_INVOKABLE bool jumpToReference(const QString &reference);

    Q_INVOKABLE void searchOffline(const QString &query, int maxResults = 60);

    // Static parsing & cache helpers (directly callable from C++ tests and QML)
    static QVariantList parseChapterJson(const QByteArray &jsonData,
                                         int bookNumber = 0,
                                         int chapter = 0);
    Q_INVOKABLE QVariantList parseChapterJsonText(const QString &jsonText,
                                                  int bookNumber = 0,
                                                  int chapter = 0) const;
    static QString helloAOIdForSlug(const QString &slug);

    QString dataDirectory() const { return m_dataDir; }
    QString cacheFilePath(const QString &slug, int bookNumber, int chapter) const;
    bool saveChapterToCache(const QString &slug,
                            int bookNumber,
                            int chapter,
                            const QVariantList &verses);
    QVariantList loadChapterFromCache(const QString &slug, int bookNumber, int chapter) const;

    void setNetworkEnabled(bool enabled) { m_networkEnabled = enabled; }
    bool networkEnabled() const { return m_networkEnabled; }

signals:
    void translationChanged();
    void secondaryTranslationChanged();
    void chapterChanged();
    void versesChanged();
    void secondaryVersesChanged();
    void loadingChanged();
    void errorMessageChanged();
    void ribbonsChanged();
    void searchResultsChanged();
    void verseHighlightsChanged();
    void verseNotesChanged();

private:
    struct BookInfo {
        int number;
        const char *name;
        const char *shortName;
        const char *testament;
        int chapterCount;
        const char *usfmCode;
    };

    static const BookInfo *findBook(int bookNumber);
    static QVariantList buildCanonList();
    static QVariantList buildTranslationsList();
    static QVariantList buildBindingsList();
    static QVariantList bundledChapter(int bookNumber, int chapter);
    static bool isRedLetterVerse(int bookNumber, int chapter, int verse);
    static QString normalizeSlug(const QString &slug);
    static QString verseKey(int bookNumber, int chapter, int verse);
    static QString stripHtmlAndDecode(const QString &raw, QString *richOut, bool *hasRedTagOut);

    void loadCurrentChapter();
    void loadSecondaryChapter();
    void fetchChapterAsync(const QString &slug, int bookNumber, int chapter, bool isSecondary);
    void updateLoadingState();

    void initDefaultRibbons();
    void loadRibbons();
    void saveRibbons() const;
    void loadHighlights();
    void saveHighlights() const;
    void loadNotes();
    void saveNotes() const;
    bool writeJsonAtomically(const QString &filePath, const QByteArray &bytes) const;

    QString m_dataDir;
    QString m_cacheDir;

    QVariantList m_books;
    QVariantList m_translations;
    QVariantList m_bindings;

    QString m_currentTranslation = QStringLiteral("KJV");
    QString m_secondaryTranslation = QStringLiteral("BSB");
    int m_currentBookNumber = 43; // John
    int m_currentChapter = 1;

    QVariantList m_verses;
    QVariantList m_secondaryVerses;
    bool m_loading = false;
    QString m_errorMessage;

    QVariantList m_ribbons;
    QVariantList m_searchResults;
    QVariantMap m_verseHighlights;
    QVariantMap m_verseNotes;

    QHash<QString, QVariantList> m_memoryCache;
    QNetworkAccessManager *m_network = nullptr;
    QPointer<QNetworkReply> m_primaryReply;
    QPointer<QNetworkReply> m_secondaryReply;
    int m_primaryReqId = 0;
    int m_secondaryReqId = 0;
    bool m_networkEnabled = true;
};
