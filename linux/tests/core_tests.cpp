#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QSaveFile>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QtEndian>
#include <QtTest>
#include <cmath>

#include "audioengine.h"
#include "config.h"
#include "filepicker.h"
#include "notemanager.h"
#include "portalfilepicker.h"

namespace {

bool writeFile(const QString &path, const QByteArray &bytes) {
    QFile file(path);
    return file.open(QIODevice::WriteOnly | QIODevice::Truncate) && file.write(bytes) == bytes.size();
}

bool writeFileAtomic(const QString &path, const QByteArray &bytes) {
    QSaveFile file(path);
    file.setDirectWriteFallback(false);
    return file.open(QIODevice::WriteOnly) && file.write(bytes) == bytes.size() && file.commit();
}

double pcmRms(const QByteArray &pcm) {
    const qsizetype samples = pcm.size() / 2;
    if (samples == 0)
        return 0.0;
    double sumSq = 0.0;
    for (qsizetype i = 0; i < samples; ++i) {
        const qint16 s = qFromLittleEndian<qint16>(pcm.constData() + i * 2);
        const double norm = static_cast<double>(s) / 32768.0;
        sumSq += norm * norm;
    }
    return std::sqrt(sumSq / static_cast<double>(samples));
}

int pcmPeakAbs(const QByteArray &pcm) {
    int peak = 0;
    const qsizetype samples = pcm.size() / 2;
    for (qsizetype i = 0; i < samples; ++i) {
        const qint16 s = qFromLittleEndian<qint16>(pcm.constData() + i * 2);
        peak = std::max(peak, std::abs(static_cast<int>(s)));
    }
    return peak;
}

class FakeFilePicker : public FilePicker {
public:
    QStringList nextFiles;
    QStringList nextDirs;
    QStringList nextSave;
    Request lastRequest;

    void openFile(const Request &request, Callback callback) override {
        lastRequest = request;
        if (callback)
            callback(nextFiles);
    }

    void openDirectory(const Request &request, Callback callback) override {
        lastRequest = request;
        if (callback)
            callback(nextDirs);
    }

    void saveFile(const Request &request, Callback callback) override {
        lastRequest = request;
        if (callback)
            callback(nextSave);
    }
};

} // namespace

class CoreTests : public QObject {
    Q_OBJECT

private slots:
    // --- SeekerConfig tests ---

    void configDefaultsAndInitialCreation() {
        QTemporaryDir dir;
        const QString cfgPath = dir.path() + QStringLiteral("/seeker/config");
        SeekerConfig cfg(cfgPath);

        // Default file is created atomically on first load
        QVERIFY(QFileInfo::exists(cfgPath));

        // macOS compatible defaults
        QCOMPARE(cfg.theme(), QStringLiteral("carta-day"));
        QCOMPARE(cfg.font(), QStringLiteral("charter"));
        QCOMPARE(cfg.fontSize(), 19.0);
        QCOMPARE(cfg.lineSpacing(), 1.62);
        QCOMPARE(cfg.columnWidth(), 920.0);
        QCOMPARE(cfg.paperWarmth(), 0.22);
        QCOMPARE(cfg.paperGrain(), 0.45);
        QCOMPARE(cfg.notesFolder(), QStringLiteral("~/Documents/Seeker/Notes"));
        QCOMPARE(cfg.libraryFolder(), QStringLiteral("~/Documents/Seeker/Library"));
        QVERIFY(cfg.linkedBooksFolder().isEmpty());
        QVERIFY(cfg.lastOpenedBook().isEmpty());
        QCOMPARE(cfg.autoSave(), true);
        QCOMPARE(cfg.readerPaged(), false);
        QCOMPARE(cfg.showBibleTab(), true);

        // Linux defaults
        QCOMPARE(cfg.activeMode(), QStringLiteral("terminal"));
        QCOMPARE(cfg.showTerminalTab(), true);
        QCOMPARE(cfg.showWriterTab(), true);
        QCOMPARE(cfg.showReaderTab(), true);
        QCOMPARE(cfg.terminalPhosphor(), QStringLiteral("p3Amber"));
        QCOMPARE(cfg.crtEnabled(), true);
        QCOMPARE(cfg.crtCurvature(), 0.22);
        QCOMPARE(cfg.crtScanlines(), 0.38);
        QCOMPARE(cfg.crtGlow(), 0.45);
        QCOMPARE(cfg.crtFlicker(), 0.08);
        QCOMPARE(cfg.cursorTrailEnabled(), true);
        QCOMPARE(cfg.cursorTrailDecay(), 0.18);
        QVERIFY(cfg.cursorTrailColor().isEmpty());
        QCOMPARE(cfg.soundEnabled(), true);
        QCOMPARE(cfg.soundVolume(), 0.65);
        QCOMPARE(cfg.bibleTranslation(), QStringLiteral("KJV"));
        QCOMPARE(cfg.bibleSecondaryTranslation(), QStringLiteral("BSB"));
        QCOMPARE(cfg.bibleBinding(), QStringLiteral("Imperial Blue"));
        QCOMPARE(cfg.bibleYapp(), QStringLiteral("Full Yapp"));
        QCOMPARE(cfg.bibleHeirloomMode(), true);
        QCOMPARE(cfg.bibleDoubleColumn(), true);
        QCOMPARE(cfg.bibleParagraphMode(), false);
        QCOMPARE(cfg.bibleParallelSplit(), false);
    }

    void configParseSerializeRoundtripAndClamping() {
        QTemporaryDir dir;
        const QString cfgPath = dir.path() + QStringLiteral("/config");
        const QByteArray raw = R"(
# User comment line
theme = eink-night
font = Baskerville
font-size = 99
line-spacing = 0.5
column-width = 1100
paper-warmth = 0.75
paper-grain = 0.15
notes-folder = /tmp/my-notes
library-folder = /tmp/my-library
linked-books-folder = /tmp/books
last-opened-book = book-42
auto-save = no
reader-paged = yes
active-mode = bible
show-terminal-tab = 0
show-writer-tab = on
show-reader-tab = off
show-bible-tab = 1
terminal-phosphor = p31Green
crt-enabled = false
crt-curvature = 1.5
crt-scanlines = -0.2
crt-glow = 0.80
crt-flicker = 0.12
cursor-trail-enabled = false
cursor-trail-decay = 0.01
cursor-trail-color = #FFB000
sound-enabled = false
sound-volume = 0.90
bible-translation = fbv
bible-secondary-translation = kjv
bible-binding = Burgundy Calfskin
bible-yapp = Semi Yapp
bible-heirloom-mode = false
bible-double-column = false
bible-paragraph-mode = true
bible-parallel-split = true
app-icon = lens-light
)";
        QVERIFY(writeFile(cfgPath, raw));

        SeekerConfig cfg(cfgPath);
        QCOMPARE(cfg.theme(), QStringLiteral("eink-night"));
        QCOMPARE(cfg.font(), QStringLiteral("baskerville"));
        QCOMPARE(cfg.fontSize(), 30.0);         // clamped from 99
        QCOMPARE(cfg.lineSpacing(), 1.2);       // clamped from 0.5
        QCOMPARE(cfg.columnWidth(), 1100.0);
        QCOMPARE(cfg.paperWarmth(), 0.75);
        QCOMPARE(cfg.paperGrain(), 0.15);
        QCOMPARE(cfg.notesFolder(), QStringLiteral("/tmp/my-notes"));
        QCOMPARE(cfg.libraryFolder(), QStringLiteral("/tmp/my-library"));
        QCOMPARE(cfg.linkedBooksFolder(), QStringLiteral("/tmp/books"));
        QCOMPARE(cfg.lastOpenedBook(), QStringLiteral("book-42"));
        QCOMPARE(cfg.autoSave(), false);
        QCOMPARE(cfg.readerPaged(), true);
        QCOMPARE(cfg.activeMode(), QStringLiteral("bible"));
        QCOMPARE(cfg.showTerminalTab(), false);
        QCOMPARE(cfg.showWriterTab(), true);
        QCOMPARE(cfg.showReaderTab(), false);
        QCOMPARE(cfg.showBibleTab(), true);
        QCOMPARE(cfg.terminalPhosphor(), QStringLiteral("p31Green"));
        QCOMPARE(cfg.crtEnabled(), false);
        QCOMPARE(cfg.crtCurvature(), 1.0);      // clamped from 1.5
        QCOMPARE(cfg.crtScanlines(), 0.0);      // clamped from -0.2
        QCOMPARE(cfg.crtGlow(), 0.80);
        QCOMPARE(cfg.crtFlicker(), 0.12);
        QCOMPARE(cfg.cursorTrailEnabled(), false);
        QCOMPARE(cfg.cursorTrailDecay(), 0.05); // clamped from 0.01
        QCOMPARE(cfg.cursorTrailColor(), QStringLiteral("#FFB000"));
        QCOMPARE(cfg.soundEnabled(), false);
        QCOMPARE(cfg.soundVolume(), 0.90);
        QCOMPARE(cfg.bibleTranslation(), QStringLiteral("FBV"));
        QCOMPARE(cfg.bibleSecondaryTranslation(), QStringLiteral("KJV"));
        QCOMPARE(cfg.bibleBinding(), QStringLiteral("Burgundy Calfskin"));
        QCOMPARE(cfg.bibleYapp(), QStringLiteral("Semi Yapp"));
        QCOMPARE(cfg.bibleHeirloomMode(), false);
        QCOMPARE(cfg.bibleDoubleColumn(), false);
        QCOMPARE(cfg.bibleParagraphMode(), true);
        QCOMPARE(cfg.bibleParallelSplit(), true);

        // Save and reload in a fresh instance to verify lossless round-trip (including extra macOS keys).
        QVERIFY(cfg.save());
        const QString serialized = cfg.serialize();
        QVERIFY(serialized.contains(QStringLiteral("app-icon = lens-light")));

        SeekerConfig reloaded(cfgPath);
        QCOMPARE(reloaded.serialize(), serialized);
    }

    void configLiveHotReload() {
        QTemporaryDir dir;
        const QString cfgPath = dir.path() + QStringLiteral("/config");
        SeekerConfig cfg(cfgPath);
        QCOMPARE(cfg.theme(), QStringLiteral("carta-day"));

        QSignalSpy spy(&cfg, &SeekerConfig::changed);

        // Simulate external editor doing an atomic rename save
        QVERIFY(writeFileAtomic(cfgPath, "theme = amber-lamp\nactive-mode = writer\nsound-volume = 0.25\n"));

        QTRY_COMPARE(cfg.theme(), QStringLiteral("amber-lamp"));
        QCOMPARE(cfg.activeMode(), QStringLiteral("writer"));
        QCOMPARE(cfg.soundVolume(), 0.25);
        QVERIFY(spy.count() >= 1);

        // Second external edit (direct write) ensures watcher re-attached after atomic rename
        QVERIFY(writeFile(cfgPath, "theme = cotton-rag\nterminal-phosphor = p1PaperWhite\n"));
        QTRY_COMPARE(cfg.theme(), QStringLiteral("cotton-rag"));
        QCOMPARE(cfg.terminalPhosphor(), QStringLiteral("p1PaperWhite"));
    }

    void configPalettesAndPhosphors() {
        QTemporaryDir dir;
        SeekerConfig cfg(dir.path() + QStringLiteral("/config"));

        const QVariantList themes = cfg.eInkThemes();
        QCOMPARE(themes.size(), 8);

        QStringList ids;
        for (const QVariant &item : themes) {
            const QVariantMap m = item.toMap();
            ids << m.value(QStringLiteral("id")).toString();
            for (const QString &key : {QStringLiteral("id"), QStringLiteral("name"), QStringLiteral("subtitle"),
                                       QStringLiteral("isDark"), QStringLiteral("paper"), QStringLiteral("surface"),
                                       QStringLiteral("sidebar"), QStringLiteral("border"), QStringLiteral("ink"),
                                       QStringLiteral("inkMuted"), QStringLiteral("accent"),
                                       QStringLiteral("selection")}) {
                QVERIFY2(m.contains(key), qPrintable(key));
            }
        }
        QCOMPARE(ids, QStringList({QStringLiteral("carta-day"), QStringLiteral("kindle-warm"),
                                   QStringLiteral("remarkable-matte"), QStringLiteral("cotton-rag"),
                                   QStringLiteral("sage-stone"), QStringLiteral("book-paper"),
                                   QStringLiteral("eink-night"), QStringLiteral("amber-lamp")}));

        QCOMPARE(cfg.currentThemeMap().value(QStringLiteral("paper")).toString(), QStringLiteral("#E4E2DB"));
        cfg.setTheme(QStringLiteral("amber-lamp"));
        QCOMPARE(cfg.currentThemeMap().value(QStringLiteral("paper")).toString(), QStringLiteral("#1B1814"));
        QCOMPARE(cfg.currentThemeMap().value(QStringLiteral("isDark")).toBool(), true);
        // Unknown theme falls back to Carta Day
        cfg.setTheme(QStringLiteral("nonexistent-theme"));
        QCOMPARE(cfg.currentThemeMap().value(QStringLiteral("id")).toString(), QStringLiteral("carta-day"));

        // Phosphors
        QCOMPARE(cfg.currentPhosphorMap().value(QStringLiteral("id")).toString(), QStringLiteral("p3Amber"));
        QCOMPARE(cfg.currentPhosphorMap().value(QStringLiteral("bg")).toString(), QStringLiteral("#0D0A06"));
        QCOMPARE(cfg.currentPhosphorMap().value(QStringLiteral("ink")).toString(), QStringLiteral("#FFB000"));

        cfg.setTerminalPhosphor(QStringLiteral("p31Green"));
        QCOMPARE(cfg.currentPhosphorMap().value(QStringLiteral("bg")).toString(), QStringLiteral("#070D08"));
        QCOMPARE(cfg.currentPhosphorMap().value(QStringLiteral("ink")).toString(), QStringLiteral("#4AF668"));

        cfg.setTerminalPhosphor(QStringLiteral("p1PaperWhite"));
        QCOMPARE(cfg.currentPhosphorMap().value(QStringLiteral("bg")).toString(), QStringLiteral("#0D0E10"));
        QCOMPARE(cfg.currentPhosphorMap().value(QStringLiteral("ink")).toString(), QStringLiteral("#E8E6DC"));
    }

    // --- NoteManager tests ---

    void noteManagerCrudSearchAndDirtyTracking() {
        QTemporaryDir dir;
        NoteManager nm(dir.path());
        nm.setAutoSave(false);

        QVERIFY(nm.notes().isEmpty());
        QCOMPARE(nm.dirty(), false);

        // Create and save first note
        nm.newNote();
        nm.setContent(QStringLiteral("# Morning Study\n\nGrace and peace to you."));
        QCOMPARE(nm.dirty(), true);
        QCOMPARE(nm.currentTitle(), QStringLiteral("Morning Study"));
        QCOMPARE(nm.wordCount(), 8);
        QCOMPARE(nm.lineCount(), 3);
        QCOMPARE(nm.charCount(), nm.content().size());

        QVERIFY(nm.saveCurrent());
        QCOMPARE(nm.dirty(), false);
        const QString firstPath = nm.currentPath();
        QVERIFY(QFileInfo::exists(firstPath));
        QCOMPARE(nm.notes().size(), 1);

        // Dirty tracking MUST compare against last-saved text (reverting clears dirty!)
        const QString savedText = nm.content();
        nm.setContent(savedText + QStringLiteral(" Extra"));
        QCOMPARE(nm.dirty(), true);
        nm.setContent(savedText);
        QCOMPARE(nm.dirty(), false);

        // Save second note via saveAs
        nm.newNote();
        nm.setContent(QStringLiteral("# Evening Notes\n\nContains a unique xylophone keyword."));
        const QString secondPath = dir.path() + QStringLiteral("/evening.md");
        QVERIFY(nm.saveAs(secondPath));
        QCOMPARE(nm.notes().size(), 2);

        // Full-content search filtering
        nm.setSearchQuery(QStringLiteral("xylophone"));
        QCOMPARE(nm.filteredNotes().size(), 1);
        QCOMPARE(nm.filteredNotes().first().toMap().value(QStringLiteral("path")).toString(), secondPath);

        nm.setSearchQuery(QStringLiteral("grace"));
        QCOMPARE(nm.filteredNotes().size(), 1);
        QCOMPARE(nm.filteredNotes().first().toMap().value(QStringLiteral("path")).toString(), firstPath);

        nm.setSearchQuery(QString());
        QCOMPARE(nm.filteredNotes().size(), 2);

        // Open and delete
        QVERIFY(nm.openNote(firstPath));
        QCOMPARE(nm.currentPath(), firstPath);
        QCOMPARE(nm.dirty(), false);
        QVERIFY(nm.content().contains(QStringLiteral("Grace and peace")));

        QVERIFY(nm.deleteNote(firstPath));
        QVERIFY(!QFileInfo::exists(firstPath));
        QVERIFY(nm.currentPath().isEmpty());
        QCOMPARE(nm.notes().size(), 1);
    }

    void noteManagerMarkdownHtmlOutlineAndEditingHelpers() {
        QTemporaryDir dir;
        NoteManager nm(dir.path());
        nm.setAutoSave(false);

        const QString md = QStringLiteral(
            "# Chapter One\n"
            "\n"
            "Some ~~struck~~ text.\n"
            "\n"
            "- [ ] Unchecked item\n"
            "- [x] Checked item\n"
            "\n"
            "| Key | Val |\n"
            "| --- | --- |\n"
            "| A   | 1   |\n"
            "\n"
            "```cpp\n"
            "# Not a heading inside code\n"
            "```\n"
            "\n"
            "## Section Two ##\n");

        nm.setContent(md);

        // Outline ignores fenced code blocks and strips trailing hashes
        const QVariantList outline = nm.outline();
        QCOMPARE(outline.size(), 2);
        QCOMPARE(outline.at(0).toMap().value(QStringLiteral("level")).toInt(), 1);
        QCOMPARE(outline.at(0).toMap().value(QStringLiteral("text")).toString(), QStringLiteral("Chapter One"));
        QCOMPARE(outline.at(0).toMap().value(QStringLiteral("line")).toInt(), 0);
        QCOMPARE(outline.at(1).toMap().value(QStringLiteral("level")).toInt(), 2);
        QCOMPARE(outline.at(1).toMap().value(QStringLiteral("text")).toString(), QStringLiteral("Section Two"));
        QCOMPARE(outline.at(1).toMap().value(QStringLiteral("line")).toInt(), 15);

        // md4c GFM HTML rendering: headings, tasklists, tables, strikethrough
        const QString html = nm.renderedHtml();
        QVERIFY(html.contains(QStringLiteral("<h1>Chapter One</h1>")));
        QVERIFY(html.contains(QStringLiteral("<del>struck</del>")));
        QVERIFY(html.contains(QStringLiteral("type=\"checkbox\"")));
        QVERIFY(html.contains(QStringLiteral("<table>")));
        QVERIFY(html.contains(QStringLiteral("<h2>Section Two</h2>")));

        // Checkbox toggle
        QVERIFY(nm.toggleCheckboxAtLine(4));
        QVERIFY(nm.content().contains(QStringLiteral("- [x] Unchecked item")));
        QVERIFY(nm.toggleCheckboxAtLine(4));
        QVERIFY(nm.content().contains(QStringLiteral("- [ ] Unchecked item")));
        QVERIFY(!nm.toggleCheckboxAtLine(0)); // heading is not a checkbox

        // Indent & outdent
        QVERIFY(nm.indentLine(4, false));
        QVERIFY(nm.content().contains(QStringLiteral("  - [ ] Unchecked item")));
        QVERIFY(nm.indentLine(4, true));
        QVERIFY(nm.content().contains(QStringLiteral("\n- [ ] Unchecked item")));

        // wrapSelection & insertLinkAt
        nm.setContent(QStringLiteral("hello world"));
        const QVariantMap wrapped = nm.wrapSelection(6, 11, QStringLiteral("**"), QStringLiteral("**"));
        QCOMPARE(nm.content(), QStringLiteral("hello **world**"));
        QCOMPARE(wrapped.value(QStringLiteral("selectionStart")).toInt(), 8);
        QCOMPARE(wrapped.value(QStringLiteral("selectionEnd")).toInt(), 13);

        nm.setContent(QStringLiteral("Visit Seeker today"));
        const QVariantMap linked = nm.insertLinkAt(6, 12);
        QCOMPARE(nm.content(), QStringLiteral("Visit [Seeker](url) today"));
        QCOMPARE(linked.value(QStringLiteral("selectionStart")).toInt(), 15);
        QCOMPARE(linked.value(QStringLiteral("selectionEnd")).toInt(), 18);
    }

    void noteManagerAutoSaveDebounce() {
        QTemporaryDir dir;
        NoteManager nm(dir.path());
        nm.setAutoSave(true);
        nm.setAutoSaveIntervalMs(40);

        const QString notePath = dir.path() + QStringLiteral("/autosave.md");
        nm.setContent(QStringLiteral("# Auto"));
        QVERIFY(nm.saveAs(notePath));

        QSignalSpy savedSpy(&nm, &NoteManager::noteSaved);
        nm.setContent(QStringLiteral("# Auto\n\nUpdated text"));
        QCOMPARE(nm.dirty(), true);

        QTRY_COMPARE(savedSpy.count(), 1);
        QCOMPARE(nm.dirty(), false);

        QFile file(notePath);
        QVERIFY(file.open(QIODevice::ReadOnly | QIODevice::Text));
        QCOMPARE(QString::fromUtf8(file.readAll()), QStringLiteral("# Auto\n\nUpdated text"));
    }

    // --- FilePicker tests ---

    void filePickerAbstractionAndPortalLifecycle() {
        FakeFilePicker fake;
        fake.nextFiles = {QStringLiteral("/tmp/test.epub")};
        fake.nextDirs = {QStringLiteral("/tmp/books")};
        fake.nextSave = {QStringLiteral("/tmp/out.md")};

        QStringList gotFiles;
        FilePicker::Request req;
        req.title = QStringLiteral("Open Book");
        req.filters = {{QStringLiteral("Books"), {QStringLiteral("*.epub"), QStringLiteral("*.pdf")}}};
        fake.openFile(req, [&](const QStringList &paths) { gotFiles = paths; });
        QCOMPARE(gotFiles, QStringList({QStringLiteral("/tmp/test.epub")}));
        QCOMPARE(fake.lastRequest.title, QStringLiteral("Open Book"));

        QStringList gotDirs;
        fake.openDirectory(req, [&](const QStringList &paths) { gotDirs = paths; });
        QCOMPARE(gotDirs, QStringList({QStringLiteral("/tmp/books")}));

        QStringList gotSave;
        fake.saveFile(req, [&](const QStringList &paths) { gotSave = paths; });
        QCOMPARE(gotSave, QStringList({QStringLiteral("/tmp/out.md")}));

        // PortalFilePicker constructs and destroys safely without blocking in guiless tests.
        PortalFilePicker portal;
        portal.setParentWindowHandle(QStringLiteral("wayland:test"));
        QCOMPARE(portal.parentWindowHandle(), QStringLiteral("wayland:test"));
    }

    // --- AudioEngine tests ---

    void audioEngineLazyInitAndProceduralPcm() {
        // Construction MUST NOT eagerly initialize audio hardware
        AudioEngine engine;
        QCOMPARE(engine.enabled(), true);
        QCOMPARE(engine.volume(), 0.65);
        QCOMPARE(engine.audioAvailable(), false);

        // Disabled playback must remain a safe no-op without initializing hardware
        engine.setEnabled(false);
        engine.playKeyClick(0);
        engine.playSpacebar();
        engine.playPageTurn();
        QCOMPARE(engine.audioAvailable(), false);

        // Verify all 8 procedural PCM buffers synthesize non-silent, valid 16-bit mono PCM
        struct SoundCheck {
            const char *name;
            QByteArray pcm;
            int minMs;
        };

        const QList<SoundCheck> checks{
            {"keyClick(0)", AudioEngine::synthesizeKeyClick(0), 30},
            {"keyClick(3)", AudioEngine::synthesizeKeyClick(3), 30},
            {"spacebar", AudioEngine::synthesizeSpacebar(), 50},
            {"return", AudioEngine::synthesizeReturn(), 100},
            {"backspace", AudioEngine::synthesizeBackspace(), 25},
            {"pageTurn", AudioEngine::synthesizePageTurn(), 250},
            {"leatherCreak", AudioEngine::synthesizeLeatherCreak(), 200},
            {"ribbonSlide", AudioEngine::synthesizeRibbonSlide(), 150},
            {"crtPowerOn", AudioEngine::synthesizeCrtPowerOn(), 300},
        };

        for (const auto &check : checks) {
            QVERIFY2(!check.pcm.isEmpty(), check.name);
            QVERIFY2((check.pcm.size() % 2) == 0, check.name);
            const int minBytes = (AudioEngine::SampleRate * check.minMs / 1000) * 2;
            QVERIFY2(check.pcm.size() >= minBytes, check.name);

            const double rms = pcmRms(check.pcm);
            const int peak = pcmPeakAbs(check.pcm);
            QVERIFY2(rms > 0.01, check.name);
            QVERIFY2(peak > 3000 && peak <= 32767, check.name);
        }

        // Different key click variants produce distinct waveforms
        QVERIFY(AudioEngine::synthesizeKeyClick(0) != AudioEngine::synthesizeKeyClick(3));
        // Deterministic synthesis produces identical buffers for the same variant
        QCOMPARE(AudioEngine::synthesizeKeyClick(2), AudioEngine::synthesizeKeyClick(2));
    }
};

QTEST_GUILESS_MAIN(CoreTests)
#include "core_tests.moc"
