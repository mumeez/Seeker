#include "notemanager.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QRegularExpression>
#include <QSaveFile>
#include <algorithm>

#include <md4c-html.h>

namespace {

void mdHtmlCallback(const MD_CHAR *chunk, MD_SIZE size, void *userdata) {
    auto *out = static_cast<QByteArray *>(userdata);
    out->append(chunk, static_cast<qsizetype>(size));
}

bool isSupportedExtension(const QString &ext) {
    const QString lower = ext.toLower();
    return lower == QLatin1String("md") || lower == QLatin1String("markdown") || lower == QLatin1String("txt");
}

} // namespace

QVariantMap NoteManager::NoteEntry::toVariantMap() const {
    return QVariantMap{
        {QStringLiteral("path"), path},
        {QStringLiteral("name"), name},
        {QStringLiteral("title"), title},
        {QStringLiteral("preview"), preview},
        {QStringLiteral("wordCount"), wordCount},
        {QStringLiteral("modifiedIso"), modifiedIso},
    };
}

NoteManager::NoteManager(const QString &notesDirectory, QObject *parent)
    : QObject(parent),
      m_notesDirectory(resolveDirectory(notesDirectory.isEmpty() ? QStringLiteral("~/Documents/Seeker/Notes")
                                                                 : notesDirectory)) {
    m_autoSaveTimer.setSingleShot(true);
    m_autoSaveTimer.setInterval(1200);
    connect(&m_autoSaveTimer, &QTimer::timeout, this, [this] {
        if (!m_autoSave || !dirty())
            return;
        if (!m_currentPath.isEmpty() || !m_content.trimmed().isEmpty()) {
            saveCurrent();
        }
    });

    refreshNotes();
}

QString NoteManager::resolveDirectory(const QString &path) {
    QString resolved = path.trimmed();
    if (resolved == QLatin1String("~")) {
        resolved = QDir::homePath();
    } else if (resolved.startsWith(QStringLiteral("~/"))) {
        resolved = QDir::homePath() + resolved.mid(1);
    }
    return QDir::cleanPath(resolved);
}

void NoteManager::setNotesDirectory(const QString &path) {
    const QString resolved = resolveDirectory(path);
    if (resolved.isEmpty() || resolved == m_notesDirectory)
        return;
    m_notesDirectory = resolved;
    emit notesDirectoryChanged();
    refreshNotes();
}

void NoteManager::setSearchQuery(const QString &query) {
    if (m_searchQuery == query)
        return;
    m_searchQuery = query;
    emit searchQueryChanged();
    rebuildFilteredNotes();
}

void NoteManager::setAutoSave(bool enabled) {
    if (m_autoSave == enabled)
        return;
    m_autoSave = enabled;
    if (!m_autoSave)
        m_autoSaveTimer.stop();
    emit autoSaveChanged();
}

void NoteManager::setAutoSaveIntervalMs(int ms) {
    m_autoSaveTimer.setInterval(std::max(10, ms));
}

void NoteManager::setError(const QString &error) {
    if (m_lastError == error)
        return;
    m_lastError = error;
    emit lastErrorChanged();
}

int NoteManager::countWords(const QString &text) {
    int count = 0;
    bool inWord = false;
    for (const QChar ch : text) {
        if (ch.isSpace()) {
            inWord = false;
        } else if (!inWord) {
            inWord = true;
            ++count;
        }
    }
    return count;
}

QString NoteManager::deriveTitle(const QString &content, const QString &fallbackName) {
    const QStringList lines = content.split(QLatin1Char('\n'));
    static const QRegularExpression atxHeading(QStringLiteral("^\\s{0,3}#{1,6}\\s+(.+?)(?:\\s+#+\\s*)?$"));

    // Prefer first ATX heading if present.
    for (const QString &line : lines) {
        const QString trimmed = line.trimmed();
        if (trimmed.isEmpty())
            continue;
        const auto match = atxHeading.match(line);
        if (match.hasMatch())
            return match.captured(1).trimmed();
        break;
    }

    // Fall back to first non-empty line, then filename, then Untitled.
    for (const QString &line : lines) {
        const QString trimmed = line.trimmed();
        if (!trimmed.isEmpty()) {
            QString clean = trimmed;
            while (clean.startsWith(QLatin1Char('#')))
                clean.remove(0, 1);
            clean = clean.trimmed();
            if (!clean.isEmpty())
                return clean.left(80);
        }
    }

    if (!fallbackName.isEmpty())
        return fallbackName;
    return QStringLiteral("Untitled");
}

QString NoteManager::derivePreview(const QString &content) {
    const QStringList lines = content.split(QLatin1Char('\n'));
    QString firstNonEmpty;
    bool skippedHeading = false;

    for (const QString &line : lines) {
        const QString trimmed = line.trimmed();
        if (trimmed.isEmpty())
            continue;
        if (firstNonEmpty.isEmpty())
            firstNonEmpty = trimmed;
        if (!skippedHeading && trimmed.startsWith(QLatin1Char('#'))) {
            skippedHeading = true;
            continue;
        }
        return trimmed.left(120);
    }

    return firstNonEmpty.left(120);
}

QString NoteManager::sanitizeFilename(const QString &title) {
    QString out;
    out.reserve(title.size());
    for (const QChar ch : title.trimmed()) {
        if (ch == QLatin1Char('/') || ch == QLatin1Char('\\') || ch == QLatin1Char(':') || ch == QLatin1Char('*')
            || ch == QLatin1Char('?') || ch == QLatin1Char('"') || ch == QLatin1Char('<') || ch == QLatin1Char('>')
            || ch == QLatin1Char('|') || ch.unicode() < 32) {
            out.append(QLatin1Char('-'));
        } else {
            out.append(ch);
        }
    }
    out = out.trimmed();
    while (out.startsWith(QLatin1Char('.')))
        out.remove(0, 1);
    out = out.left(80).trimmed();
    return out;
}

void NoteManager::recomputeMetrics() {
    m_wordCount = countWords(m_content);
    m_lineCount = m_content.isEmpty() ? 0 : static_cast<int>(m_content.count(QLatin1Char('\n'))) + 1;
    m_htmlCacheValid = false;
    m_outlineCacheValid = false;
}

void NoteManager::setContent(const QString &text) {
    if (m_content == text)
        return;

    const bool wasDirty = dirty();
    const QString oldTitle = m_currentTitle;

    m_content = text;
    recomputeMetrics();

    const QString fallbackName = m_currentPath.isEmpty() ? QString() : QFileInfo(m_currentPath).completeBaseName();
    m_currentTitle = deriveTitle(m_content, fallbackName);

    emit contentChanged();
    if (m_currentTitle != oldTitle)
        emit currentNoteChanged();
    if (dirty() != wasDirty)
        emit dirtyChanged();

    if (m_autoSave && dirty() && (!m_currentPath.isEmpty() || !m_content.trimmed().isEmpty())) {
        m_autoSaveTimer.start();
    } else if (!dirty()) {
        m_autoSaveTimer.stop();
    }
}

QString NoteManager::renderMarkdownToHtml(const QString &markdown) {
    if (markdown.isEmpty())
        return QString();

    const QByteArray input = markdown.toUtf8();
    QByteArray output;
    output.reserve(input.size() * 2);

    const unsigned parserFlags
        = MD_FLAG_TABLES | MD_FLAG_STRIKETHROUGH | MD_FLAG_TASKLISTS | MD_FLAG_PERMISSIVEAUTOLINKS;
    const unsigned rendererFlags = MD_HTML_FLAG_SKIP_UTF8_BOM;

    const int rc = md_html(input.constData(), static_cast<MD_SIZE>(input.size()), &mdHtmlCallback, &output, parserFlags,
                           rendererFlags);
    if (rc != 0)
        return QString();

    return QString::fromUtf8(output);
}

QVariantList NoteManager::extractOutline(const QString &markdown) {
    QVariantList result;
    if (markdown.isEmpty())
        return result;

    static const QRegularExpression fenceRe(QStringLiteral("^\\s{0,3}(`{3,}|~{3,})"));
    static const QRegularExpression headingRe(QStringLiteral("^\\s{0,3}(#{1,6})(?:[ \\t]+(.*))?$"));
    static const QRegularExpression trailingHashesRe(QStringLiteral("[ \\t]+#+[ \\t]*$"));

    const QStringList lines = markdown.split(QLatin1Char('\n'));
    bool inFence = false;
    QChar fenceChar;
    qsizetype fenceLen = 0;

    for (int i = 0; i < lines.size(); ++i) {
        const QString &line = lines.at(i);
        const auto fenceMatch = fenceRe.match(line);
        if (fenceMatch.hasMatch()) {
            const QString marker = fenceMatch.captured(1);
            if (!inFence) {
                inFence = true;
                fenceChar = marker.at(0);
                fenceLen = marker.size();
            } else if (marker.at(0) == fenceChar && marker.size() >= fenceLen
                       && line.mid(fenceMatch.capturedEnd()).trimmed().isEmpty()) {
                inFence = false;
            }
            continue;
        }
        if (inFence)
            continue;

        const auto match = headingRe.match(line);
        if (match.hasMatch()) {
            const int level = static_cast<int>(match.captured(1).size());
            QString text = match.captured(2).trimmed();
            text.remove(trailingHashesRe);
            text = text.trimmed();
            if (!text.isEmpty()) {
                result.append(QVariantMap{
                    {QStringLiteral("level"), level},
                    {QStringLiteral("text"), text},
                    {QStringLiteral("line"), i},
                });
            }
        }
    }

    return result;
}

QString NoteManager::renderedHtml() const {
    if (!m_htmlCacheValid) {
        m_htmlCache = renderMarkdownToHtml(m_content);
        m_htmlCacheValid = true;
    }
    return m_htmlCache;
}

QVariantList NoteManager::outline() const {
    if (!m_outlineCacheValid) {
        m_outlineCache = extractOutline(m_content);
        m_outlineCacheValid = true;
    }
    return m_outlineCache;
}

void NoteManager::newNote() {
    m_autoSaveTimer.stop();
    // Flush the pending autosave first: the timer is the only other writer, so
    // starting a new note would otherwise drop up to one interval of typing.
    if (dirty() && (!m_currentPath.isEmpty() || !m_content.trimmed().isEmpty()))
        saveCurrent();
    const bool wasDirty = dirty();
    const bool hadContent = !m_content.isEmpty();
    const bool hadPathOrTitle = !m_currentPath.isEmpty() || m_currentTitle != QLatin1String("Untitled");

    m_currentPath.clear();
    m_content.clear();
    m_lastSavedContent.clear();
    m_currentTitle = QStringLiteral("Untitled");
    recomputeMetrics();
    setError(QString());

    if (hadContent)
        emit contentChanged();
    if (hadPathOrTitle)
        emit currentNoteChanged();
    if (wasDirty)
        emit dirtyChanged();
}

bool NoteManager::openNote(const QString &path) {
    m_autoSaveTimer.stop();
    const QString cleaned = QDir::cleanPath(path);
    // Flush the pending autosave before the open replaces the buffer.
    if (cleaned != m_currentPath && dirty() && (!m_currentPath.isEmpty() || !m_content.trimmed().isEmpty()))
        saveCurrent();
    QFile file(cleaned);
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        setError(QStringLiteral("Unable to open note: ") + file.errorString());
        return false;
    }

    const QString text = QString::fromUtf8(file.readAll());
    const bool wasDirty = dirty();

    m_currentPath = cleaned;
    m_content = text;
    m_lastSavedContent = text;
    m_currentTitle = deriveTitle(m_content, QFileInfo(cleaned).completeBaseName());
    recomputeMetrics();
    setError(QString());

    emit contentChanged();
    emit currentNoteChanged();
    if (wasDirty)
        emit dirtyChanged();
    return true;
}

bool NoteManager::writeAtomic(const QString &path, const QString &text) {
    const QFileInfo info(path);
    if (!QDir().mkpath(info.absolutePath())) {
        setError(QStringLiteral("Unable to create directory: ") + info.absolutePath());
        return false;
    }

    QSaveFile file(path);
    file.setDirectWriteFallback(false);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Text)) {
        setError(QStringLiteral("Unable to open file for saving: ") + file.errorString());
        return false;
    }

    const QByteArray utf8 = text.toUtf8();
    if (file.write(utf8) != utf8.size()) {
        file.cancelWriting();
        setError(QStringLiteral("Unable to write note: ") + file.errorString());
        return false;
    }

    if (!file.commit()) {
        setError(QStringLiteral("Unable to commit note: ") + file.errorString());
        return false;
    }

    setError(QString());
    return true;
}

bool NoteManager::saveCurrent() {
    m_autoSaveTimer.stop();

    QString targetPath = m_currentPath;
    if (targetPath.isEmpty()) {
        if (!QDir().mkpath(m_notesDirectory)) {
            setError(QStringLiteral("Unable to create notes directory: ") + m_notesDirectory);
            return false;
        }
        const QString sanitized = sanitizeFilename(m_currentTitle);
        const QString baseName
            = (sanitized.isEmpty() || sanitized == QLatin1String("Untitled"))
                  ? QStringLiteral("Note-") + QDateTime::currentDateTime().toString(QStringLiteral("yyyyMMdd-HHmmss"))
                  : sanitized;

        targetPath = QDir(m_notesDirectory).filePath(baseName + QStringLiteral(".md"));
        int counter = 2;
        while (QFileInfo::exists(targetPath)) {
            targetPath = QDir(m_notesDirectory)
                             .filePath(baseName + QStringLiteral(" ") + QString::number(counter) + QStringLiteral(".md"));
            ++counter;
        }
    }

    return saveAs(targetPath);
}

bool NoteManager::saveAs(const QString &path) {
    m_autoSaveTimer.stop();
    const QString cleaned = QDir::cleanPath(path);
    if (cleaned.isEmpty())
        return false;

    if (!writeAtomic(cleaned, m_content))
        return false;

    const bool wasDirty = dirty();
    const bool pathChanged = (m_currentPath != cleaned);
    const QString oldTitle = m_currentTitle;

    m_currentPath = cleaned;
    m_lastSavedContent = m_content;
    m_currentTitle = deriveTitle(m_content, QFileInfo(cleaned).completeBaseName());

    if (pathChanged || m_currentTitle != oldTitle)
        emit currentNoteChanged();
    if (wasDirty)
        emit dirtyChanged();

    refreshNotes();
    emit noteSaved(m_currentPath);
    return true;
}

bool NoteManager::deleteNote(const QString &path) {
    const QString cleaned = QDir::cleanPath(path);
    if (cleaned.isEmpty() || !QFileInfo::exists(cleaned))
        return false;

    if (!QFile::remove(cleaned)) {
        setError(QStringLiteral("Unable to delete note: ") + cleaned);
        return false;
    }

    if (cleaned == m_currentPath) {
        // The file is gone: drop the path so flushing on newNote cannot
        // recreate the note that was just deleted.
        m_currentPath.clear();
        m_lastSavedContent = m_content;
        newNote();
    }

    refreshNotes();
    return true;
}

void NoteManager::refreshNotes() {
    m_entries.clear();
    m_notesList.clear();

    QDir dir(m_notesDirectory);
    if (dir.exists()) {
        const QFileInfoList files = dir.entryInfoList(QDir::Files | QDir::Readable, QDir::NoSort);
        for (const QFileInfo &info : files) {
            if (info.fileName().startsWith(QLatin1Char('.')))
                continue;
            if (!isSupportedExtension(info.suffix()))
                continue;

            QFile file(info.absoluteFilePath());
            QString text;
            if (file.open(QIODevice::ReadOnly | QIODevice::Text))
                text = QString::fromUtf8(file.readAll());

            NoteEntry entry;
            entry.path = QDir::cleanPath(info.absoluteFilePath());
            entry.name = info.completeBaseName();
            entry.title = deriveTitle(text, entry.name);
            entry.preview = derivePreview(text);
            entry.wordCount = countWords(text);
            entry.modified = info.lastModified();
            entry.modifiedIso = entry.modified.toUTC().toString(Qt::ISODate);
            entry.fullContent = text;
            m_entries.append(std::move(entry));
        }

        std::sort(m_entries.begin(), m_entries.end(), [](const NoteEntry &a, const NoteEntry &b) {
            if (a.modified != b.modified)
                return a.modified > b.modified;
            return a.path < b.path;
        });

        m_notesList.reserve(m_entries.size());
        for (const NoteEntry &entry : m_entries)
            m_notesList.append(entry.toVariantMap());
    }

    emit notesChanged();
    rebuildFilteredNotes();
}

void NoteManager::rebuildFilteredNotes() {
    const QString needle = m_searchQuery.trimmed();
    if (needle.isEmpty()) {
        m_filteredNotesList = m_notesList;
    } else {
        m_filteredNotesList.clear();
        for (const NoteEntry &entry : m_entries) {
            if (entry.title.contains(needle, Qt::CaseInsensitive) || entry.name.contains(needle, Qt::CaseInsensitive)
                || entry.fullContent.contains(needle, Qt::CaseInsensitive)) {
                m_filteredNotesList.append(entry.toVariantMap());
            }
        }
    }
    emit filteredNotesChanged();
}

bool NoteManager::toggleCheckboxAtLine(int line) {
    if (line < 0)
        return false;

    QStringList lines = m_content.split(QLatin1Char('\n'));
    if (line >= lines.size())
        return false;

    static const QRegularExpression checkboxRe(QStringLiteral("^(\\s*(?:[-*+]|\\d+\\.)\\s+\\[)([ xX])(\\].*)$"));
    const auto match = checkboxRe.match(lines.at(line));
    if (!match.hasMatch())
        return false;

    const QString state = match.captured(2);
    const QString nextState = (state == QLatin1String(" ")) ? QStringLiteral("x") : QStringLiteral(" ");
    lines[line] = match.captured(1) + nextState + match.captured(3);
    setContent(lines.join(QLatin1Char('\n')));
    return true;
}

bool NoteManager::indentLine(int line, bool outdent) {
    if (line < 0)
        return false;

    QStringList lines = m_content.split(QLatin1Char('\n'));
    if (line >= lines.size())
        return false;

    QString &target = lines[line];
    if (!outdent) {
        target.prepend(QStringLiteral("  "));
        setContent(lines.join(QLatin1Char('\n')));
        return true;
    }

    if (target.startsWith(QLatin1Char('\t'))) {
        target.remove(0, 1);
    } else if (target.startsWith(QStringLiteral("  "))) {
        target.remove(0, 2);
    } else if (target.startsWith(QLatin1Char(' '))) {
        target.remove(0, 1);
    } else {
        return false;
    }

    setContent(lines.join(QLatin1Char('\n')));
    return true;
}

QVariantMap NoteManager::wrapSelection(int start, int end, const QString &prefix, const QString &suffix) {
    const int len = static_cast<int>(m_content.size());
    int s = std::clamp(start, 0, len);
    int e = std::clamp(end, 0, len);
    if (s > e)
        std::swap(s, e);

    const QString selected = m_content.mid(s, e - s);
    QString updated = m_content;
    updated.replace(s, e - s, prefix + selected + suffix);
    setContent(updated);

    const int newSelStart = s + static_cast<int>(prefix.size());
    const int newSelEnd = newSelStart + static_cast<int>(selected.size());
    const int cursorPos = (s == e) ? newSelStart : (newSelEnd + static_cast<int>(suffix.size()));

    return QVariantMap{
        {QStringLiteral("selectionStart"), newSelStart},
        {QStringLiteral("selectionEnd"), newSelEnd},
        {QStringLiteral("cursorPosition"), cursorPos},
    };
}

QVariantMap NoteManager::insertLinkAt(int start, int end) {
    const int len = static_cast<int>(m_content.size());
    int s = std::clamp(start, 0, len);
    int e = std::clamp(end, 0, len);
    if (s > e)
        std::swap(s, e);

    const QString selected = m_content.mid(s, e - s);
    QString replacement;
    int newSelStart = s;
    int newSelEnd = s;
    int cursorPos = s;

    if (selected.isEmpty()) {
        replacement = QStringLiteral("[](url)");
        newSelStart = s + 1;
        newSelEnd = s + 1;
        cursorPos = s + 1;
    } else if (selected.startsWith(QStringLiteral("http://"), Qt::CaseInsensitive)
               || selected.startsWith(QStringLiteral("https://"), Qt::CaseInsensitive)) {
        replacement = QStringLiteral("[](") + selected + QLatin1Char(')');
        newSelStart = s + 1;
        newSelEnd = s + 1;
        cursorPos = s + 1;
    } else {
        replacement = QLatin1Char('[') + selected + QStringLiteral("](url)");
        newSelStart = s + 1 + static_cast<int>(selected.size()) + 2;
        newSelEnd = newSelStart + 3;
        cursorPos = newSelEnd;
    }

    QString updated = m_content;
    updated.replace(s, e - s, replacement);
    setContent(updated);

    return QVariantMap{
        {QStringLiteral("selectionStart"), newSelStart},
        {QStringLiteral("selectionEnd"), newSelEnd},
        {QStringLiteral("cursorPosition"), cursorPos},
    };
}
