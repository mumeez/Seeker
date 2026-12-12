#include "backend.h"

#include <QDir>
#include <QFileInfo>
#include <QFontDatabase>
#include <QGuiApplication>
#include <QQuickTextDocument>
#include <QQuickWindow>
#include <QSGRendererInterface>
#include <QStandardPaths>
#include <QTimer>

#include "markdownhighlighter.h"
#include "portalfilepicker.h"

Backend::Backend(const QString &configPath,
                 const QString &dataRoot,
                 std::unique_ptr<FilePicker> picker,
                 QObject *parent)
    : QObject(parent),
      m_picker(picker ? std::move(picker) : std::make_unique<PortalFilePicker>()),
      m_installedFamilies(QFontDatabase::families()),
      m_customDataRoot(!dataRoot.isEmpty()) {
    const QString platform = QGuiApplication::platformName();
    const QString quickBackend = qEnvironmentVariable("QT_QUICK_BACKEND");
    m_shadersSupported = (platform != QLatin1String("offscreen"))
                         && (quickBackend.compare(QLatin1String("software"), Qt::CaseInsensitive) != 0)
                         && (QQuickWindow::graphicsApi() != QSGRendererInterface::Software);

    m_monoFont = pickBestFamily(
        {QStringLiteral("iA Writer Mono S"),
         QStringLiteral("JetBrainsMono Nerd Font"),
         QStringLiteral("JetBrains Mono"),
         QStringLiteral("Adwaita Mono"),
         QStringLiteral("Fira Code"),
         QStringLiteral("Liberation Mono"),
         QStringLiteral("DejaVu Sans Mono")},
        QStringLiteral("monospace"));

    m_config = new SeekerConfig(configPath, this);

    const QString notesDir = m_customDataRoot
                                 ? QDir(dataRoot).filePath(QStringLiteral("Notes"))
                                 : m_config->resolvePath(m_config->notesFolder());
    const QString libraryDir = m_customDataRoot
                                   ? QDir(dataRoot).filePath(QStringLiteral("Library"))
                                   : m_config->resolvePath(m_config->libraryFolder());
    const QString linkedDir = m_customDataRoot
                                  ? QString()
                                  : m_config->resolvePath(m_config->linkedBooksFolder());
    const QString bibleDir = m_customDataRoot ? dataRoot : QString();

    m_notes = new NoteManager(notesDir, this);
    m_library = new LibraryManager(libraryDir, linkedDir, this);
    m_bible = new BibleManager(bibleDir, this);
    m_audio = new AudioEngine(this);

    syncFromConfig();

    // Restore last opened book metadata if available.
    if (!m_config->lastOpenedBook().isEmpty()) {
        // Keep library grid ready; user can one-click Continue Reading.
    }

    connect(m_config, &SeekerConfig::changed, this, [this]() {
        syncFromConfig();
        emit fontChanged();
    });
    connect(m_config, &SeekerConfig::reloaded, this, [this]() {
        syncFromConfig();
        emit fontChanged();
        showStatus(tr("Reloaded ~/.config/seeker/config"));
    });

    connect(m_library, &LibraryManager::activeBookChanged, this, [this]() {
        const QString id = m_library->activeBookId();
        if (!id.isEmpty() && id != m_config->lastOpenedBook()) {
            m_config->setLastOpenedBook(id);
        }
    });

    connect(m_notes, &NoteManager::noteSaved, this, [this](const QString &path) {
        showStatus(tr("Saved %1").arg(QFileInfo(path).fileName()));
    });
}

void Backend::syncFromConfig() {
    if (!m_customDataRoot) {
        const QString notesDir = m_config->resolvePath(m_config->notesFolder());
        if (m_notes->notesDirectory() != notesDir)
            m_notes->setNotesDirectory(notesDir);

        const QString libDir = m_config->resolvePath(m_config->libraryFolder());
        const QString linkedDir = m_config->resolvePath(m_config->linkedBooksFolder());
        if (m_library->libraryDir() != libDir || m_library->linkedDir() != linkedDir)
            m_library->setDirectories(libDir, linkedDir);
    }

    m_notes->setAutoSave(m_config->autoSave());
    m_audio->setEnabled(m_config->soundEnabled());
    m_audio->setVolume(m_config->soundVolume());

    if (m_bible->currentTranslation() != m_config->bibleTranslation())
        m_bible->setTranslation(m_config->bibleTranslation());
    if (m_bible->secondaryTranslation() != m_config->bibleSecondaryTranslation())
        m_bible->setSecondaryTranslation(m_config->bibleSecondaryTranslation());
}

QString Backend::pickBestFamily(const QStringList &candidates, const QString &fallback) const {
    for (const QString &candidate : candidates) {
        for (const QString &installed : m_installedFamilies) {
            if (installed.compare(candidate, Qt::CaseInsensitive) == 0)
                return installed;
        }
    }
    return fallback;
}

QString Backend::resolveFontFamily(const QString &fontKey) const {
    const QString key = fontKey.trimmed().toLower();
    if (key == QStringLiteral("mono") || key == QStringLiteral("menlo")) {
        return m_monoFont;
    }
    if (key == QStringLiteral("mono-nerd") || key == QStringLiteral("nerd")) {
        return pickBestFamily(
            {QStringLiteral("JetBrainsMono Nerd Font"), QStringLiteral("JetBrainsMonoNL Nerd Font"),
             QStringLiteral("JetBrainsMono Nerd Font Mono"), QStringLiteral("JetBrains Mono"),
             QStringLiteral("FiraCode Nerd Font")},
            m_monoFont);
    }
    if (key == QStringLiteral("sans")) {
        return pickBestFamily(
            {QStringLiteral("Inter"), QStringLiteral("Noto Sans"), QStringLiteral("Liberation Sans"),
             QStringLiteral("DejaVu Sans")},
            QStringLiteral("sans-serif"));
    }
    if (key == QStringLiteral("baskerville")) {
        return pickBestFamily(
            {QStringLiteral("Libre Baskerville"), QStringLiteral("Baskerville"),
             QStringLiteral("EB Garamond"), QStringLiteral("Liberation Serif"), QStringLiteral("Noto Serif")},
            QStringLiteral("serif"));
    }
    if (key == QStringLiteral("georgia")) {
        return pickBestFamily(
            {QStringLiteral("Georgia"), QStringLiteral("Literata"), QStringLiteral("Liberation Serif"),
             QStringLiteral("Noto Serif")},
            QStringLiteral("serif"));
    }
    if (key == QStringLiteral("iowan")) {
        return pickBestFamily(
            {QStringLiteral("Iowan Old Style"), QStringLiteral("Crimson Pro"), QStringLiteral("BitStream Charter"),
             QStringLiteral("Liberation Serif"), QStringLiteral("Noto Serif")},
            QStringLiteral("serif"));
    }
    if (key == QStringLiteral("new-york")) {
        return pickBestFamily(
            {QStringLiteral("New York"), QStringLiteral("Newsreader"), QStringLiteral("Noto Serif"),
             QStringLiteral("Liberation Serif")},
            QStringLiteral("serif"));
    }
    // Default ("charter")
    return pickBestFamily(
        {QStringLiteral("Charter"), QStringLiteral("Bitstream Charter"), QStringLiteral("Literata"),
         QStringLiteral("Liberation Serif"), QStringLiteral("Noto Serif")},
        QStringLiteral("serif"));
}

void Backend::styleMarkdown(QObject *textDocument, const QColor &ink, const QColor &accent,
                            const QColor &muted)
{
    auto *quickDocument = qobject_cast<QQuickTextDocument *>(textDocument);
    if (!quickDocument || !quickDocument->textDocument())
        return;
    QTextDocument *document = quickDocument->textDocument();
    auto *highlighter = document->findChild<MarkdownHighlighter *>(QString(), Qt::FindDirectChildrenOnly);
    if (!highlighter)
        highlighter = new MarkdownHighlighter(document);
    highlighter->setColors(ink, accent, muted);
}

QString Backend::readingFontFamily() const {
    return resolveFontFamily(m_config->font());
}

QVariantList Backend::availableFonts() const {
    return {
        QVariantMap{{QStringLiteral("id"), QStringLiteral("charter")},
                    {QStringLiteral("name"), QStringLiteral("Charter / Serif")},
                    {QStringLiteral("family"), resolveFontFamily(QStringLiteral("charter"))}},
        QVariantMap{{QStringLiteral("id"), QStringLiteral("baskerville")},
                    {QStringLiteral("name"), QStringLiteral("Baskerville")},
                    {QStringLiteral("family"), resolveFontFamily(QStringLiteral("baskerville"))}},
        QVariantMap{{QStringLiteral("id"), QStringLiteral("georgia")},
                    {QStringLiteral("name"), QStringLiteral("Georgia")},
                    {QStringLiteral("family"), resolveFontFamily(QStringLiteral("georgia"))}},
        QVariantMap{{QStringLiteral("id"), QStringLiteral("new-york")},
                    {QStringLiteral("name"), QStringLiteral("Editorial Serif")},
                    {QStringLiteral("family"), resolveFontFamily(QStringLiteral("new-york"))}},
        QVariantMap{{QStringLiteral("id"), QStringLiteral("mono")},
                    {QStringLiteral("name"), QStringLiteral("Terminal Mono")},
                    {QStringLiteral("family"), resolveFontFamily(QStringLiteral("mono"))}},
        QVariantMap{{QStringLiteral("id"), QStringLiteral("mono-nerd")},
                    {QStringLiteral("name"), QStringLiteral("JetBrains Nerd Font")},
                    {QStringLiteral("family"), resolveFontFamily(QStringLiteral("mono-nerd"))}},
        QVariantMap{{QStringLiteral("id"), QStringLiteral("sans")},
                    {QStringLiteral("name"), QStringLiteral("Clean Sans")},
                    {QStringLiteral("family"), resolveFontFamily(QStringLiteral("sans"))}}
    };
}

bool Backend::blenderAssetsInstalled() const {
    const QString userDir = QDir::homePath() + QStringLiteral("/.local/share/seeker/assets/blender");
    return QFileInfo::exists(userDir + QStringLiteral("/leather_pebble_normal.png"))
           || QFileInfo::exists(userDir + QStringLiteral("/desk_eink_black_paper.png"));
}

void Backend::showStatus(const QString &message) {
    if (m_statusMessage == message)
        return;
    m_statusMessage = message;
    emit statusMessageChanged();
}

void Backend::clearStatus() {
    showStatus(QString());
}

void Backend::reloadConfig() {
    m_config->reload();
}

void Backend::openFileArgument(const QString &filePath) {
    if (filePath.isEmpty())
        return;
    const QFileInfo fi(filePath);
    if (!fi.exists() || !fi.isFile())
        return;

    const QString ext = fi.suffix().toLower();
    if (ext == QStringLiteral("epub") || ext == QStringLiteral("pdf")) {
        const QString id = m_library->importFile(fi.absoluteFilePath());
        if (!id.isEmpty()) {
            m_library->openBook(id);
            m_config->setActiveMode(QStringLiteral("reader"));
        }
    } else {
        if (m_notes->openNote(fi.absoluteFilePath())) {
            if (m_config->activeMode() != QStringLiteral("terminal")
                && m_config->activeMode() != QStringLiteral("writer")) {
                m_config->setActiveMode(QStringLiteral("terminal"));
            }
        }
    }
}

void Backend::openNoteDialog() {
    FilePicker::Request req;
    req.title = tr("Open Markdown Note");
    req.acceptLabel = tr("Open");
    req.currentFolder = m_notes->notesDirectory();
    req.filters = {{tr("Markdown & Text"), {QStringLiteral("*.md"), QStringLiteral("*.markdown"), QStringLiteral("*.txt")}},
                   {tr("All Files"), {QStringLiteral("*")}}};
    m_picker->openFile(req, [this](const QStringList &paths) {
        if (!paths.isEmpty()) {
            if (m_notes->openNote(paths.constFirst())) {
                showStatus(tr("Opened %1").arg(QFileInfo(paths.constFirst()).fileName()));
            }
        }
    });
}

void Backend::saveNoteAsDialog() {
    FilePicker::Request req;
    req.title = tr("Save Note As");
    req.acceptLabel = tr("Save");
    req.currentFolder = m_notes->notesDirectory();
    req.currentName = m_notes->currentTitle().isEmpty()
                          ? QStringLiteral("note.md")
                          : (m_notes->currentTitle() + QStringLiteral(".md"));
    req.filters = {{tr("Markdown"), {QStringLiteral("*.md")}},
                   {tr("Plain Text"), {QStringLiteral("*.txt")}}};
    m_picker->saveFile(req, [this](const QStringList &paths) {
        if (!paths.isEmpty()) {
            m_notes->saveAs(paths.constFirst());
        }
    });
}

void Backend::importBookFileDialog() {
    FilePicker::Request req;
    req.title = tr("Import E-Books");
    req.acceptLabel = tr("Import");
    req.multiple = true;
    req.currentFolder = QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation);
    req.filters = {{tr("E-Books (EPUB, PDF, TXT, MD)"),
                    {QStringLiteral("*.epub"), QStringLiteral("*.pdf"), QStringLiteral("*.txt"), QStringLiteral("*.md")}},
                   {tr("All Files"), {QStringLiteral("*")}}};
    m_picker->openFile(req, [this](const QStringList &paths) {
        int imported = 0;
        QString lastId;
        for (const QString &p : paths) {
            const QString id = m_library->importFile(p);
            if (!id.isEmpty()) {
                ++imported;
                lastId = id;
            }
        }
        if (imported == 1 && !lastId.isEmpty()) {
            m_library->openBook(lastId);
            showStatus(tr("Imported book"));
        } else if (imported > 1) {
            showStatus(tr("Imported %1 books").arg(imported));
        }
    });
}

void Backend::importBookFolderDialog() {
    FilePicker::Request req;
    req.title = tr("Import E-Book Folder");
    req.acceptLabel = tr("Import Folder");
    req.currentFolder = QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation);
    m_picker->openDirectory(req, [this](const QStringList &paths) {
        if (!paths.isEmpty()) {
            const int count = m_library->importFolder(paths.constFirst());
            showStatus(tr("Imported %1 books from folder").arg(count));
        }
    });
}

void Backend::linkBookFolderDialog() {
    FilePicker::Request req;
    req.title = tr("Link E-Book Folder");
    req.acceptLabel = tr("Link Folder");
    req.currentFolder = m_config->linkedBooksFolder().isEmpty()
                            ? QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation)
                            : m_config->resolvePath(m_config->linkedBooksFolder());
    m_picker->openDirectory(req, [this](const QStringList &paths) {
        if (!paths.isEmpty()) {
            m_config->setLinkedBooksFolder(paths.constFirst());
            showStatus(tr("Linked folder: %1").arg(paths.constFirst()));
        }
    });
}

void Backend::setShadersSupported(bool supported) {
    if (m_shadersSupported == supported)
        return;
    m_shadersSupported = supported;
    emit shadersSupportedChanged();
}

void Backend::exportAnnotationsDialog() {
    if (!m_library->hasActiveBook())
        return;
    FilePicker::Request req;
    req.title = tr("Export Book Notes to Markdown");
    req.acceptLabel = tr("Export");
    req.currentFolder = m_notes->notesDirectory();
    req.currentName = m_library->activeBook().value(QStringLiteral("title")).toString()
                      + QStringLiteral(" - Notes.md");
    req.filters = {{tr("Markdown"), {QStringLiteral("*.md")}}};
    m_picker->saveFile(req, [this](const QStringList &paths) {
        if (!paths.isEmpty()) {
            m_library->exportAnnotationsToMarkdown(paths.constFirst());
            showStatus(tr("Exported notes to %1").arg(QFileInfo(paths.constFirst()).fileName()));
        }
    });
}
