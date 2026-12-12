#include "config.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QHash>
#include <QLocale>
#include <QSaveFile>
#include <algorithm>
#include <cmath>

namespace {

bool approxEqual(double a, double b) {
    return std::abs(a - b) < 1e-9;
}

bool parseBool(const QString &value, bool fallback) {
    const QString lower = value.trimmed().toLower();
    if (lower == QLatin1String("true") || lower == QLatin1String("yes") || lower == QLatin1String("1")
        || lower == QLatin1String("on")) {
        return true;
    }
    if (lower == QLatin1String("false") || lower == QLatin1String("no") || lower == QLatin1String("0")
        || lower == QLatin1String("off")) {
        return false;
    }
    return fallback;
}

double parseDouble(const QString &value, double fallback, double minVal, double maxVal) {
    bool ok = false;
    const double n = QLocale::c().toDouble(value.trimmed(), &ok);
    if (!ok || !std::isfinite(n))
        return fallback;
    return std::clamp(n, minVal, maxVal);
}

// The theme ids this build draws; older names (carta-warm, carta-night, ...)
// map onto their current equivalents instead of silently falling back.
QString sanitizeTheme(const QString &value) {
    const QString key = value.trimmed().toLower();
    static const QHash<QString, QString> aliases{
        {QStringLiteral("carta-warm"), QStringLiteral("kindle-warm")},
        {QStringLiteral("carta-sepia"), QStringLiteral("book-paper")},
        {QStringLiteral("carta-sage"), QStringLiteral("sage-stone")},
        {QStringLiteral("carta-slate"), QStringLiteral("remarkable-matte")},
        {QStringLiteral("carta-night"), QStringLiteral("eink-night")},
        {QStringLiteral("carta-oled"), QStringLiteral("eink-night")},
        {QStringLiteral("carta-amber"), QStringLiteral("amber-lamp")},
    };
    static const QStringList known{QStringLiteral("carta-day"), QStringLiteral("kindle-warm"),
                                   QStringLiteral("remarkable-matte"), QStringLiteral("cotton-rag"),
                                   QStringLiteral("sage-stone"), QStringLiteral("book-paper"),
                                   QStringLiteral("eink-night"), QStringLiteral("amber-lamp")};
    if (known.contains(key))
        return key;
    if (aliases.contains(key))
        return aliases.value(key);
    return QStringLiteral("carta-day");
}

QString sanitizeActiveMode(const QString &value) {
    const QString lower = value.trimmed().toLower();
    if (lower == QLatin1String("terminal") || lower == QLatin1String("writer") || lower == QLatin1String("reader")
        || lower == QLatin1String("bible")) {
        return lower;
    }
    return QStringLiteral("terminal");
}

QString sanitizePhosphor(const QString &value) {
    const QString trimmed = value.trimmed();
    const QString lower = trimmed.toLower();
    if (lower == QLatin1String("p3amber") || lower == QLatin1String("p3-amber")
        || lower == QLatin1String("amber") || lower == QLatin1String("p3")) {
        return QStringLiteral("p3Amber");
    }
    if (lower == QLatin1String("p31green") || lower == QLatin1String("p31-green")
        || lower == QLatin1String("green")) {
        return QStringLiteral("p31Green");
    }
    if (lower == QLatin1String("p1paperwhite") || lower == QLatin1String("p1-paper-white")
        || lower == QLatin1String("paperwhite") || lower == QLatin1String("white")) {
        return QStringLiteral("p1PaperWhite");
    }
    return QStringLiteral("p3Amber");
}

QString sanitizeTranslation(const QString &value, const QString &fallback) {
    const QString upper = value.trimmed().toUpper();
    if (upper == QLatin1String("KJV") || upper == QLatin1String("BSB") || upper == QLatin1String("FBV")) {
        return upper;
    }
    return fallback;
}

QString formatDouble(double value, int precision) {
    return QLocale::c().toString(value, 'f', precision);
}

QVariantMap makeTheme(const QString &id, const QString &name, const QString &subtitle, bool isDark,
                      const QString &paper, const QString &surface, const QString &sidebar, const QString &border,
                      const QString &ink, const QString &inkMuted, const QString &accent, const QString &selection) {
    return QVariantMap{
        {QStringLiteral("id"), id},
        {QStringLiteral("name"), name},
        {QStringLiteral("subtitle"), subtitle},
        {QStringLiteral("isDark"), isDark},
        {QStringLiteral("paper"), paper},
        {QStringLiteral("surface"), surface},
        {QStringLiteral("sidebar"), sidebar},
        {QStringLiteral("border"), border},
        {QStringLiteral("ink"), ink},
        {QStringLiteral("inkMuted"), inkMuted},
        {QStringLiteral("accent"), accent},
        {QStringLiteral("accentForeground"), isDark ? QStringLiteral("#181917") : QStringLiteral("#F4F2EC")},
        {QStringLiteral("selection"), selection},
    };
}

QVariantMap makePhosphor(const QString &id, const QString &name, const QString &bg, const QString &ink,
                         const QString &inkMuted, const QString &surface, const QString &border,
                         const QString &selection, const QString &glow) {
    return QVariantMap{
        {QStringLiteral("id"), id},
        {QStringLiteral("name"), name},
        {QStringLiteral("bg"), bg},
        {QStringLiteral("ink"), ink},
        {QStringLiteral("inkMuted"), inkMuted},
        {QStringLiteral("surface"), surface},
        {QStringLiteral("border"), border},
        {QStringLiteral("selection"), selection},
        {QStringLiteral("glow"), glow},
    };
}

} // namespace

bool SeekerConfig::Data::operator==(const Data &o) const {
    return theme == o.theme && font == o.font && approxEqual(fontSize, o.fontSize)
        && approxEqual(lineSpacing, o.lineSpacing) && approxEqual(columnWidth, o.columnWidth)
        && approxEqual(paperWarmth, o.paperWarmth) && approxEqual(paperGrain, o.paperGrain)
        && notesFolder == o.notesFolder && libraryFolder == o.libraryFolder && linkedBooksFolder == o.linkedBooksFolder
        && lastOpenedBook == o.lastOpenedBook && autoSave == o.autoSave && readerPaged == o.readerPaged
        && showBibleTab == o.showBibleTab && activeMode == o.activeMode && showTerminalTab == o.showTerminalTab
        && showWriterTab == o.showWriterTab && showReaderTab == o.showReaderTab
        && terminalPhosphor == o.terminalPhosphor && crtEnabled == o.crtEnabled
        && approxEqual(crtCurvature, o.crtCurvature) && approxEqual(crtScanlines, o.crtScanlines)
        && approxEqual(crtGlow, o.crtGlow) && approxEqual(crtFlicker, o.crtFlicker)
        && cursorTrailEnabled == o.cursorTrailEnabled && approxEqual(cursorTrailDecay, o.cursorTrailDecay)
        && cursorTrailColor == o.cursorTrailColor && soundEnabled == o.soundEnabled
        && approxEqual(soundVolume, o.soundVolume) && bibleTranslation == o.bibleTranslation
        && bibleSecondaryTranslation == o.bibleSecondaryTranslation && bibleBinding == o.bibleBinding
        && bibleYapp == o.bibleYapp && bibleHeirloomMode == o.bibleHeirloomMode
        && bibleDoubleColumn == o.bibleDoubleColumn && bibleParagraphMode == o.bibleParagraphMode
        && bibleParallelSplit == o.bibleParallelSplit && extraKeys == o.extraKeys;
}

SeekerConfig::SeekerConfig(const QString &configPath, QObject *parent)
    : QObject(parent),
      m_configPath(configPath.isEmpty() ? QDir::homePath() + QStringLiteral("/.config/seeker/config") : configPath) {
    m_reloadDebounce.setSingleShot(true);
    m_reloadDebounce.setInterval(60);

    connect(&m_watcher, &QFileSystemWatcher::fileChanged, this, [this] { m_reloadDebounce.start(); });
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, [this] { m_reloadDebounce.start(); });
    connect(&m_reloadDebounce, &QTimer::timeout, this, &SeekerConfig::handleWatchedChange);

    if (QFileInfo::exists(m_configPath)) {
        QFile file(m_configPath);
        if (file.open(QIODevice::ReadOnly | QIODevice::Text)) {
            m_lastDiskBytes = file.readAll();
            m_data = parse(QString::fromUtf8(m_lastDiskBytes));
        }
    } else {
        // Create default config on first launch, matching macOS Seeker.
        save();
    }

    refreshWatchers();
}

void SeekerConfig::handleWatchedChange() {
    QFile file(m_configPath);
    if (!file.exists() || !file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        refreshWatchers();
        return;
    }

    const QByteArray bytes = file.readAll();
    if (bytes == m_lastDiskBytes) {
        refreshWatchers();
        return;
    }

    m_lastDiskBytes = bytes;
    Data parsed = parse(QString::fromUtf8(bytes));
    if (parsed != m_data) {
        m_data = std::move(parsed);
        emit changed();
    }
    emit reloaded();
    refreshWatchers();
}

void SeekerConfig::refreshWatchers() {
    const QFileInfo info(m_configPath);
    const QString dirPath = info.absolutePath();

    if (!m_watcher.files().isEmpty())
        m_watcher.removePaths(m_watcher.files());
    if (!m_watcher.directories().isEmpty())
        m_watcher.removePaths(m_watcher.directories());

    if (QDir(dirPath).exists())
        m_watcher.addPath(dirPath);
    if (info.exists())
        m_watcher.addPath(m_configPath);
}

SeekerConfig::Data SeekerConfig::parse(const QString &content) {
    Data cfg;
    const QStringList lines = content.split(QLatin1Char('\n'));
    for (const QString &rawLine : lines) {
        const QString line = rawLine.trimmed();
        if (line.isEmpty() || line.startsWith(QLatin1Char('#')))
            continue;
        const qsizetype eq = line.indexOf(QLatin1Char('='));
        if (eq <= 0)
            continue;
        const QString key = line.left(eq).trimmed().toLower();
        const QString val = line.mid(eq + 1).trimmed();

        if (key == QLatin1String("theme")) {
            if (!val.isEmpty())
                cfg.theme = sanitizeTheme(val);
        } else if (key == QLatin1String("font")) {
            if (!val.isEmpty())
                cfg.font = val.toLower();
        } else if (key == QLatin1String("font-size")) {
            cfg.fontSize = parseDouble(val, cfg.fontSize, 13.0, 30.0);
        } else if (key == QLatin1String("line-spacing")) {
            cfg.lineSpacing = parseDouble(val, cfg.lineSpacing, 1.2, 2.2);
        } else if (key == QLatin1String("column-width")) {
            cfg.columnWidth = parseDouble(val, cfg.columnWidth, 480.0, 1600.0);
        } else if (key == QLatin1String("paper-warmth")) {
            cfg.paperWarmth = parseDouble(val, cfg.paperWarmth, 0.0, 1.0);
        } else if (key == QLatin1String("paper-grain")) {
            cfg.paperGrain = parseDouble(val, cfg.paperGrain, 0.0, 1.0);
        } else if (key == QLatin1String("notes-folder")) {
            if (!val.isEmpty())
                cfg.notesFolder = val;
        } else if (key == QLatin1String("library-folder")) {
            if (!val.isEmpty())
                cfg.libraryFolder = val;
        } else if (key == QLatin1String("linked-books-folder")) {
            cfg.linkedBooksFolder = val;
        } else if (key == QLatin1String("last-opened-book")) {
            cfg.lastOpenedBook = val;
        } else if (key == QLatin1String("auto-save")) {
            cfg.autoSave = parseBool(val, cfg.autoSave);
        } else if (key == QLatin1String("reader-paged")) {
            cfg.readerPaged = parseBool(val, cfg.readerPaged);
        } else if (key == QLatin1String("show-bible-tab")) {
            cfg.showBibleTab = parseBool(val, cfg.showBibleTab);
        } else if (key == QLatin1String("active-mode")) {
            cfg.activeMode = sanitizeActiveMode(val);
        } else if (key == QLatin1String("show-terminal-tab")) {
            cfg.showTerminalTab = parseBool(val, cfg.showTerminalTab);
        } else if (key == QLatin1String("show-writer-tab")) {
            cfg.showWriterTab = parseBool(val, cfg.showWriterTab);
        } else if (key == QLatin1String("show-reader-tab")) {
            cfg.showReaderTab = parseBool(val, cfg.showReaderTab);
        } else if (key == QLatin1String("terminal-phosphor")) {
            cfg.terminalPhosphor = sanitizePhosphor(val);
        } else if (key == QLatin1String("crt-enabled")) {
            cfg.crtEnabled = parseBool(val, cfg.crtEnabled);
        } else if (key == QLatin1String("crt-curvature")) {
            cfg.crtCurvature = parseDouble(val, cfg.crtCurvature, 0.0, 1.0);
        } else if (key == QLatin1String("crt-scanlines")) {
            cfg.crtScanlines = parseDouble(val, cfg.crtScanlines, 0.0, 1.0);
        } else if (key == QLatin1String("crt-glow")) {
            cfg.crtGlow = parseDouble(val, cfg.crtGlow, 0.0, 1.0);
        } else if (key == QLatin1String("crt-flicker")) {
            cfg.crtFlicker = parseDouble(val, cfg.crtFlicker, 0.0, 1.0);
        } else if (key == QLatin1String("cursor-trail-enabled")) {
            cfg.cursorTrailEnabled = parseBool(val, cfg.cursorTrailEnabled);
        } else if (key == QLatin1String("cursor-trail-decay")) {
            cfg.cursorTrailDecay = parseDouble(val, cfg.cursorTrailDecay, 0.05, 0.5);
        } else if (key == QLatin1String("cursor-trail-color")) {
            cfg.cursorTrailColor = val;
        } else if (key == QLatin1String("sound-enabled")) {
            cfg.soundEnabled = parseBool(val, cfg.soundEnabled);
        } else if (key == QLatin1String("sound-volume")) {
            cfg.soundVolume = parseDouble(val, cfg.soundVolume, 0.0, 1.0);
        } else if (key == QLatin1String("bible-translation")) {
            cfg.bibleTranslation = sanitizeTranslation(val, cfg.bibleTranslation);
        } else if (key == QLatin1String("bible-secondary-translation")) {
            cfg.bibleSecondaryTranslation = sanitizeTranslation(val, cfg.bibleSecondaryTranslation);
        } else if (key == QLatin1String("bible-binding")) {
            if (!val.isEmpty())
                cfg.bibleBinding = val;
        } else if (key == QLatin1String("bible-yapp")) {
            if (!val.isEmpty())
                cfg.bibleYapp = val;
        } else if (key == QLatin1String("bible-heirloom-mode")) {
            cfg.bibleHeirloomMode = parseBool(val, cfg.bibleHeirloomMode);
        } else if (key == QLatin1String("bible-double-column")) {
            cfg.bibleDoubleColumn = parseBool(val, cfg.bibleDoubleColumn);
        } else if (key == QLatin1String("bible-paragraph-mode")) {
            cfg.bibleParagraphMode = parseBool(val, cfg.bibleParagraphMode);
        } else if (key == QLatin1String("bible-parallel-split")) {
            cfg.bibleParallelSplit = parseBool(val, cfg.bibleParallelSplit);
        } else {
            // Preserve unknown or macOS-only keys (e.g. app-icon, typewriter-model) on round-trip.
            bool updated = false;
            for (auto &pair : cfg.extraKeys) {
                if (pair.first == key) {
                    pair.second = val;
                    updated = true;
                    break;
                }
            }
            if (!updated)
                cfg.extraKeys.append({key, val});
        }
    }
    return cfg;
}

QString SeekerConfig::serializeData(const Data &d) {
    auto b = [](bool v) { return v ? QStringLiteral("true") : QStringLiteral("false"); };

    QStringList lines{
        QStringLiteral("# Seeker configuration (~/.config/seeker/config)"),
        QStringLiteral("# Ghostty-style key = value settings — edits hot-reload live"),
        QString(),
        QStringLiteral("theme = ") + d.theme,
        QStringLiteral("font = ") + d.font,
        QStringLiteral("font-size = ") + formatDouble(d.fontSize, 0),
        QStringLiteral("line-spacing = ") + formatDouble(d.lineSpacing, 2),
        QStringLiteral("column-width = ") + formatDouble(d.columnWidth, 0),
        QStringLiteral("paper-warmth = ") + formatDouble(d.paperWarmth, 2),
        QStringLiteral("paper-grain = ") + formatDouble(d.paperGrain, 2),
        QStringLiteral("notes-folder = ") + d.notesFolder,
        QStringLiteral("library-folder = ") + d.libraryFolder,
        QStringLiteral("linked-books-folder = ") + d.linkedBooksFolder,
        QStringLiteral("last-opened-book = ") + d.lastOpenedBook,
        QStringLiteral("auto-save = ") + b(d.autoSave),
        QStringLiteral("reader-paged = ") + b(d.readerPaged),
        QStringLiteral("active-mode = ") + d.activeMode,
        QStringLiteral("show-terminal-tab = ") + b(d.showTerminalTab),
        QStringLiteral("show-writer-tab = ") + b(d.showWriterTab),
        QStringLiteral("show-reader-tab = ") + b(d.showReaderTab),
        QStringLiteral("show-bible-tab = ") + b(d.showBibleTab),
        QStringLiteral("terminal-phosphor = ") + d.terminalPhosphor,
        QStringLiteral("crt-enabled = ") + b(d.crtEnabled),
        QStringLiteral("crt-curvature = ") + formatDouble(d.crtCurvature, 2),
        QStringLiteral("crt-scanlines = ") + formatDouble(d.crtScanlines, 2),
        QStringLiteral("crt-glow = ") + formatDouble(d.crtGlow, 2),
        QStringLiteral("crt-flicker = ") + formatDouble(d.crtFlicker, 2),
        QStringLiteral("cursor-trail-enabled = ") + b(d.cursorTrailEnabled),
        QStringLiteral("cursor-trail-decay = ") + formatDouble(d.cursorTrailDecay, 2),
        QStringLiteral("cursor-trail-color = ") + d.cursorTrailColor,
        QStringLiteral("sound-enabled = ") + b(d.soundEnabled),
        QStringLiteral("sound-volume = ") + formatDouble(d.soundVolume, 2),
        QStringLiteral("bible-translation = ") + d.bibleTranslation,
        QStringLiteral("bible-secondary-translation = ") + d.bibleSecondaryTranslation,
        QStringLiteral("bible-binding = ") + d.bibleBinding,
        QStringLiteral("bible-yapp = ") + d.bibleYapp,
        QStringLiteral("bible-heirloom-mode = ") + b(d.bibleHeirloomMode),
        QStringLiteral("bible-double-column = ") + b(d.bibleDoubleColumn),
        QStringLiteral("bible-paragraph-mode = ") + b(d.bibleParagraphMode),
        QStringLiteral("bible-parallel-split = ") + b(d.bibleParallelSplit),
    };

    for (const auto &pair : d.extraKeys) {
        lines << (pair.first + QStringLiteral(" = ") + pair.second);
    }

    return lines.join(QLatin1Char('\n')) + QLatin1Char('\n');
}

QString SeekerConfig::serialize() const {
    return serializeData(m_data);
}

bool SeekerConfig::loadFromString(const QString &content) {
    Data parsed = parse(content);
    if (parsed != m_data) {
        m_data = std::move(parsed);
        emit changed();
        return true;
    }
    return false;
}

bool SeekerConfig::reload() {
    QFile file(m_configPath);
    if (!file.exists() || !file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        refreshWatchers();
        return false;
    }

    const QByteArray bytes = file.readAll();
    m_lastDiskBytes = bytes;
    Data parsed = parse(QString::fromUtf8(bytes));
    const bool didChange = (parsed != m_data);
    if (didChange) {
        m_data = std::move(parsed);
        emit changed();
    }
    emit reloaded();
    refreshWatchers();
    return true;
}

bool SeekerConfig::save() {
    const QFileInfo info(m_configPath);
    if (!QDir().mkpath(info.absolutePath()))
        return false;

    QSaveFile file(m_configPath);
    file.setDirectWriteFallback(false);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Text))
        return false;

    const QByteArray bytes = serialize().toUtf8();
    if (file.write(bytes) != bytes.size()) {
        file.cancelWriting();
        return false;
    }

    if (!file.commit())
        return false;

    m_lastDiskBytes = bytes;
    refreshWatchers();
    return true;
}

void SeekerConfig::resetToDefaults() {
    Data defaults;
    if (defaults != m_data) {
        m_data = std::move(defaults);
        emit changed();
    }
}

QString SeekerConfig::resolvePath(const QString &path) const {
    if (path == QLatin1String("~"))
        return QDir::homePath();
    if (path.startsWith(QStringLiteral("~/")))
        return QDir::homePath() + path.mid(1);
    return path;
}

// --- Setters ---

void SeekerConfig::setTheme(const QString &value) {
    if (value.trimmed().isEmpty())
        return;
    const QString sanitized = sanitizeTheme(value);
    if (m_data.theme == sanitized)
        return;
    m_data.theme = sanitized;
    emit changed();
}

void SeekerConfig::setFont(const QString &value) {
    const QString lower = value.trimmed().toLower();
    if (lower.isEmpty() || m_data.font == lower)
        return;
    m_data.font = lower;
    emit changed();
}

void SeekerConfig::setFontSize(double value) {
    const double clamped = std::clamp(value, 13.0, 30.0);
    if (approxEqual(m_data.fontSize, clamped))
        return;
    m_data.fontSize = clamped;
    emit changed();
}

void SeekerConfig::setLineSpacing(double value) {
    const double clamped = std::clamp(value, 1.2, 2.2);
    if (approxEqual(m_data.lineSpacing, clamped))
        return;
    m_data.lineSpacing = clamped;
    emit changed();
}

void SeekerConfig::setColumnWidth(double value) {
    const double clamped = std::clamp(value, 480.0, 1600.0);
    if (approxEqual(m_data.columnWidth, clamped))
        return;
    m_data.columnWidth = clamped;
    emit changed();
}

void SeekerConfig::setPaperWarmth(double value) {
    const double clamped = std::clamp(value, 0.0, 1.0);
    if (approxEqual(m_data.paperWarmth, clamped))
        return;
    m_data.paperWarmth = clamped;
    emit changed();
}

void SeekerConfig::setPaperGrain(double value) {
    const double clamped = std::clamp(value, 0.0, 1.0);
    if (approxEqual(m_data.paperGrain, clamped))
        return;
    m_data.paperGrain = clamped;
    emit changed();
}

void SeekerConfig::setNotesFolder(const QString &value) {
    const QString trimmed = value.trimmed();
    if (trimmed.isEmpty() || m_data.notesFolder == trimmed)
        return;
    m_data.notesFolder = trimmed;
    emit changed();
}

void SeekerConfig::setLibraryFolder(const QString &value) {
    const QString trimmed = value.trimmed();
    if (trimmed.isEmpty() || m_data.libraryFolder == trimmed)
        return;
    m_data.libraryFolder = trimmed;
    emit changed();
}

void SeekerConfig::setLinkedBooksFolder(const QString &value) {
    const QString trimmed = value.trimmed();
    if (m_data.linkedBooksFolder == trimmed)
        return;
    m_data.linkedBooksFolder = trimmed;
    emit changed();
}

void SeekerConfig::setLastOpenedBook(const QString &value) {
    if (m_data.lastOpenedBook == value)
        return;
    m_data.lastOpenedBook = value;
    emit changed();
}

void SeekerConfig::setAutoSave(bool value) {
    if (m_data.autoSave == value)
        return;
    m_data.autoSave = value;
    emit changed();
}

void SeekerConfig::setReaderPaged(bool value) {
    if (m_data.readerPaged == value)
        return;
    m_data.readerPaged = value;
    emit changed();
}

void SeekerConfig::setShowBibleTab(bool value) {
    if (m_data.showBibleTab == value)
        return;
    m_data.showBibleTab = value;
    emit changed();
}

void SeekerConfig::setActiveMode(const QString &value) {
    const QString sanitized = sanitizeActiveMode(value);
    if (m_data.activeMode == sanitized)
        return;
    m_data.activeMode = sanitized;
    emit changed();
}

void SeekerConfig::setShowTerminalTab(bool value) {
    if (m_data.showTerminalTab == value)
        return;
    m_data.showTerminalTab = value;
    emit changed();
}

void SeekerConfig::setShowWriterTab(bool value) {
    if (m_data.showWriterTab == value)
        return;
    m_data.showWriterTab = value;
    emit changed();
}

void SeekerConfig::setShowReaderTab(bool value) {
    if (m_data.showReaderTab == value)
        return;
    m_data.showReaderTab = value;
    emit changed();
}

void SeekerConfig::setTerminalPhosphor(const QString &value) {
    const QString sanitized = sanitizePhosphor(value);
    if (m_data.terminalPhosphor == sanitized)
        return;
    m_data.terminalPhosphor = sanitized;
    emit changed();
}

void SeekerConfig::setCrtEnabled(bool value) {
    if (m_data.crtEnabled == value)
        return;
    m_data.crtEnabled = value;
    emit changed();
}

void SeekerConfig::setCrtCurvature(double value) {
    const double clamped = std::clamp(value, 0.0, 1.0);
    if (approxEqual(m_data.crtCurvature, clamped))
        return;
    m_data.crtCurvature = clamped;
    emit changed();
}

void SeekerConfig::setCrtScanlines(double value) {
    const double clamped = std::clamp(value, 0.0, 1.0);
    if (approxEqual(m_data.crtScanlines, clamped))
        return;
    m_data.crtScanlines = clamped;
    emit changed();
}

void SeekerConfig::setCrtGlow(double value) {
    const double clamped = std::clamp(value, 0.0, 1.0);
    if (approxEqual(m_data.crtGlow, clamped))
        return;
    m_data.crtGlow = clamped;
    emit changed();
}

void SeekerConfig::setCrtFlicker(double value) {
    const double clamped = std::clamp(value, 0.0, 1.0);
    if (approxEqual(m_data.crtFlicker, clamped))
        return;
    m_data.crtFlicker = clamped;
    emit changed();
}

void SeekerConfig::setCursorTrailEnabled(bool value) {
    if (m_data.cursorTrailEnabled == value)
        return;
    m_data.cursorTrailEnabled = value;
    emit changed();
}

void SeekerConfig::setCursorTrailDecay(double value) {
    const double clamped = std::clamp(value, 0.05, 0.5);
    if (approxEqual(m_data.cursorTrailDecay, clamped))
        return;
    m_data.cursorTrailDecay = clamped;
    emit changed();
}

void SeekerConfig::setCursorTrailColor(const QString &value) {
    const QString trimmed = value.trimmed();
    if (m_data.cursorTrailColor == trimmed)
        return;
    m_data.cursorTrailColor = trimmed;
    emit changed();
}

void SeekerConfig::setSoundEnabled(bool value) {
    if (m_data.soundEnabled == value)
        return;
    m_data.soundEnabled = value;
    emit changed();
}

void SeekerConfig::setSoundVolume(double value) {
    const double clamped = std::clamp(value, 0.0, 1.0);
    if (approxEqual(m_data.soundVolume, clamped))
        return;
    m_data.soundVolume = clamped;
    emit changed();
}

void SeekerConfig::setBibleTranslation(const QString &value) {
    const QString sanitized = sanitizeTranslation(value, m_data.bibleTranslation);
    if (m_data.bibleTranslation == sanitized)
        return;
    m_data.bibleTranslation = sanitized;
    emit changed();
}

void SeekerConfig::setBibleSecondaryTranslation(const QString &value) {
    const QString sanitized = sanitizeTranslation(value, m_data.bibleSecondaryTranslation);
    if (m_data.bibleSecondaryTranslation == sanitized)
        return;
    m_data.bibleSecondaryTranslation = sanitized;
    emit changed();
}

void SeekerConfig::setBibleBinding(const QString &value) {
    const QString trimmed = value.trimmed();
    if (trimmed.isEmpty() || m_data.bibleBinding == trimmed)
        return;
    m_data.bibleBinding = trimmed;
    emit changed();
}

void SeekerConfig::setBibleYapp(const QString &value) {
    const QString trimmed = value.trimmed();
    if (trimmed.isEmpty() || m_data.bibleYapp == trimmed)
        return;
    m_data.bibleYapp = trimmed;
    emit changed();
}

void SeekerConfig::setBibleHeirloomMode(bool value) {
    if (m_data.bibleHeirloomMode == value)
        return;
    m_data.bibleHeirloomMode = value;
    emit changed();
}

void SeekerConfig::setBibleDoubleColumn(bool value) {
    if (m_data.bibleDoubleColumn == value)
        return;
    m_data.bibleDoubleColumn = value;
    emit changed();
}

void SeekerConfig::setBibleParagraphMode(bool value) {
    if (m_data.bibleParagraphMode == value)
        return;
    m_data.bibleParagraphMode = value;
    emit changed();
}

void SeekerConfig::setBibleParallelSplit(bool value) {
    if (m_data.bibleParallelSplit == value)
        return;
    m_data.bibleParallelSplit = value;
    emit changed();
}

// --- Calibrated E-Ink Palettes (ported verbatim from Seeker Themes.swift) ---

QVariantList SeekerConfig::eInkThemes() const {
    static const QVariantList themes{
        makeTheme(QStringLiteral("carta-day"), QStringLiteral("Carta Day"),
                  QStringLiteral("Warm mineral-gray e-ink paper"), false, QStringLiteral("#E4E2DB"),
                  QStringLiteral("#DBD8D0"), QStringLiteral("#D7D4CB"), QStringLiteral("#C3BFB4"),
                  QStringLiteral("#1B1C19"), QStringLiteral("#5C5D57"), QStringLiteral("#2C2D29"),
                  QStringLiteral("#CAC5BA")),
        makeTheme(QStringLiteral("kindle-warm"), QStringLiteral("Kindle Warm"),
                  QStringLiteral("Sunlit ivory, warm frontlight"), false, QStringLiteral("#EAE2D0"),
                  QStringLiteral("#E1D8C3"), QStringLiteral("#DCD1BA"), QStringLiteral("#C9BDA2"),
                  QStringLiteral("#211C17"), QStringLiteral("#665C4F"), QStringLiteral("#764B22"),
                  QStringLiteral("#D5C5A8")),
        makeTheme(QStringLiteral("remarkable-matte"), QStringLiteral("reMarkable Matte"),
                  QStringLiteral("Cool tactile sketch paper"), false, QStringLiteral("#DFE0DC"),
                  QStringLiteral("#D6D8D3"), QStringLiteral("#D0D2CD"), QStringLiteral("#BABDB6"),
                  QStringLiteral("#181A18"), QStringLiteral("#575B57"), QStringLiteral("#2A2F2B"),
                  QStringLiteral("#C1C5BE")),
        makeTheme(QStringLiteral("cotton-rag"), QStringLiteral("Cotton Rag"),
                  QStringLiteral("Soft archival rag, lowest glare"), false, QStringLiteral("#E5E0D5"),
                  QStringLiteral("#DCD6C9"), QStringLiteral("#D7D0C2"), QStringLiteral("#C3BBAB"),
                  QStringLiteral("#1E1C19"), QStringLiteral("#615B52"), QStringLiteral("#48413A"),
                  QStringLiteral("#CEC6B6")),
        makeTheme(QStringLiteral("sage-stone"), QStringLiteral("Sage Stone"),
                  QStringLiteral("Green-gray mineral e-paper"), false, QStringLiteral("#DDE0D8"),
                  QStringLiteral("#D4D8CE"), QStringLiteral("#CED2C8"), QStringLiteral("#B8BEB2"),
                  QStringLiteral("#1A1D19"), QStringLiteral("#596057"), QStringLiteral("#3C4B3D"),
                  QStringLiteral("#C1C8BC")),
        makeTheme(QStringLiteral("book-paper"), QStringLiteral("Book Paper"),
                  QStringLiteral("Soft archival paperback"), false, QStringLiteral("#E3DBC9"),
                  QStringLiteral("#DAD2BF"), QStringLiteral("#D4CBB7"), QStringLiteral("#BEB49D"),
                  QStringLiteral("#23201B"), QStringLiteral("#645C50"), QStringLiteral("#5C4125"),
                  QStringLiteral("#CDC1A8")),
        makeTheme(QStringLiteral("eink-night"), QStringLiteral("E-Ink Night"),
                  QStringLiteral("Deep matte charcoal ink"), true, QStringLiteral("#1A1B19"),
                  QStringLiteral("#21221F"), QStringLiteral("#161715"), QStringLiteral("#30322D"),
                  QStringLiteral("#CCCAC2"), QStringLiteral("#88877F"), QStringLiteral("#C0B296"),
                  QStringLiteral("#353730")),
        makeTheme(QStringLiteral("amber-lamp"), QStringLiteral("Amber Lamp"),
                  QStringLiteral("Late-night warm dark ink"), true, QStringLiteral("#1B1814"),
                  QStringLiteral("#231F19"), QStringLiteral("#16130F"), QStringLiteral("#362F25"),
                  QStringLiteral("#D2C7B4"), QStringLiteral("#908270"), QStringLiteral("#D09A5A"),
                  QStringLiteral("#3A3125")),
    };
    return themes;
}

QVariantMap SeekerConfig::currentThemeMap() const {
    const QString key = m_data.theme.trimmed().toLower();
    const QVariantList all = eInkThemes();
    for (const QVariant &entry : all) {
        const QVariantMap map = entry.toMap();
        if (map.value(QStringLiteral("id")).toString().toLower() == key
            || map.value(QStringLiteral("name")).toString().toLower() == key) {
            return map;
        }
    }
    return all.constFirst().toMap();
}

QVariantList SeekerConfig::terminalPhosphors() const {
    static const QVariantList phosphors{
        makePhosphor(QStringLiteral("p3Amber"), QStringLiteral("P3 Amber"), QStringLiteral("#0D0A06"),
                     QStringLiteral("#FFB000"), QStringLiteral("#A67214"), QStringLiteral("#16110A"),
                     QStringLiteral("#3A2A10"), QStringLiteral("#4D3608"), QStringLiteral("#FF9E00")),
        makePhosphor(QStringLiteral("p31Green"), QStringLiteral("Phosphor Green (P31)"), QStringLiteral("#070D08"),
                     QStringLiteral("#4AF668"), QStringLiteral("#27893A"), QStringLiteral("#0E1710"),
                     QStringLiteral("#1A3A20"), QStringLiteral("#184D24"), QStringLiteral("#33FF55")),
        makePhosphor(QStringLiteral("p1PaperWhite"), QStringLiteral("Paper White (P4)"), QStringLiteral("#0D0E10"),
                     QStringLiteral("#E8E6DC"), QStringLiteral("#8D8B83"), QStringLiteral("#15171A"),
                     QStringLiteral("#2B2E33"), QStringLiteral("#32353B"), QStringLiteral("#F2F0E6")),
    };
    return phosphors;
}

QVariantMap SeekerConfig::currentPhosphorMap() const {
    const QString key = m_data.terminalPhosphor.trimmed().toLower();
    const QVariantList all = terminalPhosphors();
    for (const QVariant &entry : all) {
        const QVariantMap map = entry.toMap();
        if (map.value(QStringLiteral("id")).toString().toLower() == key)
            return map;
    }
    return all.constFirst().toMap();
}
