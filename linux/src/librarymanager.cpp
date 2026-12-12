#include "librarymanager.h"

#include "pdfparser.h"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSaveFile>
#include <QSet>
#include <QStandardPaths>
#include <QUrl>
#include <QUuid>

#include <algorithm>
#include <cmath>

namespace {

void backupCorruptFile(const QString &filePath) {
    const QFileInfo fi(filePath);
    if (!fi.exists() || !fi.isFile()) {
        return;
    }
    const QString stamp = QDateTime::currentDateTimeUtc().toString(QStringLiteral("yyyyMMdd-HHmmss"));
    const QDir dir = fi.dir();
    const QString stem = fi.completeBaseName();
    const QString ext = fi.suffix().isEmpty() ? QStringLiteral("json") : fi.suffix();

    QString candidate = dir.filePath(QStringLiteral("%1.corrupt-%2.%3").arg(stem, stamp, ext));
    int suffix = 2;
    while (QFileInfo::exists(candidate)) {
        candidate = dir.filePath(QStringLiteral("%1.corrupt-%2-%3.%4").arg(stem, stamp).arg(suffix).arg(ext));
        ++suffix;
    }
    QFile::copy(filePath, candidate);
}

bool writeBytesAtomic(const QString &filePath, const QByteArray &data) {
    const QFileInfo fi(filePath);
    QDir dir = fi.dir();
    if (!dir.exists() && !dir.mkpath(QStringLiteral("."))) {
        return false;
    }
    QSaveFile saveFile(filePath);
    saveFile.setDirectWriteFallback(false);
    if (!saveFile.open(QIODevice::WriteOnly)) {
        return false;
    }
    if (saveFile.write(data) != data.size()) {
        saveFile.cancelWriting();
        return false;
    }
    return saveFile.commit();
}

QString nowIsoUtc() {
    return QDateTime::currentDateTimeUtc().toString(Qt::ISODate);
}

QString makeSnippet(const QString &text, qsizetype matchPos, qsizetype matchLen) {
    constexpr qsizetype kContext = 65;
    const qsizetype start = std::max<qsizetype>(0, matchPos - kContext);
    const qsizetype end = std::min<qsizetype>(text.size(), matchPos + matchLen + kContext);
    QString snippet = text.mid(start, end - start).simplified();
    if (start > 0) {
        snippet.prepend(QStringLiteral("\u2026"));
    }
    if (end < text.size()) {
        snippet.append(QStringLiteral("\u2026"));
    }
    return snippet;
}

} // namespace

LibraryManager::LibraryManager(const QString &libraryDir,
                               const QString &linkedDir,
                               QObject *parent)
    : QObject(parent) {
    if (libraryDir.trimmed().isEmpty()) {
        const QString docs = QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation);
        m_libraryDir = QDir(docs).filePath(QStringLiteral("Seeker/Library"));
    } else {
        m_libraryDir = normalizeLocalPath(libraryDir);
    }

    if (!linkedDir.trimmed().isEmpty()) {
        m_linkedDir = normalizeLocalPath(linkedDir);
    }

    ensureDirectories();
    loadIndex();
    loadAnnotations();
    syncLinkedFolder();
    registerAllPdfBooks();
}

QString LibraryManager::normalizeLocalPath(const QString &rawPath) {
    QString trimmed = rawPath.trimmed();
    if (trimmed.isEmpty()) {
        return QString();
    }
    if (trimmed.startsWith(QStringLiteral("file://"), Qt::CaseInsensitive)) {
        const QUrl url(trimmed);
        if (url.isLocalFile()) {
            trimmed = url.toLocalFile();
        }
    }
    if (trimmed == QStringLiteral("~")) {
        trimmed = QDir::homePath();
    } else if (trimmed.startsWith(QStringLiteral("~/"))) {
        trimmed = QDir::homePath() + trimmed.mid(1);
    }
    return QDir::cleanPath(trimmed);
}

QString LibraryManager::canonicalPath(const QString &path) {
    const QFileInfo fi(path);
    const QString canon = fi.canonicalFilePath();
    return canon.isEmpty() ? QDir::cleanPath(fi.absoluteFilePath()) : canon;
}

bool LibraryManager::isSupportedExtension(const QString &ext) {
    const QString lower = ext.toLower();
    return lower == QLatin1String("epub") ||
           lower == QLatin1String("pdf") ||
           lower == QLatin1String("txt") ||
           lower == QLatin1String("md");
}

QStringList LibraryManager::discoverBookFiles(const QString &rootDir) {
    QStringList discovered;
    const QFileInfo rootInfo(rootDir);
    if (!rootInfo.exists()) {
        return discovered;
    }

    QSet<QString> seenFiles;
    QSet<QString> visitedDirs;
    QStringList dirStack;

    if (rootInfo.isFile()) {
        if (isSupportedExtension(rootInfo.suffix())) {
            discovered.append(rootInfo.absoluteFilePath());
        }
        return discovered;
    }

    const QString rootCanon = canonicalPath(rootDir);
    visitedDirs.insert(rootCanon);
    dirStack.append(rootInfo.absoluteFilePath());

    while (!dirStack.isEmpty()) {
        const QString currentDirPath = dirStack.takeLast();
        QDir dir(currentDirPath);
        const QFileInfoList entries = dir.entryInfoList(
            QDir::Files | QDir::Dirs | QDir::NoDotAndDotDot,
            QDir::Name | QDir::IgnoreCase);

        // Reverse push onto LIFO stack so traversal is alphabetical
        for (int i = static_cast<int>(entries.size()) - 1; i >= 0; --i) {
            const QFileInfo &entry = entries[i];
            if (entry.fileName().startsWith(QLatin1Char('.'))) {
                continue;
            }
            if (entry.isDir()) {
                const QString canonDir = canonicalPath(entry.absoluteFilePath());
                if (!visitedDirs.contains(canonDir)) {
                    visitedDirs.insert(canonDir);
                    dirStack.append(entry.absoluteFilePath());
                }
            } else if (entry.isFile() && isSupportedExtension(entry.suffix())) {
                const QString canonFile = canonicalPath(entry.absoluteFilePath());
                if (!seenFiles.contains(canonFile)) {
                    seenFiles.insert(canonFile);
                    discovered.append(entry.absoluteFilePath());
                }
            }
        }
    }

    return discovered;
}

QString LibraryManager::indexFilePath() const {
    return QDir(m_libraryDir).filePath(QStringLiteral("library_index.json"));
}

QString LibraryManager::annotationsFilePath() const {
    return QDir(m_libraryDir).filePath(QStringLiteral("annotations.json"));
}

QString LibraryManager::coversDirPath() const {
    return QDir(m_libraryDir).filePath(QStringLiteral("covers"));
}

void LibraryManager::ensureDirectories() {
    QDir().mkpath(m_libraryDir);
    QDir().mkpath(coversDirPath());
}

void LibraryManager::loadIndex() {
    m_books.clear();
    m_lastOpenedBookId.clear();

    QFile file(indexFilePath());
    if (!file.exists()) {
        return;
    }
    if (!file.open(QIODevice::ReadOnly)) {
        setLastError(QStringLiteral("Failed to read library index."));
        return;
    }

    QJsonParseError parseErr{};
    const QJsonDocument doc = QJsonDocument::fromJson(file.readAll(), &parseErr);
    if (parseErr.error != QJsonParseError::NoError || !doc.isObject()) {
        backupCorruptFile(indexFilePath());
        setLastError(QStringLiteral("Corrupted library index backed up: %1").arg(parseErr.errorString()));
        return;
    }

    const QJsonObject root = doc.object();
    m_lastOpenedBookId = root.value(QStringLiteral("lastOpenedBookId")).toString();
    m_bookSpreadMode = root.value(QStringLiteral("bookSpreadMode")).toBool(false);

    const QJsonArray arr = root.value(QStringLiteral("books")).toArray();
    for (const QJsonValue &val : arr) {
        if (!val.isObject()) {
            continue;
        }
        const QJsonObject obj = val.toObject();
        BookRecord rec;
        rec.id = obj.value(QStringLiteral("id")).toString();
        rec.title = obj.value(QStringLiteral("title")).toString();
        rec.author = obj.value(QStringLiteral("author")).toString();
        rec.format = obj.value(QStringLiteral("format")).toString();
        rec.filePath = obj.value(QStringLiteral("filePath")).toString();
        rec.sourceFilePath = obj.value(QStringLiteral("sourceFilePath")).toString();
        rec.coverPath = obj.value(QStringLiteral("coverPath")).toString();
        rec.chapterCount = std::max(1, obj.value(QStringLiteral("chapterCount")).toInt(1));
        rec.currentChapter = std::max(0, obj.value(QStringLiteral("currentChapter")).toInt(0));
        rec.scrollFraction = std::clamp(obj.value(QStringLiteral("scrollFraction")).toDouble(0.0), 0.0, 1.0);
        rec.dateAddedIso = obj.value(QStringLiteral("dateAddedIso")).toString();
        rec.lastOpenedIso = obj.value(QStringLiteral("lastOpenedIso")).toString();
        rec.isLinked = obj.value(QStringLiteral("isLinked")).toBool(false);
        if (!rec.id.isEmpty() && !rec.filePath.isEmpty()) {
            m_books.append(rec);
        }
    }
}

void LibraryManager::saveIndex() const {
    QJsonArray booksArr;
    for (const BookRecord &rec : m_books) {
        QJsonObject obj;
        obj.insert(QStringLiteral("id"), rec.id);
        obj.insert(QStringLiteral("title"), rec.title);
        obj.insert(QStringLiteral("author"), rec.author);
        obj.insert(QStringLiteral("format"), rec.format);
        obj.insert(QStringLiteral("filePath"), rec.filePath);
        obj.insert(QStringLiteral("sourceFilePath"), rec.sourceFilePath);
        obj.insert(QStringLiteral("coverPath"), rec.coverPath);
        obj.insert(QStringLiteral("chapterCount"), rec.chapterCount);
        obj.insert(QStringLiteral("currentChapter"), rec.currentChapter);
        obj.insert(QStringLiteral("scrollFraction"), rec.scrollFraction);
        obj.insert(QStringLiteral("dateAddedIso"), rec.dateAddedIso);
        obj.insert(QStringLiteral("lastOpenedIso"), rec.lastOpenedIso);
        obj.insert(QStringLiteral("isLinked"), rec.isLinked);
        booksArr.append(obj);
    }

    QJsonObject root;
    root.insert(QStringLiteral("version"), 1);
    root.insert(QStringLiteral("lastOpenedBookId"), m_lastOpenedBookId);
    root.insert(QStringLiteral("bookSpreadMode"), m_bookSpreadMode);
    root.insert(QStringLiteral("books"), booksArr);

    writeBytesAtomic(indexFilePath(), QJsonDocument(root).toJson(QJsonDocument::Indented));
}

void LibraryManager::loadAnnotations() {
    m_bookmarks.clear();
    m_highlights.clear();

    QFile file(annotationsFilePath());
    if (!file.exists()) {
        return;
    }
    if (!file.open(QIODevice::ReadOnly)) {
        setLastError(QStringLiteral("Failed to read annotations file."));
        return;
    }

    QJsonParseError parseErr{};
    const QJsonDocument doc = QJsonDocument::fromJson(file.readAll(), &parseErr);
    if (parseErr.error != QJsonParseError::NoError || !doc.isObject()) {
        backupCorruptFile(annotationsFilePath());
        setLastError(QStringLiteral("Corrupted annotations file backed up: %1").arg(parseErr.errorString()));
        return;
    }

    const QJsonObject root = doc.object();
    for (const QJsonValue &val : root.value(QStringLiteral("bookmarks")).toArray()) {
        if (!val.isObject()) {
            continue;
        }
        const QJsonObject obj = val.toObject();
        BookmarkRecord bm;
        bm.id = obj.value(QStringLiteral("id")).toString();
        bm.bookId = obj.value(QStringLiteral("bookId")).toString();
        bm.chapterIndex = obj.value(QStringLiteral("chapterIndex")).toInt(0);
        bm.chapterTitle = obj.value(QStringLiteral("chapterTitle")).toString();
        bm.snippet = obj.value(QStringLiteral("snippet")).toString();
        bm.createdIso = obj.value(QStringLiteral("createdIso")).toString();
        if (!bm.id.isEmpty() && !bm.bookId.isEmpty()) {
            m_bookmarks.append(bm);
        }
    }

    for (const QJsonValue &val : root.value(QStringLiteral("highlights")).toArray()) {
        if (!val.isObject()) {
            continue;
        }
        const QJsonObject obj = val.toObject();
        HighlightRecord hl;
        hl.id = obj.value(QStringLiteral("id")).toString();
        hl.bookId = obj.value(QStringLiteral("bookId")).toString();
        hl.chapterIndex = obj.value(QStringLiteral("chapterIndex")).toInt(0);
        hl.chapterTitle = obj.value(QStringLiteral("chapterTitle")).toString();
        hl.quote = obj.value(QStringLiteral("quote")).toString();
        hl.note = obj.value(QStringLiteral("note")).toString();
        hl.color = obj.value(QStringLiteral("color")).toString(QStringLiteral("#F4D06F"));
        hl.createdIso = obj.value(QStringLiteral("createdIso")).toString();
        if (!hl.id.isEmpty() && !hl.bookId.isEmpty()) {
            m_highlights.append(hl);
        }
    }
}

void LibraryManager::saveAnnotations() const {
    QJsonArray bmArr;
    for (const BookmarkRecord &bm : m_bookmarks) {
        QJsonObject obj;
        obj.insert(QStringLiteral("id"), bm.id);
        obj.insert(QStringLiteral("bookId"), bm.bookId);
        obj.insert(QStringLiteral("chapterIndex"), bm.chapterIndex);
        obj.insert(QStringLiteral("chapterTitle"), bm.chapterTitle);
        obj.insert(QStringLiteral("snippet"), bm.snippet);
        obj.insert(QStringLiteral("createdIso"), bm.createdIso);
        bmArr.append(obj);
    }

    QJsonArray hlArr;
    for (const HighlightRecord &hl : m_highlights) {
        QJsonObject obj;
        obj.insert(QStringLiteral("id"), hl.id);
        obj.insert(QStringLiteral("bookId"), hl.bookId);
        obj.insert(QStringLiteral("chapterIndex"), hl.chapterIndex);
        obj.insert(QStringLiteral("chapterTitle"), hl.chapterTitle);
        obj.insert(QStringLiteral("quote"), hl.quote);
        obj.insert(QStringLiteral("note"), hl.note);
        obj.insert(QStringLiteral("color"), hl.color);
        obj.insert(QStringLiteral("createdIso"), hl.createdIso);
        hlArr.append(obj);
    }

    QJsonObject root;
    root.insert(QStringLiteral("version"), 1);
    root.insert(QStringLiteral("bookmarks"), bmArr);
    root.insert(QStringLiteral("highlights"), hlArr);

    writeBytesAtomic(annotationsFilePath(), QJsonDocument(root).toJson(QJsonDocument::Indented));
}

void LibraryManager::registerAllPdfBooks() {
    for (const BookRecord &rec : m_books) {
        if (rec.format.compare(QLatin1String("pdf"), Qt::CaseInsensitive) == 0) {
            PdfPageImageProvider::registerBook(rec.id, rec.filePath);
        }
    }
}

void LibraryManager::syncLinkedFolder() {
    if (m_linkedDir.isEmpty()) {
        return;
    }
    const QFileInfo linkedInfo(m_linkedDir);
    if (!linkedInfo.exists() || !linkedInfo.isDir()) {
        return;
    }

    bool changed = false;
    const QString linkedPrefix = canonicalPath(m_linkedDir) + QLatin1Char('/');

    // Remove missing linked books inside m_linkedDir
    for (int i = static_cast<int>(m_books.size()) - 1; i >= 0; --i) {
        const BookRecord &rec = m_books[i];
        if (!rec.isLinked) {
            continue;
        }
        const QString canon = canonicalPath(rec.filePath);
        if (canon.startsWith(linkedPrefix) && !QFileInfo::exists(rec.filePath)) {
            if (rec.format == QLatin1String("pdf")) {
                PdfPageImageProvider::unregisterBook(rec.id);
            }
            if (m_activeBookId == rec.id) {
                closeBook();
            }
            m_books.removeAt(i);
            changed = true;
        }
    }

    // Discover and add new linked books
    const QStringList discovered = discoverBookFiles(m_linkedDir);
    for (const QString &file : discovered) {
        const QString canon = canonicalPath(file);
        bool exists = false;
        for (const BookRecord &rec : m_books) {
            if (canonicalPath(rec.filePath) == canon ||
                (!rec.sourceFilePath.isEmpty() && canonicalPath(rec.sourceFilePath) == canon)) {
                exists = true;
                break;
            }
        }
        if (!exists) {
            if (!importSingleInternal(file, true, false).isEmpty()) {
                changed = true;
            }
        }
    }

    if (changed) {
        saveIndex();
    }
}

QString LibraryManager::importSingleInternal(const QString &localPath, bool isLinked, bool saveImmediately) {
    const QFileInfo fi(localPath);
    if (!fi.exists() || !fi.isFile()) {
        setLastError(QStringLiteral("Book file not found: %1").arg(localPath));
        return QString();
    }

    const QString ext = fi.suffix().toLower();
    if (!isSupportedExtension(ext)) {
        setLastError(QStringLiteral("Unsupported book format: .%1").arg(ext));
        return QString();
    }

    const QString canon = canonicalPath(localPath);
    for (const BookRecord &existing : m_books) {
        if (canonicalPath(existing.filePath) == canon ||
            (!existing.sourceFilePath.isEmpty() && canonicalPath(existing.sourceFilePath) == canon)) {
            return existing.id;
        }
    }

    ensureDirectories();
    const QString id = QUuid::createUuid().toString(QUuid::WithoutBraces);

    BookRecord rec;
    rec.id = id;
    rec.format = ext;
    rec.sourceFilePath = canon;
    rec.dateAddedIso = nowIsoUtc();
    rec.isLinked = isLinked;

    // 1. Parse metadata BEFORE copying so malformed/unsafe files fail cleanly without orphans
    if (ext == QLatin1String("pdf")) {
        const PdfDocumentInfo pdfInfo = PdfParser::parseMetadata(canon, coversDirPath(), id);
        if (!pdfInfo.ok) {
            setLastError(pdfInfo.error);
            return QString();
        }
        rec.title = pdfInfo.title;
        rec.author = pdfInfo.author;
        rec.chapterCount = std::max(1, pdfInfo.pageCount);
        rec.coverPath = pdfInfo.coverPath;
    } else {
        const BookMetadata meta = EpubParser::parseMetadata(canon, coversDirPath(), id);
        if (!meta.ok) {
            setLastError(meta.error);
            return QString();
        }
        rec.title = meta.title;
        rec.author = meta.author;
        rec.chapterCount = std::max(1, meta.chapterCount);
        rec.coverPath = meta.coverPath;
    }

    // 2. Copy file into managed library unless linked
    if (isLinked) {
        rec.filePath = canon;
    } else {
        const QString destPath = QDir(m_libraryDir).filePath(id + QLatin1Char('.') + ext);
        if (!QFile::copy(canon, destPath)) {
            if (!rec.coverPath.isEmpty()) {
                QFile::remove(rec.coverPath);
            }
            setLastError(QStringLiteral("Failed to copy book into library: %1").arg(localPath));
            return QString();
        }
        rec.filePath = destPath;
    }

    if (rec.format == QLatin1String("pdf")) {
        PdfPageImageProvider::registerBook(rec.id, rec.filePath);
    }

    m_books.append(rec);
    if (saveImmediately) {
        saveIndex();
        emit libraryChanged();
    }
    return rec.id;
}

int LibraryManager::findBookIndex(const QString &bookId) const {
    for (int i = 0; i < m_books.size(); ++i) {
        if (m_books[i].id == bookId) {
            return i;
        }
    }
    return -1;
}

QVariantMap LibraryManager::bookRecordToMap(const BookRecord &rec) const {
    const int total = std::max(1, rec.chapterCount);
    const double rawProgress = std::clamp((static_cast<double>(rec.currentChapter) + rec.scrollFraction) / static_cast<double>(total), 0.0, 1.0);
    const int percent = std::clamp(static_cast<int>(std::lround(rawProgress * 100.0)), 0, 100);

    QVariantMap map;
    map.insert(QStringLiteral("id"), rec.id);
    map.insert(QStringLiteral("title"), rec.title);
    map.insert(QStringLiteral("author"), rec.author);
    map.insert(QStringLiteral("format"), rec.format);
    map.insert(QStringLiteral("filePath"), rec.filePath);
    map.insert(QStringLiteral("coverPath"), rec.coverPath);
    map.insert(QStringLiteral("chapterCount"), rec.chapterCount);
    map.insert(QStringLiteral("currentChapter"), rec.currentChapter);
    map.insert(QStringLiteral("scrollFraction"), rec.scrollFraction);
    map.insert(QStringLiteral("progress"), rawProgress);
    map.insert(QStringLiteral("progressPercent"), percent);
    map.insert(QStringLiteral("lastOpenedIso"), rec.lastOpenedIso);
    map.insert(QStringLiteral("isLinked"), rec.isLinked);
    return map;
}

QVariantList LibraryManager::books() const {
    QVector<const BookRecord *> sorted;
    sorted.reserve(m_books.size());
    for (const BookRecord &rec : m_books) {
        sorted.append(&rec);
    }

    std::sort(sorted.begin(), sorted.end(), [](const BookRecord *a, const BookRecord *b) {
        if (a->lastOpenedIso != b->lastOpenedIso) {
            return a->lastOpenedIso > b->lastOpenedIso;
        }
        if (a->dateAddedIso != b->dateAddedIso) {
            return a->dateAddedIso > b->dateAddedIso;
        }
        return a->title.compare(b->title, Qt::CaseInsensitive) < 0;
    });

    QVariantList out;
    out.reserve(sorted.size());
    for (const BookRecord *rec : sorted) {
        out.append(bookRecordToMap(*rec));
    }
    return out;
}

QVariantMap LibraryManager::activeBook() const {
    const int idx = findBookIndex(m_activeBookId);
    if (idx < 0) {
        return QVariantMap();
    }
    return bookRecordToMap(m_books[idx]);
}

QVariantList LibraryManager::activeToc() const {
    QVariantList out;
    out.reserve(m_activeToc.size());
    for (const TocEntry &entry : m_activeToc) {
        QVariantMap map;
        map.insert(QStringLiteral("title"), entry.title);
        map.insert(QStringLiteral("index"), entry.index);
        map.insert(QStringLiteral("level"), entry.level);
        out.append(map);
    }
    return out;
}

int LibraryManager::chapterCount() const {
    return m_activeChapterCount;
}

QString LibraryManager::currentChapterTitle() const {
    if (!hasActiveBook()) {
        return QString();
    }
    if (m_activeIsPdf) {
        for (int i = static_cast<int>(m_activeToc.size()) - 1; i >= 0; --i) {
            if (m_activeToc[i].index <= m_currentChapterIndex) {
                return m_activeToc[i].title;
            }
        }
        return QStringLiteral("Page %1").arg(m_currentChapterIndex + 1);
    }
    if (m_currentChapterIndex >= 0 && m_currentChapterIndex < m_activeChapters.size()) {
        return m_activeChapters[m_currentChapterIndex].title;
    }
    return QString();
}

QString LibraryManager::currentChapterHtml() const {
    if (!hasActiveBook()) {
        return QString();
    }
    if (m_activeIsPdf) {
        return m_activePdfCurrentHtml;
    }
    if (m_currentChapterIndex >= 0 && m_currentChapterIndex < m_activeChapters.size()) {
        return m_activeChapters[m_currentChapterIndex].html;
    }
    return QString();
}

QString LibraryManager::currentChapterPlainText() const {
    if (!hasActiveBook()) {
        return QString();
    }
    if (m_activeIsPdf) {
        return m_activePdfCurrentPlain;
    }
    if (m_currentChapterIndex >= 0 && m_currentChapterIndex < m_activeChapters.size()) {
        return m_activeChapters[m_currentChapterIndex].plainText;
    }
    return QString();
}

QString LibraryManager::nextChapterTitle() const {
    const int nextIdx = m_currentChapterIndex + 1;
    if (!hasActiveBook() || nextIdx >= m_activeChapterCount) {
        return QString();
    }
    if (m_activeIsPdf) {
        return QStringLiteral("Page %1").arg(nextIdx + 1);
    }
    if (nextIdx >= 0 && nextIdx < m_activeChapters.size()) {
        return m_activeChapters[nextIdx].title;
    }
    return QString();
}

QString LibraryManager::nextChapterHtml() const {
    const int nextIdx = m_currentChapterIndex + 1;
    if (!hasActiveBook() || nextIdx >= m_activeChapterCount) {
        return QString();
    }
    if (m_activeIsPdf) {
        return m_activePdfNextHtml;
    }
    if (nextIdx >= 0 && nextIdx < m_activeChapters.size()) {
        return m_activeChapters[nextIdx].html;
    }
    return QString();
}

bool LibraryManager::activeBookIsPdf() const {
    return hasActiveBook() && m_activeIsPdf;
}

QVariantList LibraryManager::activeBookmarks() const {
    QVariantList out;
    if (m_activeBookId.isEmpty()) {
        return out;
    }
    for (const BookmarkRecord &bm : m_bookmarks) {
        if (bm.bookId != m_activeBookId) {
            continue;
        }
        QVariantMap map;
        map.insert(QStringLiteral("id"), bm.id);
        map.insert(QStringLiteral("bookId"), bm.bookId);
        map.insert(QStringLiteral("chapterIndex"), bm.chapterIndex);
        map.insert(QStringLiteral("chapterTitle"), bm.chapterTitle);
        map.insert(QStringLiteral("snippet"), bm.snippet);
        map.insert(QStringLiteral("createdIso"), bm.createdIso);
        out.append(map);
    }
    return out;
}

QVariantList LibraryManager::activeHighlights() const {
    QVariantList out;
    if (m_activeBookId.isEmpty()) {
        return out;
    }
    for (const HighlightRecord &hl : m_highlights) {
        if (hl.bookId != m_activeBookId) {
            continue;
        }
        QVariantMap map;
        map.insert(QStringLiteral("id"), hl.id);
        map.insert(QStringLiteral("bookId"), hl.bookId);
        map.insert(QStringLiteral("chapterIndex"), hl.chapterIndex);
        map.insert(QStringLiteral("chapterTitle"), hl.chapterTitle);
        map.insert(QStringLiteral("quote"), hl.quote);
        map.insert(QStringLiteral("note"), hl.note);
        map.insert(QStringLiteral("color"), hl.color);
        map.insert(QStringLiteral("createdIso"), hl.createdIso);
        out.append(map);
    }
    return out;
}

bool LibraryManager::currentChapterBookmarked() const {
    if (m_activeBookId.isEmpty()) {
        return false;
    }
    for (const BookmarkRecord &bm : m_bookmarks) {
        if (bm.bookId == m_activeBookId && bm.chapterIndex == m_currentChapterIndex) {
            return true;
        }
    }
    return false;
}

void LibraryManager::refreshLibrary() {
    ensureDirectories();
    syncLinkedFolder();
    registerAllPdfBooks();
    emit libraryChanged();
}

void LibraryManager::setDirectories(const QString &libraryDir, const QString &linkedDir) {
    const QString normLib = libraryDir.trimmed().isEmpty() ? m_libraryDir : normalizeLocalPath(libraryDir);
    const QString normLinked = normalizeLocalPath(linkedDir);

    const bool libChanged = (normLib != m_libraryDir);
    const bool linkedChanged = (normLinked != m_linkedDir);
    if (!libChanged && !linkedChanged) {
        return;
    }

    if (libChanged) {
        closeBook();
        m_libraryDir = normLib;
        m_linkedDir = normLinked;
        ensureDirectories();
        loadIndex();
        loadAnnotations();
        syncLinkedFolder();
        registerAllPdfBooks();
    } else {
        m_linkedDir = normLinked;
        syncLinkedFolder();
        registerAllPdfBooks();
    }

    emit libraryChanged();
    emit annotationsChanged();
}

QString LibraryManager::importFile(const QString &filePath) {
    const QString local = normalizeLocalPath(filePath);
    if (local.isEmpty()) {
        return QString();
    }
    return importSingleInternal(local, false, true);
}

int LibraryManager::importFolder(const QString &folderPath) {
    const QString local = normalizeLocalPath(folderPath);
    if (local.isEmpty()) {
        return 0;
    }

    const QStringList files = discoverBookFiles(local);
    int importedCount = 0;
    for (const QString &file : files) {
        const qsizetype before = m_books.size();
        const QString id = importSingleInternal(file, false, false);
        if (!id.isEmpty() && m_books.size() > before) {
            ++importedCount;
        }
    }

    if (importedCount > 0) {
        saveIndex();
        emit libraryChanged();
    }
    return importedCount;
}

void LibraryManager::loadActivePdfChapter(int pageIndex) {
    m_activePdfCurrentPlain.clear();
    m_activePdfCurrentHtml.clear();
    m_activePdfNextHtml.clear();

    const int bookIdx = findBookIndex(m_activeBookId);
    if (bookIdx < 0) {
        return;
    }
    const QString path = m_books[bookIdx].filePath;

    const PdfPageText cur = PdfParser::extractPageText(path, pageIndex);
    m_activePdfCurrentPlain = cur.plainText;
    m_activePdfCurrentHtml = cur.html;

    if (pageIndex + 1 < m_activeChapterCount) {
        const PdfPageText next = PdfParser::extractPageText(path, pageIndex + 1);
        m_activePdfNextHtml = next.html;
    }
}

bool LibraryManager::openBook(const QString &bookId) {
    const int idx = findBookIndex(bookId);
    if (idx < 0) {
        setLastError(QStringLiteral("Book not found in library: %1").arg(bookId));
        return false;
    }

    BookRecord &rec = m_books[idx];
    if (!QFileInfo::exists(rec.filePath)) {
        setLastError(QStringLiteral("Book file is missing on disk: %1").arg(rec.filePath));
        return false;
    }

    m_activeChapters.clear();
    m_activeToc.clear();
    m_activePdfPageTexts.clear();
    m_activePdfCurrentPlain.clear();
    m_activePdfCurrentHtml.clear();
    m_activePdfNextHtml.clear();
    m_searchResults.clear();

    const bool isPdf = (rec.format.compare(QLatin1String("pdf"), Qt::CaseInsensitive) == 0);
    if (isPdf) {
        const PdfDocumentInfo pdf = PdfParser::parseMetadata(rec.filePath,
                                                             rec.coverPath.isEmpty() ? coversDirPath() : QString(),
                                                             rec.id);
        if (!pdf.ok) {
            setLastError(pdf.error);
            return false;
        }
        PdfPageImageProvider::registerBook(rec.id, rec.filePath);
        m_activeIsPdf = true;
        m_activeChapterCount = std::max(1, pdf.pageCount);
        m_activeToc = pdf.toc;
        if (rec.coverPath.isEmpty() && !pdf.coverPath.isEmpty()) {
            rec.coverPath = pdf.coverPath;
        }
        rec.chapterCount = m_activeChapterCount;
    } else {
        const ParsedBook parsed = EpubParser::parseBook(rec.filePath,
                                                        rec.coverPath.isEmpty() ? coversDirPath() : QString(),
                                                        rec.id);
        if (!parsed.ok) {
            setLastError(parsed.error);
            return false;
        }
        m_activeIsPdf = false;
        m_activeChapters = parsed.chapters;
        m_activeToc = parsed.toc;
        m_activeChapterCount = std::max<int>(1, static_cast<int>(m_activeChapters.size()));
        if (rec.coverPath.isEmpty() && !parsed.coverPath.isEmpty()) {
            rec.coverPath = parsed.coverPath;
        }
        rec.chapterCount = m_activeChapterCount;
    }

    m_activeBookId = rec.id;
    m_currentChapterIndex = std::clamp(rec.currentChapter, 0, std::max(0, m_activeChapterCount - 1));
    m_scrollFraction = std::clamp(rec.scrollFraction, 0.0, 1.0);
    rec.currentChapter = m_currentChapterIndex;
    rec.lastOpenedIso = nowIsoUtc();
    m_lastOpenedBookId = rec.id;

    if (m_activeIsPdf) {
        loadActivePdfChapter(m_currentChapterIndex);
    }

    saveIndex();

    emit activeBookChanged();
    emit chapterChanged();
    emit scrollFractionChanged();
    emit annotationsChanged();
    emit searchResultsChanged();
    emit libraryChanged();
    return true;
}

void LibraryManager::closeBook() {
    if (m_activeBookId.isEmpty()) {
        return;
    }
    m_activeBookId.clear();
    m_activeIsPdf = false;
    m_currentChapterIndex = 0;
    m_activeChapterCount = 0;
    m_scrollFraction = 0.0;
    m_activeChapters.clear();
    m_activeToc.clear();
    m_activePdfPageTexts.clear();
    m_activePdfCurrentPlain.clear();
    m_activePdfCurrentHtml.clear();
    m_activePdfNextHtml.clear();
    m_searchResults.clear();

    emit activeBookChanged();
    emit chapterChanged();
    emit scrollFractionChanged();
    emit annotationsChanged();
    emit searchResultsChanged();
}

bool LibraryManager::removeBook(const QString &bookId) {
    const int idx = findBookIndex(bookId);
    if (idx < 0) {
        return false;
    }

    const BookRecord rec = m_books[idx];
    if (m_activeBookId == bookId) {
        closeBook();
    }

    if (rec.format.compare(QLatin1String("pdf"), Qt::CaseInsensitive) == 0) {
        PdfPageImageProvider::unregisterBook(rec.id);
    }

    // Delete managed copy (never delete external linked files)
    if (!rec.isLinked && !rec.filePath.isEmpty()) {
        const QString libPrefix = canonicalPath(m_libraryDir) + QLatin1Char('/');
        if (canonicalPath(rec.filePath).startsWith(libPrefix)) {
            QFile::remove(rec.filePath);
        }
    }

    // Delete cached cover
    if (!rec.coverPath.isEmpty()) {
        const QString coversPrefix = canonicalPath(coversDirPath()) + QLatin1Char('/');
        if (canonicalPath(rec.coverPath).startsWith(coversPrefix)) {
            QFile::remove(rec.coverPath);
        }
    }

    m_books.removeAt(idx);
    if (m_lastOpenedBookId == bookId) {
        m_lastOpenedBookId.clear();
    }

    // Remove associated annotations
    const qsizetype prevBm = m_bookmarks.size();
    const qsizetype prevHl = m_highlights.size();
    m_bookmarks.erase(
        std::remove_if(m_bookmarks.begin(), m_bookmarks.end(),
                       [&](const BookmarkRecord &b) { return b.bookId == bookId; }),
        m_bookmarks.end());
    m_highlights.erase(
        std::remove_if(m_highlights.begin(), m_highlights.end(),
                       [&](const HighlightRecord &h) { return h.bookId == bookId; }),
        m_highlights.end());

    saveIndex();
    if (m_bookmarks.size() != prevBm || m_highlights.size() != prevHl) {
        saveAnnotations();
        emit annotationsChanged();
    }
    emit libraryChanged();
    return true;
}

void LibraryManager::goToChapter(int index) {
    if (!hasActiveBook() || m_activeChapterCount <= 0) {
        return;
    }
    const int clamped = std::clamp(index, 0, m_activeChapterCount - 1);
    if (clamped == m_currentChapterIndex) {
        return;
    }

    m_currentChapterIndex = clamped;
    m_scrollFraction = 0.0;

    if (m_activeIsPdf) {
        loadActivePdfChapter(m_currentChapterIndex);
    }

    const int bookIdx = findBookIndex(m_activeBookId);
    if (bookIdx >= 0) {
        m_books[bookIdx].currentChapter = m_currentChapterIndex;
        m_books[bookIdx].scrollFraction = 0.0;
        m_books[bookIdx].lastOpenedIso = nowIsoUtc();
        saveIndex();
    }

    emit chapterChanged();
    emit scrollFractionChanged();
    emit annotationsChanged(); // currentChapterBookmarked may change
    emit libraryChanged();
}

void LibraryManager::nextChapter() {
    if (!hasActiveBook()) {
        return;
    }
    if (m_currentChapterIndex + 1 < m_activeChapterCount) {
        goToChapter(m_currentChapterIndex + 1);
    }
}

void LibraryManager::prevChapter() {
    if (!hasActiveBook()) {
        return;
    }
    if (m_currentChapterIndex > 0) {
        goToChapter(m_currentChapterIndex - 1);
    }
}

void LibraryManager::setScrollFraction(double fraction) {
    const double clamped = std::clamp(fraction, 0.0, 1.0);
    if (std::abs(clamped - m_scrollFraction) < 0.001) {
        return;
    }
    m_scrollFraction = clamped;
    const int bookIdx = findBookIndex(m_activeBookId);
    if (bookIdx >= 0) {
        m_books[bookIdx].scrollFraction = m_scrollFraction;
        saveIndex();
    }
    emit scrollFractionChanged();
    emit libraryChanged();
}

void LibraryManager::setBookSpreadMode(bool enabled) {
    if (m_bookSpreadMode == enabled) {
        return;
    }
    m_bookSpreadMode = enabled;
    saveIndex();
    emit bookSpreadModeChanged();
}

bool LibraryManager::toggleBookmark() {
    if (m_activeBookId.isEmpty()) {
        return false;
    }

    for (int i = 0; i < m_bookmarks.size(); ++i) {
        if (m_bookmarks[i].bookId == m_activeBookId &&
            m_bookmarks[i].chapterIndex == m_currentChapterIndex) {
            m_bookmarks.removeAt(i);
            saveAnnotations();
            emit annotationsChanged();
            return false; // Bookmark removed
        }
    }

    BookmarkRecord bm;
    bm.id = QUuid::createUuid().toString(QUuid::WithoutBraces);
    bm.bookId = m_activeBookId;
    bm.chapterIndex = m_currentChapterIndex;
    bm.chapterTitle = currentChapterTitle();
    bm.snippet = currentChapterPlainText().simplified().left(140);
    bm.createdIso = nowIsoUtc();
    m_bookmarks.append(bm);

    saveAnnotations();
    emit annotationsChanged();
    return true; // Bookmark added
}

QString LibraryManager::addHighlight(const QString &quote, const QString &note, const QString &color) {
    if (m_activeBookId.isEmpty()) {
        return QString();
    }
    const QString cleanedQuote = quote.trimmed();
    if (cleanedQuote.isEmpty()) {
        return QString();
    }

    HighlightRecord hl;
    hl.id = QUuid::createUuid().toString(QUuid::WithoutBraces);
    hl.bookId = m_activeBookId;
    hl.chapterIndex = m_currentChapterIndex;
    hl.chapterTitle = currentChapterTitle();
    hl.quote = cleanedQuote;
    hl.note = note.trimmed();
    hl.color = color.trimmed().isEmpty() ? QStringLiteral("#F4D06F") : color.trimmed();
    hl.createdIso = nowIsoUtc();

    m_highlights.append(hl);
    saveAnnotations();
    emit annotationsChanged();
    return hl.id;
}

bool LibraryManager::removeHighlight(const QString &id) {
    if (id.isEmpty()) {
        return false;
    }
    for (int i = 0; i < m_highlights.size(); ++i) {
        if (m_highlights[i].id == id) {
            m_highlights.removeAt(i);
            saveAnnotations();
            emit annotationsChanged();
            return true;
        }
    }
    return false;
}

QString LibraryManager::exportAnnotationsToMarkdown(const QString &outputPath) const {
    QString md;

    auto appendBookAnnotations = [&](const BookRecord &book) {
        QVector<const BookmarkRecord *> bms;
        for (const BookmarkRecord &b : m_bookmarks) {
            if (b.bookId == book.id) {
                bms.append(&b);
            }
        }
        QVector<const HighlightRecord *> hls;
        for (const HighlightRecord &h : m_highlights) {
            if (h.bookId == book.id) {
                hls.append(&h);
            }
        }

        md.append(QStringLiteral("# %1\n").arg(book.title));
        if (!book.author.isEmpty()) {
            md.append(QStringLiteral("*by %1*\n").arg(book.author));
        }
        md.append(QLatin1Char('\n'));

        if (!bms.isEmpty()) {
            md.append(QStringLiteral("## Bookmarks\n\n"));
            for (const BookmarkRecord *bm : bms) {
                const QString label = bm->chapterTitle.isEmpty()
                                          ? QStringLiteral("Chapter %1").arg(bm->chapterIndex + 1)
                                          : bm->chapterTitle;
                md.append(QStringLiteral("- **%1**").arg(label));
                if (!bm->snippet.isEmpty()) {
                    md.append(QStringLiteral(" — %1").arg(bm->snippet));
                }
                md.append(QLatin1Char('\n'));
            }
            md.append(QLatin1Char('\n'));
        }

        if (!hls.isEmpty()) {
            md.append(QStringLiteral("## Highlights & Notes\n\n"));
            for (const HighlightRecord *hl : hls) {
                const QString label = hl->chapterTitle.isEmpty()
                                          ? QStringLiteral("Chapter %1").arg(hl->chapterIndex + 1)
                                          : hl->chapterTitle;
                md.append(QStringLiteral("### %1").arg(label));
                if (!hl->color.isEmpty()) {
                    md.append(QStringLiteral(" (`%1`)").arg(hl->color));
                }
                md.append(QStringLiteral("\n\n"));
                md.append(QStringLiteral("> %1\n\n").arg(hl->quote));
                if (!hl->note.isEmpty()) {
                    md.append(QStringLiteral("**Note:** %1\n\n").arg(hl->note));
                }
            }
        }

        if (bms.isEmpty() && hls.isEmpty()) {
            md.append(QStringLiteral("_No bookmarks or highlights recorded yet._\n\n"));
        }
    };

    if (!m_activeBookId.isEmpty()) {
        const int idx = findBookIndex(m_activeBookId);
        if (idx >= 0) {
            appendBookAnnotations(m_books[idx]);
        }
    } else {
        for (const BookRecord &book : m_books) {
            bool hasAny = false;
            for (const BookmarkRecord &b : m_bookmarks) {
                if (b.bookId == book.id) {
                    hasAny = true;
                    break;
                }
            }
            if (!hasAny) {
                for (const HighlightRecord &h : m_highlights) {
                    if (h.bookId == book.id) {
                        hasAny = true;
                        break;
                    }
                }
            }
            if (hasAny) {
                appendBookAnnotations(book);
            }
        }
    }

    const QString normOut = normalizeLocalPath(outputPath);
    if (!normOut.isEmpty()) {
        writeBytesAtomic(normOut, md.toUtf8());
    }

    return md;
}

QVariantList LibraryManager::searchInActiveBook(const QString &query) {
    m_searchResults.clear();
    const QString needle = query.trimmed();
    if (!hasActiveBook() || needle.isEmpty()) {
        emit searchResultsChanged();
        return m_searchResults;
    }

    constexpr int kMaxTotalResults = 200;
    constexpr int kMaxPerChapter = 12;

    if (m_activeIsPdf) {
        if (m_activePdfPageTexts.isEmpty()) {
            const int bookIdx = findBookIndex(m_activeBookId);
            if (bookIdx >= 0) {
                m_activePdfPageTexts = PdfParser::extractAllPageTexts(m_books[bookIdx].filePath);
            }
        }
        for (int p = 0; p < m_activePdfPageTexts.size() && m_searchResults.size() < kMaxTotalResults; ++p) {
            const QString &text = m_activePdfPageTexts[p];
            qsizetype pos = 0;
            int foundInPage = 0;
            while (foundInPage < kMaxPerChapter && m_searchResults.size() < kMaxTotalResults) {
                const qsizetype hit = text.indexOf(needle, pos, Qt::CaseInsensitive);
                if (hit < 0) {
                    break;
                }
                QVariantMap res;
                res.insert(QStringLiteral("chapterIndex"), p);
                res.insert(QStringLiteral("chapterTitle"), QStringLiteral("Page %1").arg(p + 1));
                res.insert(QStringLiteral("snippet"), makeSnippet(text, hit, needle.size()));
                res.insert(QStringLiteral("matchIndex"), static_cast<int>(hit));
                m_searchResults.append(res);
                pos = hit + needle.size();
                ++foundInPage;
            }
        }
    } else {
        for (int c = 0; c < m_activeChapters.size() && m_searchResults.size() < kMaxTotalResults; ++c) {
            const QString &text = m_activeChapters[c].plainText;
            qsizetype pos = 0;
            int foundInChapter = 0;
            while (foundInChapter < kMaxPerChapter && m_searchResults.size() < kMaxTotalResults) {
                const qsizetype hit = text.indexOf(needle, pos, Qt::CaseInsensitive);
                if (hit < 0) {
                    break;
                }
                QVariantMap res;
                res.insert(QStringLiteral("chapterIndex"), c);
                res.insert(QStringLiteral("chapterTitle"), m_activeChapters[c].title);
                res.insert(QStringLiteral("snippet"), makeSnippet(text, hit, needle.size()));
                res.insert(QStringLiteral("matchIndex"), static_cast<int>(hit));
                m_searchResults.append(res);
                pos = hit + needle.size();
                ++foundInChapter;
            }
        }
    }

    emit searchResultsChanged();
    return m_searchResults;
}

void LibraryManager::clearSearch() {
    if (m_searchResults.isEmpty()) {
        return;
    }
    m_searchResults.clear();
    emit searchResultsChanged();
}

void LibraryManager::setLastError(const QString &error) {
    if (m_lastError == error) {
        return;
    }
    m_lastError = error;
    emit lastErrorChanged();
}
