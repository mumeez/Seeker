#include <QColor>
#include <QDir>
#include <QFile>
#include <QImage>
#include <QTemporaryDir>
#include <QTest>

#include "biblemanager.h"
#include "pbrtextures.h"

class BibleTests : public QObject {
    Q_OBJECT

private slots:
    void canon66Books() {
        QTemporaryDir dir;
        QVERIFY(dir.isValid());
        BibleManager mgr(dir.path());
        mgr.setNetworkEnabled(false);

        const QVariantList books = mgr.books();
        QCOMPARE(books.size(), 66);

        int otBooks = 0, ntBooks = 0;
        int otChapters = 0, ntChapters = 0;
        for (int i = 0; i < books.size(); ++i) {
            const QVariantMap b = books.at(i).toMap();
            QCOMPARE(b.value("bookNumber").toInt(), i + 1);
            QVERIFY(!b.value("name").toString().isEmpty());
            QVERIFY(!b.value("shortName").toString().isEmpty());
            QVERIFY(b.value("usfmCode").toString().size() == 3);
            const int ch = b.value("chapterCount").toInt();
            QVERIFY(ch >= 1);
            const QString test = b.value("testament").toString();
            if (test == "OT") {
                ++otBooks;
                otChapters += ch;
            } else if (test == "NT") {
                ++ntBooks;
                ntChapters += ch;
            } else {
                QFAIL("Unexpected testament value");
            }
        }

        QCOMPARE(otBooks, 39);
        QCOMPARE(ntBooks, 27);
        QCOMPARE(otChapters, 929);
        QCOMPARE(ntChapters, 260);
        QCOMPARE(otChapters + ntChapters, 1189);

        QCOMPARE(books.at(0).toMap().value("name").toString(), QStringLiteral("Genesis"));
        QCOMPARE(books.at(0).toMap().value("chapterCount").toInt(), 50);
        QCOMPARE(books.at(0).toMap().value("usfmCode").toString(), QStringLiteral("GEN"));
        QCOMPARE(books.at(18).toMap().value("name").toString(), QStringLiteral("Psalms"));
        QCOMPARE(books.at(18).toMap().value("chapterCount").toInt(), 150);
        QCOMPARE(books.at(39).toMap().value("name").toString(), QStringLiteral("Matthew"));
        QCOMPARE(books.at(65).toMap().value("name").toString(), QStringLiteral("Revelation"));
        QCOMPARE(books.at(65).toMap().value("chapterCount").toInt(), 22);
    }

    void translationsAndBindings() {
        QTemporaryDir dir;
        QVERIFY(dir.isValid());
        BibleManager mgr(dir.path());
        mgr.setNetworkEnabled(false);

        const QVariantList trans = mgr.translations();
        QCOMPARE(trans.size(), 3);
        QCOMPARE(trans.at(0).toMap().value("slug").toString(), QStringLiteral("KJV"));
        QCOMPARE(trans.at(0).toMap().value("shortName").toString(), QStringLiteral("KJV"));
        QCOMPARE(trans.at(1).toMap().value("slug").toString(), QStringLiteral("BSB"));
        QCOMPARE(trans.at(1).toMap().value("shortName").toString(), QStringLiteral("BSB"));
        QCOMPARE(trans.at(2).toMap().value("slug").toString(), QStringLiteral("FBV"));
        QCOMPARE(trans.at(2).toMap().value("shortName").toString(), QStringLiteral("FBV"));
        QCOMPARE(BibleManager::helloAOIdForSlug("KJV"), QStringLiteral("eng_kjv"));
        QCOMPARE(BibleManager::helloAOIdForSlug("BSB"), QStringLiteral("BSB"));
        QCOMPARE(BibleManager::helloAOIdForSlug("FBV"), QStringLiteral("eng_fbv"));

        const QVariantList bindings = mgr.bindings();
        QCOMPARE(bindings.size(), 5);
        QCOMPARE(bindings.at(0).toMap().value("name").toString(), QStringLiteral("Imperial Blue"));
        QCOMPARE(bindings.at(0).toMap().value("leatherTop").toString(), QStringLiteral("#1E3557"));
        QCOMPARE(bindings.at(0).toMap().value("goldFoil").toString(), QStringLiteral("#E5C168"));
        QCOMPARE(bindings.at(0).toMap().value("artGilt").toString(), QStringLiteral("#A8262A"));
        QCOMPARE(bindings.at(0).toMap().value("ribbonColors").toStringList().size(), 3);

        QCOMPARE(mgr.bindingByName("British Tan").value("goldFoil").toString(), QStringLiteral("#EAC97A"));
        QCOMPARE(mgr.bindingByName("Firebrick Red").value("leatherTop").toString(), QStringLiteral("#732026"));
        QCOMPARE(mgr.bindingByName("Black Goatskin").value("leatherTop").toString(), QStringLiteral("#262629"));
        QCOMPARE(mgr.bindingByName("Forest Green").value("leatherTop").toString(), QStringLiteral("#1E4534"));
    }

    void parseHelloAOAndCacheJson() {
        const QByteArray helloAO = R"json({
            "chapter": {
                "content": [
                    {"type": "verse", "number": 1, "content": [{"text": "In the beginning was the Word.", "wordsOfJesus": true}]},
                    {"type": "verse", "number": 2, "content": ["He was with God", {"lineBreak": true}, "in the beginning."]}
                ]
            }
        })json";
        const QVariantList apiParsed = BibleManager::parseChapterJson(helloAO, 43, 1);
        QCOMPARE(apiParsed.size(), 2);
        QCOMPARE(apiParsed.at(0).toMap().value("verse").toInt(), 1);
        QCOMPARE(apiParsed.at(0).toMap().value("text").toString(), QStringLiteral("In the beginning was the Word."));
        QVERIFY(apiParsed.at(0).toMap().value("isRedLetter").toBool());
        QVERIFY(apiParsed.at(0).toMap().value("richText").toString().contains(QStringLiteral("#8E1D21")));
        QCOMPARE(apiParsed.at(1).toMap().value("text").toString(), QStringLiteral("He was with God in the beginning."));

        const QByteArray cached = R"json([
            {"pk": 1001, "verse": 2, "text": "And the earth<S>776</S> was <i>without</i> form<sup>a</sup> &amp; void."},
            {"pk": 1000, "verse": 1, "text": "<J>In the beginning&rsquo;s light<br/>was &quot;good&quot;.</J>"}
        ])json";
        const QVariantList parsed = BibleManager::parseChapterJson(cached, 1, 1);
        QCOMPARE(parsed.size(), 2);
        QCOMPARE(parsed.at(0).toMap().value("verse").toInt(), 1);
        QCOMPARE(parsed.at(0).toMap().value("text").toString(), QStringLiteral("In the beginning\u2019s light was \"good\"."));
        QVERIFY(parsed.at(1).toMap().value("richText").toString().contains(QStringLiteral("<i>without</i>")));
    }

    void bundledOfflineFallbackChapters() {
        QTemporaryDir dir;
        QVERIFY(dir.isValid());
        BibleManager mgr(dir.path());
        mgr.setNetworkEnabled(false);

        // Default startup chapter (John 1) already populated offline
        QCOMPARE(mgr.currentBookNumber(), 43);
        QCOMPARE(mgr.currentChapter(), 1);
        QCOMPARE(mgr.verses().size(), 51);
        QVERIFY(mgr.verses().first().toMap().value("text").toString().startsWith("In the beginning was the Word"));

        // Genesis 1
        mgr.selectBookAndChapter(1, 1);
        QCOMPARE(mgr.verses().size(), 31);
        QVERIFY(mgr.verses().first().toMap().value("text").toString().startsWith("In the beginning God created"));

        // Psalm 23
        mgr.selectBookAndChapter(19, 23);
        QCOMPARE(mgr.verses().size(), 6);
        QVERIFY(mgr.verses().first().toMap().value("text").toString().contains("my shepherd"));

        // John 3 (including red-letter verse 16)
        mgr.selectBookAndChapter(43, 3);
        QCOMPARE(mgr.verses().size(), 36);
        const QVariantMap jn316 = mgr.verses().at(15).toMap();
        QCOMPARE(jn316.value("verse").toInt(), 16);
        QVERIFY(jn316.value("text").toString().startsWith("For God so loved the world"));
        QVERIFY(jn316.value("isRedLetter").toBool());

        // Romans 8
        mgr.selectBookAndChapter(45, 8);
        QCOMPARE(mgr.verses().size(), 39);
        QVERIFY(mgr.verses().first().toMap().value("text").toString().contains("no condemnation"));
    }

    void offlineCacheSaveAndLoad() {
        QTemporaryDir dir;
        QVERIFY(dir.isValid());

        const QByteArray bsbJohn1 = R"json([
            {"pk": 43001001, "verse": 1, "text": "In the beginning was the Word, and the Word was with God, and the Word was God."},
            {"pk": 43001002, "verse": 2, "text": "He was with God in the beginning."}
        ])json";

        {
            BibleManager writer(dir.path());
            writer.setNetworkEnabled(false);
            const QVariantList verses = BibleManager::parseChapterJson(bsbJohn1, 43, 1);
            QVERIFY(writer.saveChapterToCache("BSB", 43, 1, verses));
            QVERIFY(QFile::exists(dir.path() + "/BibleCache/BSB/43_1.json"));
        }

        {
            BibleManager reader(dir.path());
            reader.setNetworkEnabled(false);
            reader.setTranslation("BSB");
            QCOMPARE(reader.currentTranslation(), QStringLiteral("BSB"));
            QCOMPARE(reader.verses().size(), 2);
            QCOMPARE(reader.verses().at(1).toMap().value("text").toString(),
                     QStringLiteral("He was with God in the beginning."));
        }
    }

    void navigationAndParallelSplit() {
        QTemporaryDir dir;
        QVERIFY(dir.isValid());
        BibleManager mgr(dir.path());
        mgr.setNetworkEnabled(false);

        const QByteArray fbvGen1 = R"json([
            {"pk": 101, "verse": 1, "text": "In the beginning God created the heavens and the earth."}
        ])json";
        QVERIFY(mgr.saveChapterToCache("FBV", 1, 1, BibleManager::parseChapterJson(fbvGen1, 1, 1)));

        mgr.selectBook(1);
        QCOMPARE(mgr.currentBookNumber(), 1);
        QCOMPARE(mgr.currentBookName(), QStringLiteral("Genesis"));
        QCOMPARE(mgr.currentChapter(), 1);

        mgr.setSecondaryTranslation("FBV");
        QCOMPARE(mgr.secondaryTranslation(), QStringLiteral("FBV"));
        QCOMPARE(mgr.secondaryVerses().size(), 1);
        QVERIFY(mgr.secondaryVerses().first().toMap().value("text").toString().contains("heavens and the earth"));

        // Book boundary forward: Genesis 50 -> Exodus 1
        mgr.selectChapter(50);
        QCOMPARE(mgr.currentChapter(), 50);
        mgr.nextChapter();
        QCOMPARE(mgr.currentBookNumber(), 2);
        QCOMPARE(mgr.currentBookName(), QStringLiteral("Exodus"));
        QCOMPARE(mgr.currentChapter(), 1);

        // Book boundary backward: Exodus 1 -> Genesis 50
        mgr.prevChapter();
        QCOMPARE(mgr.currentBookNumber(), 1);
        QCOMPARE(mgr.currentChapter(), 50);

        // Natural reference jump
        QVERIFY(mgr.jumpToReference("Rom 8:28"));
        QCOMPARE(mgr.currentBookNumber(), 45);
        QCOMPARE(mgr.currentChapter(), 8);
    }

    void ribbonsPersistence() {
        QTemporaryDir dir;
        QVERIFY(dir.isValid());

        {
            BibleManager mgr(dir.path());
            mgr.setNetworkEnabled(false);
            QCOMPARE(mgr.ribbons().size(), 3);
            mgr.selectBookAndChapter(45, 8);
            mgr.setRibbonToCurrent(1);
            QCOMPARE(mgr.ribbons().at(1).toMap().value("bookNumber").toInt(), 45);
            QCOMPARE(mgr.ribbons().at(1).toMap().value("chapter").toInt(), 8);
        }

        {
            BibleManager mgr2(dir.path());
            mgr2.setNetworkEnabled(false);
            QCOMPARE(mgr2.ribbons().at(1).toMap().value("bookNumber").toInt(), 45);
            QCOMPARE(mgr2.ribbons().at(1).toMap().value("chapter").toInt(), 8);
            mgr2.jumpToRibbon(1);
            QCOMPARE(mgr2.currentBookNumber(), 45);
            QCOMPARE(mgr2.currentChapter(), 8);
        }
    }

    void verseNotesAndHighlightsPersistence() {
        QTemporaryDir dir;
        QVERIFY(dir.isValid());

        {
            BibleManager mgr(dir.path());
            mgr.setNetworkEnabled(false);
            mgr.selectBookAndChapter(43, 3);
            mgr.setVerseHighlight(43, 3, 16, "yellow");
            mgr.setVerseNote(43, 3, 16, "The heart of the Gospel.");
            QCOMPARE(mgr.verseHighlights().size(), 1);
            QCOMPARE(mgr.verseNotes().size(), 1);
            QCOMPARE(mgr.currentChapterHighlights().size(), 1);
            QCOMPARE(mgr.currentChapterNotes().size(), 1);
        }

        {
            BibleManager mgr2(dir.path());
            mgr2.setNetworkEnabled(false);
            QVERIFY(mgr2.verseHighlights().contains("43-3-16"));
            QCOMPARE(mgr2.verseHighlights().value("43-3-16").toMap().value("color").toString(),
                     QStringLiteral("yellow"));
            QVERIFY(mgr2.verseNotes().contains("43-3-16"));
            QCOMPARE(mgr2.verseNotes().value("43-3-16").toMap().value("note").toString(),
                     QStringLiteral("The heart of the Gospel."));

            // Clear note & highlight
            mgr2.setVerseHighlight(43, 3, 16, "");
            mgr2.setVerseNote(43, 3, 16, "   ");
            QVERIFY(mgr2.verseHighlights().isEmpty());
            QVERIFY(mgr2.verseNotes().isEmpty());
        }
    }

    void curatedCrossReferences() {
        QTemporaryDir dir;
        QVERIFY(dir.isValid());
        BibleManager mgr(dir.path());
        mgr.setNetworkEnabled(false);

        const QList<QPair<int, int>> chapters = {
            {1, 1}, {19, 23}, {23, 53}, {40, 5}, {43, 1}, {43, 3}, {45, 8}
        };
        for (const auto &[book, ch] : chapters) {
            mgr.selectBookAndChapter(book, ch);
            QVERIFY2(!mgr.crossReferences().isEmpty(),
                     qPrintable(QString("Expected cross-references for %1:%2").arg(book).arg(ch)));
        }
    }

    void offlineSearch() {
        QTemporaryDir dir;
        QVERIFY(dir.isValid());
        BibleManager mgr(dir.path());
        mgr.setNetworkEnabled(false);

        // Search across bundled chapters
        mgr.searchOffline("shepherd");
        QVERIFY(!mgr.searchResults().isEmpty());
        QCOMPARE(mgr.searchResults().first().toMap().value("bookNumber").toInt(), 19);
        QCOMPARE(mgr.searchResults().first().toMap().value("chapter").toInt(), 23);
        QCOMPARE(mgr.searchResults().first().toMap().value("verse").toInt(), 1);

        // Cache a custom chapter and verify search finds it too
        const QByteArray isa53 = R"json([
            {"pk": 23053005, "verse": 5, "text": "But he was wounded for our transgressions, he was bruised for our iniquities."}
        ])json";
        QVERIFY(mgr.saveChapterToCache("KJV", 23, 53, BibleManager::parseChapterJson(isa53, 23, 53)));

        mgr.searchOffline("transgressions");
        QCOMPARE(mgr.searchResults().size(), 1);
        QCOMPARE(mgr.searchResults().first().toMap().value("bookNumber").toInt(), 23);
        QCOMPARE(mgr.searchResults().first().toMap().value("chapter").toInt(), 53);
    }

    void pbrTextureGenerationAndBlenderOverride() {
        QTemporaryDir blenderDir;
        QVERIFY(blenderDir.isValid());
        PbrTextureProvider provider(blenderDir.path());

        const QStringList names = PbrTextureProvider::supportedTextureNames();
        QCOMPARE(names.size(), 10);

        for (const QString &name : names) {
            QSize reportedSize;
            const QImage img = provider.requestImage(name, &reportedSize, QSize());
            QVERIFY2(!img.isNull(), qPrintable("Failed to generate texture: " + name));
            QCOMPARE(img.size(), QSize(512, 512));
            QCOMPARE(reportedSize, QSize(512, 512));
        }

        // Verify desk_eink_black_paper is soft e-ink charcoal-black around #151614 (21,22,20)
        const QImage desk = PbrTextureProvider::generateProcedural("desk_eink_black_paper");
        double rSum = 0, gSum = 0, bSum = 0;
        const int sampleStep = 4;
        int samples = 0;
        for (int y = 0; y < desk.height(); y += sampleStep) {
            for (int x = 0; x < desk.width(); x += sampleStep) {
                const QColor c = desk.pixelColor(x, y);
                rSum += c.red();
                gSum += c.green();
                bSum += c.blue();
                ++samples;
            }
        }
        const double rMean = rSum / samples;
        const double gMean = gSum / samples;
        const double bMean = bSum / samples;
        QVERIFY(rMean >= 14.0 && rMean <= 32.0);
        QVERIFY(gMean >= 14.0 && gMean <= 32.0);
        QVERIFY(bMean >= 12.0 && bMean <= 30.0);

        // Verify leather_pebble_normal is a valid tangent-space normal map (Z > 0 -> B > 128, non-flat X/Y)
        const QImage normal = PbrTextureProvider::generateProcedural("leather_pebble_normal");
        int minB = 255, minR = 255, maxR = 0, minG = 255, maxG = 0;
        for (int y = 0; y < normal.height(); y += 4) {
            for (int x = 0; x < normal.width(); x += 4) {
                const QColor c = normal.pixelColor(x, y);
                minB = std::min(minB, c.blue());
                minR = std::min(minR, c.red());
                maxR = std::max(maxR, c.red());
                minG = std::min(minG, c.green());
                maxG = std::max(maxG, c.green());
            }
        }
        QVERIFY2(minB >= 128, "Tangent-space normal map Z channel must stay in upper hemisphere");
        QVERIFY2((maxR - minR) > 30, "Normal map X channel should have pebble relief variation");
        QVERIFY2((maxG - minG) > 30, "Normal map Y channel should have pebble relief variation");

        // Verify scaling request
        QSize sz;
        const QImage scaled = provider.requestImage("art_gilt_edge", &sz, QSize(128, 128));
        QCOMPARE(scaled.size(), QSize(128, 128));

        // Verify external Blender PNG override takes precedence
        QImage custom(64, 64, QImage::Format_RGBA8888);
        custom.fill(QColor(0xAB, 0xCD, 0xEF));
        QVERIFY(custom.save(blenderDir.path() + "/bible_page_paper.png"));

        PbrTextureProvider overrideProvider(blenderDir.path());
        const QImage loaded = overrideProvider.requestImage("bible_page_paper", &sz, QSize());
        QCOMPARE(loaded.size(), QSize(64, 64));
        QCOMPARE(loaded.pixelColor(10, 10), QColor(0xAB, 0xCD, 0xEF));
    }

    void compiledShadersEmbeddedInQrc() {
        for (const QString &res : {
                 QStringLiteral(":/shaders/crt.frag.qsb"),
                 QStringLiteral(":/shaders/leather3d.frag.qsb"),
                 QStringLiteral(":/shaders/paper3d.frag.qsb")
             }) {
            QFile f(res);
            QVERIFY2(f.exists(), qPrintable("Missing compiled shader resource: " + res));
            QVERIFY(f.open(QIODevice::ReadOnly));
            QVERIFY(f.size() > 64);
        }
    }
};

QTEST_GUILESS_MAIN(BibleTests)
#include "bible_tests.moc"
