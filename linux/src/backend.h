#pragma once

#include <memory>

#include <QColor>
#include <QObject>
#include <QString>
#include <QVariantList>

#include "audioengine.h"
#include "biblemanager.h"
#include "config.h"
#include "filepicker.h"
#include "librarymanager.h"
#include "notemanager.h"

// Top-level application coordinator exposed to QML. Owns all subsystems and
// keeps config, notes, library, Bible, and audio synchronized.
class Backend : public QObject {
    Q_OBJECT
    Q_PROPERTY(SeekerConfig *config READ config CONSTANT)
    Q_PROPERTY(NoteManager *notes READ notes CONSTANT)
    Q_PROPERTY(LibraryManager *library READ library CONSTANT)
    Q_PROPERTY(BibleManager *bible READ bible CONSTANT)
    Q_PROPERTY(AudioEngine *audio READ audio CONSTANT)
    Q_PROPERTY(QString statusMessage READ statusMessage NOTIFY statusMessageChanged)
    Q_PROPERTY(bool blenderAssetsInstalled READ blenderAssetsInstalled NOTIFY blenderAssetsChanged)
    Q_PROPERTY(QString monoFontFamily READ monoFontFamily CONSTANT)
    Q_PROPERTY(QString readingFontFamily READ readingFontFamily NOTIFY fontChanged)
    Q_PROPERTY(bool shadersSupported READ shadersSupported NOTIFY shadersSupportedChanged)

public:
    explicit Backend(const QString &configPath = {},
                     const QString &dataRoot = {},
                     std::unique_ptr<FilePicker> picker = nullptr,
                     QObject *parent = nullptr);

    SeekerConfig *config() const { return m_config; }
    NoteManager *notes() const { return m_notes; }
    LibraryManager *library() const { return m_library; }
    BibleManager *bible() const { return m_bible; }
    AudioEngine *audio() const { return m_audio; }

    QString statusMessage() const { return m_statusMessage; }
    bool blenderAssetsInstalled() const;
    QString monoFontFamily() const { return m_monoFont; }
    QString readingFontFamily() const;
    bool shadersSupported() const { return m_shadersSupported; }
    void setShadersSupported(bool supported);

    Q_INVOKABLE QString resolveFontFamily(const QString &fontKey) const;
    // Live Markdown styling for an editor: pass the TextArea's textDocument and
    // the three theme colours. Safe to call again when the theme changes.
    Q_INVOKABLE void styleMarkdown(QObject *textDocument, const QColor &ink, const QColor &accent,
                                   const QColor &muted);
    Q_INVOKABLE QVariantList availableFonts() const;
    Q_INVOKABLE void showStatus(const QString &message);
    Q_INVOKABLE void clearStatus();
    Q_INVOKABLE void reloadConfig();
    Q_INVOKABLE void openFileArgument(const QString &filePath);

    // Native xdg-desktop-portal file/folder actions.
    Q_INVOKABLE void openNoteDialog();
    Q_INVOKABLE void saveNoteAsDialog();
    Q_INVOKABLE void importBookFileDialog();
    Q_INVOKABLE void importBookFolderDialog();
    Q_INVOKABLE void linkBookFolderDialog();
    Q_INVOKABLE void exportAnnotationsDialog();

signals:
    void statusMessageChanged();
    void blenderAssetsChanged();
    void fontChanged();
    void shadersSupportedChanged();

private:
    void syncFromConfig();
    QString pickBestFamily(const QStringList &candidates, const QString &fallback) const;

    SeekerConfig *m_config = nullptr;
    NoteManager *m_notes = nullptr;
    LibraryManager *m_library = nullptr;
    BibleManager *m_bible = nullptr;
    AudioEngine *m_audio = nullptr;
    std::unique_ptr<FilePicker> m_picker;
    QString m_statusMessage;
    QString m_monoFont;
    QStringList m_installedFamilies;
    bool m_customDataRoot = false;
    bool m_shadersSupported = true;
};
