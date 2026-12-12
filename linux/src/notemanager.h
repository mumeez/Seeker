#pragma once

#include <QDateTime>
#include <QList>
#include <QObject>
#include <QString>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>

class NoteManager : public QObject {
    Q_OBJECT

    Q_PROPERTY(QString notesDirectory READ notesDirectory WRITE setNotesDirectory NOTIFY notesDirectoryChanged)
    Q_PROPERTY(QVariantList notes READ notes NOTIFY notesChanged)
    Q_PROPERTY(QString searchQuery READ searchQuery WRITE setSearchQuery NOTIFY searchQueryChanged)
    Q_PROPERTY(QVariantList filteredNotes READ filteredNotes NOTIFY filteredNotesChanged)
    Q_PROPERTY(QString currentPath READ currentPath NOTIFY currentNoteChanged)
    Q_PROPERTY(QString currentTitle READ currentTitle NOTIFY currentNoteChanged)
    Q_PROPERTY(QString content READ content WRITE setContent NOTIFY contentChanged)
    Q_PROPERTY(bool dirty READ dirty NOTIFY dirtyChanged)
    Q_PROPERTY(int wordCount READ wordCount NOTIFY contentChanged)
    Q_PROPERTY(int charCount READ charCount NOTIFY contentChanged)
    Q_PROPERTY(int lineCount READ lineCount NOTIFY contentChanged)
    Q_PROPERTY(QString renderedHtml READ renderedHtml NOTIFY contentChanged)
    Q_PROPERTY(QVariantList outline READ outline NOTIFY contentChanged)
    Q_PROPERTY(bool autoSave READ autoSave WRITE setAutoSave NOTIFY autoSaveChanged)
    Q_PROPERTY(QString lastError READ lastError NOTIFY lastErrorChanged)

public:
    explicit NoteManager(const QString &notesDirectory = {}, QObject *parent = nullptr);
    ~NoteManager() override = default;

    QString notesDirectory() const { return m_notesDirectory; }
    void setNotesDirectory(const QString &path);

    QVariantList notes() const { return m_notesList; }
    QString searchQuery() const { return m_searchQuery; }
    void setSearchQuery(const QString &query);
    QVariantList filteredNotes() const { return m_filteredNotesList; }

    QString currentPath() const { return m_currentPath; }
    QString currentTitle() const { return m_currentTitle; }
    QString content() const { return m_content; }
    void setContent(const QString &text);

    bool dirty() const { return m_content != m_lastSavedContent; }
    int wordCount() const { return m_wordCount; }
    int charCount() const { return static_cast<int>(m_content.size()); }
    int lineCount() const { return m_lineCount; }
    QString renderedHtml() const;
    QVariantList outline() const;

    bool autoSave() const { return m_autoSave; }
    void setAutoSave(bool enabled);
    int autoSaveIntervalMs() const { return m_autoSaveTimer.interval(); }
    void setAutoSaveIntervalMs(int ms);

    QString lastError() const { return m_lastError; }

    Q_INVOKABLE void newNote();
    Q_INVOKABLE bool openNote(const QString &path);
    Q_INVOKABLE bool saveCurrent();
    Q_INVOKABLE bool saveAs(const QString &path);
    Q_INVOKABLE bool deleteNote(const QString &path);
    Q_INVOKABLE void refreshNotes();
    Q_INVOKABLE bool toggleCheckboxAtLine(int line);
    Q_INVOKABLE bool indentLine(int line, bool outdent);
    Q_INVOKABLE QVariantMap wrapSelection(int start, int end, const QString &prefix, const QString &suffix);
    Q_INVOKABLE QVariantMap insertLinkAt(int start, int end);

    static QString renderMarkdownToHtml(const QString &markdown);
    static QVariantList extractOutline(const QString &markdown);
    static int countWords(const QString &text);

signals:
    void notesDirectoryChanged();
    void notesChanged();
    void searchQueryChanged();
    void filteredNotesChanged();
    void currentNoteChanged();
    void contentChanged();
    void dirtyChanged();
    void autoSaveChanged();
    void lastErrorChanged();
    void noteSaved(const QString &path);

private:
    struct NoteEntry {
        QString path;
        QString name;
        QString title;
        QString preview;
        int wordCount = 0;
        QDateTime modified;
        QString modifiedIso;
        QString fullContent;

        QVariantMap toVariantMap() const;
    };

    static QString resolveDirectory(const QString &path);
    static QString deriveTitle(const QString &content, const QString &fallbackName);
    static QString derivePreview(const QString &content);
    static QString sanitizeFilename(const QString &title);
    bool writeAtomic(const QString &path, const QString &text);
    void rebuildFilteredNotes();
    void recomputeMetrics();
    void setError(const QString &error);

    QString m_notesDirectory;
    QList<NoteEntry> m_entries;
    QVariantList m_notesList;
    QString m_searchQuery;
    QVariantList m_filteredNotesList;

    QString m_currentPath;
    QString m_currentTitle = QStringLiteral("Untitled");
    QString m_content;
    QString m_lastSavedContent;
    int m_wordCount = 0;
    int m_lineCount = 0;

    mutable bool m_htmlCacheValid = false;
    mutable QString m_htmlCache;
    mutable bool m_outlineCacheValid = false;
    mutable QVariantList m_outlineCache;

    bool m_autoSave = true;
    QTimer m_autoSaveTimer;
    QString m_lastError;
};
