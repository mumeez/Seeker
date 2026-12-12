#pragma once

#include <QFileSystemWatcher>
#include <QList>
#include <QObject>
#include <QPair>
#include <QString>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>

class SeekerConfig : public QObject {
    Q_OBJECT

    Q_PROPERTY(QString configPath READ configPath CONSTANT)

    // macOS Seeker compatible settings
    Q_PROPERTY(QString theme READ theme WRITE setTheme NOTIFY changed)
    Q_PROPERTY(QString font READ font WRITE setFont NOTIFY changed)
    Q_PROPERTY(double fontSize READ fontSize WRITE setFontSize NOTIFY changed)
    Q_PROPERTY(double lineSpacing READ lineSpacing WRITE setLineSpacing NOTIFY changed)
    Q_PROPERTY(double columnWidth READ columnWidth WRITE setColumnWidth NOTIFY changed)
    Q_PROPERTY(double paperWarmth READ paperWarmth WRITE setPaperWarmth NOTIFY changed)
    Q_PROPERTY(double paperGrain READ paperGrain WRITE setPaperGrain NOTIFY changed)
    Q_PROPERTY(QString notesFolder READ notesFolder WRITE setNotesFolder NOTIFY changed)
    Q_PROPERTY(QString libraryFolder READ libraryFolder WRITE setLibraryFolder NOTIFY changed)
    Q_PROPERTY(QString linkedBooksFolder READ linkedBooksFolder WRITE setLinkedBooksFolder NOTIFY changed)
    Q_PROPERTY(QString lastOpenedBook READ lastOpenedBook WRITE setLastOpenedBook NOTIFY changed)
    Q_PROPERTY(bool autoSave READ autoSave WRITE setAutoSave NOTIFY changed)
    Q_PROPERTY(bool readerPaged READ readerPaged WRITE setReaderPaged NOTIFY changed)
    Q_PROPERTY(bool showBibleTab READ showBibleTab WRITE setShowBibleTab NOTIFY changed)

    // Linux Seeker settings — modes & tabs
    Q_PROPERTY(QString activeMode READ activeMode WRITE setActiveMode NOTIFY changed)
    Q_PROPERTY(bool showTerminalTab READ showTerminalTab WRITE setShowTerminalTab NOTIFY changed)
    Q_PROPERTY(bool showWriterTab READ showWriterTab WRITE setShowWriterTab NOTIFY changed)
    Q_PROPERTY(bool showReaderTab READ showReaderTab WRITE setShowReaderTab NOTIFY changed)

    // Linux Seeker settings — CRT terminal & cursor trail
    Q_PROPERTY(QString terminalPhosphor READ terminalPhosphor WRITE setTerminalPhosphor NOTIFY changed)
    Q_PROPERTY(bool crtEnabled READ crtEnabled WRITE setCrtEnabled NOTIFY changed)
    Q_PROPERTY(double crtCurvature READ crtCurvature WRITE setCrtCurvature NOTIFY changed)
    Q_PROPERTY(double crtScanlines READ crtScanlines WRITE setCrtScanlines NOTIFY changed)
    Q_PROPERTY(double crtGlow READ crtGlow WRITE setCrtGlow NOTIFY changed)
    Q_PROPERTY(double crtFlicker READ crtFlicker WRITE setCrtFlicker NOTIFY changed)
    Q_PROPERTY(bool cursorTrailEnabled READ cursorTrailEnabled WRITE setCursorTrailEnabled NOTIFY changed)
    Q_PROPERTY(double cursorTrailDecay READ cursorTrailDecay WRITE setCursorTrailDecay NOTIFY changed)
    Q_PROPERTY(QString cursorTrailColor READ cursorTrailColor WRITE setCursorTrailColor NOTIFY changed)

    // Linux Seeker settings — procedural audio
    Q_PROPERTY(bool soundEnabled READ soundEnabled WRITE setSoundEnabled NOTIFY changed)
    Q_PROPERTY(double soundVolume READ soundVolume WRITE setSoundVolume NOTIFY changed)

    // Linux Seeker settings — heirloom Bible
    Q_PROPERTY(QString bibleTranslation READ bibleTranslation WRITE setBibleTranslation NOTIFY changed)
    Q_PROPERTY(QString bibleSecondaryTranslation READ bibleSecondaryTranslation WRITE setBibleSecondaryTranslation NOTIFY changed)
    Q_PROPERTY(QString bibleBinding READ bibleBinding WRITE setBibleBinding NOTIFY changed)
    Q_PROPERTY(QString bibleYapp READ bibleYapp WRITE setBibleYapp NOTIFY changed)
    Q_PROPERTY(bool bibleHeirloomMode READ bibleHeirloomMode WRITE setBibleHeirloomMode NOTIFY changed)
    Q_PROPERTY(bool bibleDoubleColumn READ bibleDoubleColumn WRITE setBibleDoubleColumn NOTIFY changed)
    Q_PROPERTY(bool bibleParagraphMode READ bibleParagraphMode WRITE setBibleParagraphMode NOTIFY changed)
    Q_PROPERTY(bool bibleParallelSplit READ bibleParallelSplit WRITE setBibleParallelSplit NOTIFY changed)

    // Live resolved palettes for QML bindings
    Q_PROPERTY(QVariantMap currentTheme READ currentThemeMap NOTIFY changed)
    Q_PROPERTY(QVariantMap currentPhosphor READ currentPhosphorMap NOTIFY changed)

public:
    explicit SeekerConfig(const QString &configPath = {}, QObject *parent = nullptr);
    ~SeekerConfig() override = default;

    QString configPath() const { return m_configPath; }

    // Getters
    QString theme() const { return m_data.theme; }
    QString font() const { return m_data.font; }
    double fontSize() const { return m_data.fontSize; }
    double lineSpacing() const { return m_data.lineSpacing; }
    double columnWidth() const { return m_data.columnWidth; }
    double paperWarmth() const { return m_data.paperWarmth; }
    double paperGrain() const { return m_data.paperGrain; }
    QString notesFolder() const { return m_data.notesFolder; }
    QString libraryFolder() const { return m_data.libraryFolder; }
    QString linkedBooksFolder() const { return m_data.linkedBooksFolder; }
    QString lastOpenedBook() const { return m_data.lastOpenedBook; }
    bool autoSave() const { return m_data.autoSave; }
    bool readerPaged() const { return m_data.readerPaged; }
    bool showBibleTab() const { return m_data.showBibleTab; }

    QString activeMode() const { return m_data.activeMode; }
    bool showTerminalTab() const { return m_data.showTerminalTab; }
    bool showWriterTab() const { return m_data.showWriterTab; }
    bool showReaderTab() const { return m_data.showReaderTab; }

    QString terminalPhosphor() const { return m_data.terminalPhosphor; }
    bool crtEnabled() const { return m_data.crtEnabled; }
    double crtCurvature() const { return m_data.crtCurvature; }
    double crtScanlines() const { return m_data.crtScanlines; }
    double crtGlow() const { return m_data.crtGlow; }
    double crtFlicker() const { return m_data.crtFlicker; }
    bool cursorTrailEnabled() const { return m_data.cursorTrailEnabled; }
    double cursorTrailDecay() const { return m_data.cursorTrailDecay; }
    QString cursorTrailColor() const { return m_data.cursorTrailColor; }

    bool soundEnabled() const { return m_data.soundEnabled; }
    double soundVolume() const { return m_data.soundVolume; }

    QString bibleTranslation() const { return m_data.bibleTranslation; }
    QString bibleSecondaryTranslation() const { return m_data.bibleSecondaryTranslation; }
    QString bibleBinding() const { return m_data.bibleBinding; }
    QString bibleYapp() const { return m_data.bibleYapp; }
    bool bibleHeirloomMode() const { return m_data.bibleHeirloomMode; }
    bool bibleDoubleColumn() const { return m_data.bibleDoubleColumn; }
    bool bibleParagraphMode() const { return m_data.bibleParagraphMode; }
    bool bibleParallelSplit() const { return m_data.bibleParallelSplit; }

    // Setters
    Q_INVOKABLE void setTheme(const QString &value);
    Q_INVOKABLE void setFont(const QString &value);
    Q_INVOKABLE void setFontSize(double value);
    Q_INVOKABLE void setLineSpacing(double value);
    Q_INVOKABLE void setColumnWidth(double value);
    Q_INVOKABLE void setPaperWarmth(double value);
    Q_INVOKABLE void setPaperGrain(double value);
    Q_INVOKABLE void setNotesFolder(const QString &value);
    Q_INVOKABLE void setLibraryFolder(const QString &value);
    Q_INVOKABLE void setLinkedBooksFolder(const QString &value);
    Q_INVOKABLE void setLastOpenedBook(const QString &value);
    Q_INVOKABLE void setAutoSave(bool value);
    Q_INVOKABLE void setReaderPaged(bool value);
    Q_INVOKABLE void setShowBibleTab(bool value);

    Q_INVOKABLE void setActiveMode(const QString &value);
    Q_INVOKABLE void setShowTerminalTab(bool value);
    Q_INVOKABLE void setShowWriterTab(bool value);
    Q_INVOKABLE void setShowReaderTab(bool value);

    Q_INVOKABLE void setTerminalPhosphor(const QString &value);
    Q_INVOKABLE void setCrtEnabled(bool value);
    Q_INVOKABLE void setCrtCurvature(double value);
    Q_INVOKABLE void setCrtScanlines(double value);
    Q_INVOKABLE void setCrtGlow(double value);
    Q_INVOKABLE void setCrtFlicker(double value);
    Q_INVOKABLE void setCursorTrailEnabled(bool value);
    Q_INVOKABLE void setCursorTrailDecay(double value);
    Q_INVOKABLE void setCursorTrailColor(const QString &value);

    Q_INVOKABLE void setSoundEnabled(bool value);
    Q_INVOKABLE void setSoundVolume(double value);

    Q_INVOKABLE void setBibleTranslation(const QString &value);
    Q_INVOKABLE void setBibleSecondaryTranslation(const QString &value);
    Q_INVOKABLE void setBibleBinding(const QString &value);
    Q_INVOKABLE void setBibleYapp(const QString &value);
    Q_INVOKABLE void setBibleHeirloomMode(bool value);
    Q_INVOKABLE void setBibleDoubleColumn(bool value);
    Q_INVOKABLE void setBibleParagraphMode(bool value);
    Q_INVOKABLE void setBibleParallelSplit(bool value);

    // Persistence & lifecycle
    Q_INVOKABLE bool reload();
    Q_INVOKABLE bool save();
    Q_INVOKABLE void resetToDefaults();
    Q_INVOKABLE QString resolvePath(const QString &path) const;

    // Palettes
    Q_INVOKABLE QVariantList eInkThemes() const;
    Q_INVOKABLE QVariantMap currentThemeMap() const;
    Q_INVOKABLE QVariantList terminalPhosphors() const;
    Q_INVOKABLE QVariantMap currentPhosphorMap() const;

    // Pure serialization helpers (also handy for tests)
    QString serialize() const;
    bool loadFromString(const QString &content);

signals:
    void changed();
    void reloaded();

private:
    struct Data {
        QString theme = QStringLiteral("carta-day");
        QString font = QStringLiteral("charter");
        double fontSize = 19.0;
        double lineSpacing = 1.62;
        double columnWidth = 920.0;
        double paperWarmth = 0.22;
        double paperGrain = 0.45;
        QString notesFolder = QStringLiteral("~/Documents/Seeker/Notes");
        QString libraryFolder = QStringLiteral("~/Documents/Seeker/Library");
        QString linkedBooksFolder;
        QString lastOpenedBook;
        bool autoSave = true;
        bool readerPaged = false;
        bool showBibleTab = true;

        QString activeMode = QStringLiteral("terminal");
        bool showTerminalTab = true;
        bool showWriterTab = true;
        bool showReaderTab = true;

        QString terminalPhosphor = QStringLiteral("p3Amber");
        bool crtEnabled = true;
        double crtCurvature = 0.22;
        double crtScanlines = 0.38;
        double crtGlow = 0.45;
        double crtFlicker = 0.08;
        bool cursorTrailEnabled = true;
        double cursorTrailDecay = 0.18;
        QString cursorTrailColor;

        bool soundEnabled = true;
        double soundVolume = 0.65;

        QString bibleTranslation = QStringLiteral("KJV");
        QString bibleSecondaryTranslation = QStringLiteral("BSB");
        QString bibleBinding = QStringLiteral("Imperial Blue");
        QString bibleYapp = QStringLiteral("Full Yapp");
        bool bibleHeirloomMode = true;
        bool bibleDoubleColumn = true;
        bool bibleParagraphMode = false;
        bool bibleParallelSplit = false;

        // Preserves unrecognized/macOS-only keys (e.g., app-icon, typewriter-*)
        QList<QPair<QString, QString>> extraKeys;

        bool operator==(const Data &other) const;
        bool operator!=(const Data &other) const { return !(*this == other); }
    };

    static Data parse(const QString &content);
    static QString serializeData(const Data &data);
    void refreshWatchers();
    void handleWatchedChange();

    QString m_configPath;
    Data m_data;
    QFileSystemWatcher m_watcher;
    QTimer m_reloadDebounce;
    QByteArray m_lastDiskBytes;
};
