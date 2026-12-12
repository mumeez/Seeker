#include <QtTest/QtTest>

#include "epubparser.h"
#include "librarymanager.h"
#include "pdfparser.h"

#include <zip.h>

#include <QBuffer>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QImage>
#include <QTemporaryDir>

namespace {

QByteArray makeTestPngBytes() {
    QImage img(96, 128, QImage::Format_RGB32);
    img.fill(QColor(30, 53, 87));
    QByteArray out;
    QBuffer buf(&out);
    buf.open(QIODevice::WriteOnly);
    img.save(&buf, "PNG");
    return out;
}

bool addZipEntry(zip_t *za, const QByteArray &name, const QByteArray &data) {
    auto *copy = static_cast<char *>(malloc(static_cast<size_t>(data.size())));
    if (!copy && !data.isEmpty()) {
        return false;
    }
    if (!data.isEmpty()) {
        memcpy(copy, data.constData(), static_cast<size_t>(data.size()));
    }
    zip_source_t *src = zip_source_buffer(za, copy, static_cast<zip_uint64_t>(data.size()), 1);
    if (!src) {
        free(copy);
        return false;
    }
    if (zip_file_add(za, name.constData(), src, ZIP_FL_ENC_UTF_8) < 0) {
        zip_source_free(src);
        return false;
    }
    return true;
}

QString createValidEpubFixture(const QString &dirPath, const QString &fileName = QStringLiteral("sample.epub")) {
    const QString outPath = QDir(dirPath).filePath(fileName);
    int err = 0;
    zip_t *za = zip_open(outPath.toUtf8().constData(), ZIP_CREATE | ZIP_TRUNCATE, &err);
    if (!za) {
        return QString();
    }

    const QByteArray containerXml =
        "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
        "<container version=\"1.0\" xmlns=\"urn:oasis:names:tc:opendocument:xmlns:container\">\n"
        "  <rootfiles>\n"
        "    <rootfile full-path=\"OEBPS/content.opf\" media-type=\"application/oebps-package+xml\"/>\n"
        "  </rootfiles>\n"
        "</container>\n";

    const QByteArray opfXml =
        "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
        "<package xmlns=\"http://www.idpf.org/2007/opf\" version=\"2.0\" unique-identifier=\"BookId\">\n"
        "  <metadata xmlns:dc=\"http://purl.org/dc/elements/1.1/\">\n"
        "    <dc:title>The E-Ink Sanctuary</dc:title>\n"
        "    <dc:creator>Ada Lovelace</dc:creator>\n"
        "    <meta name=\"cover\" content=\"cover-img\"/>\n"
        "  </metadata>\n"
        "  <manifest>\n"
        "    <item id=\"ncx\" href=\"toc.ncx\" media-type=\"application/x-dtbncx+xml\"/>\n"
        "    <item id=\"cover-img\" href=\"images/cover.png\" media-type=\"image/png\"/>\n"
        "    <item id=\"ch1\" href=\"ch1.xhtml\" media-type=\"application/xhtml+xml\"/>\n"
        "    <item id=\"ch2\" href=\"ch2.xhtml\" media-type=\"application/xhtml+xml\"/>\n"
        "  </manifest>\n"
        "  <spine toc=\"ncx\">\n"
        "    <itemref idref=\"ch1\"/>\n"
        "    <itemref idref=\"ch2\"/>\n"
        "  </spine>\n"
        "</package>\n";

    const QByteArray ncxXml =
        "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
        "<ncx xmlns=\"http://www.daisy.org/z3986/2005/ncx/\" version=\"2005-1\">\n"
        "  <navMap>\n"
        "    <navPoint id=\"np1\" playOrder=\"1\">\n"
        "      <navLabel><text>Prologue: Quiet Paper</text></navLabel>\n"
        "      <content src=\"ch1.xhtml\"/>\n"
        "    </navPoint>\n"
        "    <navPoint id=\"np2\" playOrder=\"2\">\n"
        "      <navLabel><text>Chapter II: Phosphor Glow</text></navLabel>\n"
        "      <content src=\"ch2.xhtml\"/>\n"
        "    </navPoint>\n"
        "  </navMap>\n"
        "</ncx>\n";

    const QByteArray ch1Xhtml =
        "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
        "<html xmlns=\"http://www.w3.org/1999/xhtml\">\n"
        "<head><title>Ch1</title><style>body { color: red; }</style><script>alert(1);</script></head>\n"
        "<body>\n"
        "  <h1>Prologue: Quiet Paper</h1>\n"
        "  <p>Reading on <em>cotton rag</em> paper feels <strong>remarkably calm</strong> &amp; focused.</p>\n"
        "  <blockquote>Stillness sharpens the mind&mdash;every line breathes.</blockquote>\n"
        "</body>\n"
        "</html>\n";

    const QByteArray ch2Xhtml =
        "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
        "<html xmlns=\"http://www.w3.org/1999/xhtml\">\n"
        "<head><title>Ch2</title></head>\n"
        "<body>\n"
        "  <h2>Phosphor Glow</h2>\n"
        "  <p>Under the amber terminal glow, the secret keyword <b>serendipity</b> appears in chapter two.</p>\n"
        "  <hr/>\n"
        "  <p>Another paragraph with serendipity mentioned twice.</p>\n"
        "</body>\n"
        "</html>\n";

    bool ok = true;
    ok &= addZipEntry(za, "mimetype", "application/epub+zip");
    ok &= addZipEntry(za, "META-INF/container.xml", containerXml);
    ok &= addZipEntry(za, "OEBPS/content.opf", opfXml);
    ok &= addZipEntry(za, "OEBPS/toc.ncx", ncxXml);
    ok &= addZipEntry(za, "OEBPS/images/cover.png", makeTestPngBytes());
    ok &= addZipEntry(za, "OEBPS/ch1.xhtml", ch1Xhtml);
    ok &= addZipEntry(za, "OEBPS/ch2.xhtml", ch2Xhtml);

    if (zip_close(za) != 0 || !ok) {
        return QString();
    }
    return outPath;
}

QString createZipSlipEpubFixture(const QString &dirPath) {
    const QString outPath = QDir(dirPath).filePath(QStringLiteral("malicious.epub"));
    int err = 0;
    zip_t *za = zip_open(outPath.toUtf8().constData(), ZIP_CREATE | ZIP_TRUNCATE, &err);
    if (!za) {
        return QString();
    }
    addZipEntry(za, "META-INF/container.xml", "<container/>");
    addZipEntry(za, "../evil.txt", "pwned");
    if (zip_close(za) != 0) {
        return QString();
    }
    return outPath;
}

QString createMinimalPdfFixture(const QString &dirPath, const QString &fileName = QStringLiteral("minimal.pdf")) {
    // Build a valid 2-page PDF 1.4 with Title/Author info dict and Helvetica text on both pages.
    QByteArray pdf;
    pdf.append("%PDF-1.4\n");

    QVector<qint64> offsets;
    auto addObj = [&](int objNum, const QByteArray &body) {
        offsets.append(pdf.size());
        pdf.append(QByteArray::number(objNum) + " 0 obj\n");
        pdf.append(body);
        if (!body.endsWith('\n')) {
            pdf.append('\n');
        }
        pdf.append("endobj\n");
    };

    // 1: Catalog
    addObj(1, "<< /Type /Catalog /Pages 2 0 R >>");
    // 2: Pages
    addObj(2, "<< /Type /Pages /Kids [3 0 R 4 0 R] /Count 2 >>");
    // 3: Page 1
    addObj(3, "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] "
              "/Resources << /Font << /F1 5 0 R >> >> /Contents 6 0 R >>");
    // 4: Page 2
    addObj(4, "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] "
              "/Resources << /Font << /F1 5 0 R >> >> /Contents 7 0 R >>");
    // 5: Standard Type1 Font
    addObj(5, "<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>");

    const QByteArray stream1 = "BT /F1 18 Tf 72 720 Td (First Page Genesis Beacon) Tj ET\n";
    addObj(6, "<< /Length " + QByteArray::number(stream1.size()) + " >>\nstream\n" + stream1 + "endstream");

    const QByteArray stream2 = "BT /F1 18 Tf 72 720 Td (Second Page Nebula Archive) Tj ET\n";
    addObj(7, "<< /Length " + QByteArray::number(stream2.size()) + " >>\nstream\n" + stream2 + "endstream");

    // 8: Info dictionary
    addObj(8, "<< /Title (Minimal PDF Tome) /Author (Johannes Gutenberg) >>");

    const qint64 xrefOffset = pdf.size();
    pdf.append("xref\n");
    pdf.append("0 " + QByteArray::number(offsets.size() + 1) + "\n");
    pdf.append("0000000000 65535 f \n");
    for (qint64 off : offsets) {
        pdf.append(QStringLiteral("%1 00000 n \n").arg(off, 10, 10, QLatin1Char('0')).toLatin1());
    }
    pdf.append("trailer\n<< /Size " + QByteArray::number(offsets.size() + 1) + " /Root 1 0 R /Info 8 0 R >>\n");
    pdf.append("startxref\n" + QByteArray::number(xrefOffset) + "\n%%EOF\n");

    const QString outPath = QDir(dirPath).filePath(fileName);
    QFile f(outPath);
    if (!f.open(QIODevice::WriteOnly)) {
        return QString();
    }
    f.write(pdf);
    f.close();
    return outPath;
}

} // namespace

class ReaderTests : public QObject {
    Q_OBJECT

private slots:
    void testPathSanitization();
    void testValidEpubParsingAndCover();
    void testZipSlipRejection();
    void testTxtAndMarkdownParsing();
    void testPdfParsingAndImageProvider();
    void testLibraryManagerPersistenceAnnotationsAndSearch();
    void testLibraryFolderImportAndLinkedSync();
};

void ReaderTests::testPathSanitization() {
    QVERIFY(EpubParser::isSafeArchivePath(QStringLiteral("OEBPS/content.opf")));
    QVERIFY(EpubParser::isSafeArchivePath(QStringLiteral("META-INF/container.xml")));

    QVERIFY(!EpubParser::isSafeArchivePath(QStringLiteral("../evil.txt")));
    QVERIFY(!EpubParser::isSafeArchivePath(QStringLiteral("OEBPS/../../etc/passwd")));
    QVERIFY(!EpubParser::isSafeArchivePath(QStringLiteral("/etc/passwd")));
    QVERIFY(!EpubParser::isSafeArchivePath(QStringLiteral("\\windows\\system32")));
    QVERIFY(!EpubParser::isSafeArchivePath(QStringLiteral("C:/evil.txt")));
    QVERIFY(!EpubParser::isSafeArchivePath(QStringLiteral("%2e%2e/evil.txt")));

    QCOMPARE(EpubParser::resolveArchivePath(QStringLiteral("OEBPS/text"), QStringLiteral("../images/cover.png")),
             QStringLiteral("OEBPS/images/cover.png"));
    QVERIFY(EpubParser::resolveArchivePath(QStringLiteral("OEBPS"), QStringLiteral("../../escape.txt")).isEmpty());
}

void ReaderTests::testValidEpubParsingAndCover() {
    QTemporaryDir tmp;
    QVERIFY(tmp.isValid());

    const QString epubPath = createValidEpubFixture(tmp.path());
    QVERIFY(!epubPath.isEmpty());

    const QString coversDir = QDir(tmp.path()).filePath(QStringLiteral("covers"));
    const BookMetadata meta = EpubParser::parseMetadata(epubPath, coversDir, QStringLiteral("book-1"));
    QVERIFY2(meta.ok, qPrintable(meta.error));
    QCOMPARE(meta.title, QStringLiteral("The E-Ink Sanctuary"));
    QCOMPARE(meta.author, QStringLiteral("Ada Lovelace"));
    QCOMPARE(meta.format, QStringLiteral("epub"));
    QCOMPARE(meta.chapterCount, 2);
    QVERIFY(!meta.coverPath.isEmpty());
    QVERIFY(QFileInfo::exists(meta.coverPath));

    const ParsedBook parsed = EpubParser::parseBook(epubPath, coversDir, QStringLiteral("book-1"));
    QVERIFY2(parsed.ok, qPrintable(parsed.error));
    QCOMPARE(parsed.chapters.size(), 2);
    QCOMPARE(parsed.toc.size(), 2);
    QCOMPARE(parsed.toc[0].title, QStringLiteral("Prologue: Quiet Paper"));
    QCOMPARE(parsed.toc[0].index, 0);
    QCOMPARE(parsed.toc[1].title, QStringLiteral("Chapter II: Phosphor Glow"));
    QCOMPARE(parsed.toc[1].index, 1);

    // RichText formatting & script/style stripping
    QVERIFY(parsed.chapters[0].html.contains(QStringLiteral("<em>cotton rag</em>")));
    QVERIFY(parsed.chapters[0].html.contains(QStringLiteral("<b>remarkably calm</b>")));
    QVERIFY(parsed.chapters[0].html.contains(QStringLiteral("<blockquote>")));
    QVERIFY(!parsed.chapters[0].html.contains(QStringLiteral("alert(1)")));
    QVERIFY(parsed.chapters[0].plainText.contains(QStringLiteral("cotton rag")));
    QVERIFY(parsed.chapters[1].plainText.contains(QStringLiteral("serendipity")));
}

void ReaderTests::testZipSlipRejection() {
    QTemporaryDir tmp;
    QVERIFY(tmp.isValid());

    const QString badEpub = createZipSlipEpubFixture(tmp.path());
    QVERIFY(!badEpub.isEmpty());

    const BookMetadata meta = EpubParser::parseMetadata(badEpub);
    QVERIFY(!meta.ok);
    QVERIFY(meta.error.contains(QStringLiteral("Zip-Slip"), Qt::CaseInsensitive));

    const ParsedBook parsed = EpubParser::parseBook(badEpub);
    QVERIFY(!parsed.ok);
    QVERIFY(parsed.error.contains(QStringLiteral("Zip-Slip"), Qt::CaseInsensitive));

    // Ensure LibraryManager also refuses to import it and leaves zero books
    const QString libDir = QDir(tmp.path()).filePath(QStringLiteral("lib"));
    LibraryManager mgr(libDir);
    const QString importedId = mgr.importFile(badEpub);
    QVERIFY(importedId.isEmpty());
    QCOMPARE(mgr.books().size(), 0);
}

void ReaderTests::testTxtAndMarkdownParsing() {
    QTemporaryDir tmp;
    QVERIFY(tmp.isValid());

    // Markdown with multiple chapters
    const QString mdPath = QDir(tmp.path()).filePath(QStringLiteral("notes.md"));
    {
        QFile f(mdPath);
        QVERIFY(f.open(QIODevice::WriteOnly));
        f.write("# Field Manual\n\nIntro paragraph.\n\n## Alpha\n\nSome **bold** insight.\n\n## Beta\n\nSecond section with *emphasis*.\n");
    }
    const ParsedBook mdBook = EpubParser::parseBook(mdPath);
    QVERIFY2(mdBook.ok, qPrintable(mdBook.error));
    QCOMPARE(mdBook.title, QStringLiteral("Field Manual"));
    QCOMPARE(mdBook.format, QStringLiteral("md"));
    QVERIFY(mdBook.chapters.size() >= 2);
    QVERIFY(mdBook.chapters.last().html.contains(QStringLiteral("<em>emphasis</em>")));

    // Plain text with CHAPTER markers
    const QString txtPath = QDir(tmp.path()).filePath(QStringLiteral("novel.txt"));
    {
        QFile f(txtPath);
        QVERIFY(f.open(QIODevice::WriteOnly));
        f.write("CHAPTER 1: Dawn\n\nThe valley awoke in mist.\n\nCHAPTER 2: Dusk\n\nLanterns flickered along the ridge.\n");
    }
    const ParsedBook txtBook = EpubParser::parseBook(txtPath);
    QVERIFY2(txtBook.ok, qPrintable(txtBook.error));
    QCOMPARE(txtBook.format, QStringLiteral("txt"));
    QCOMPARE(txtBook.chapters.size(), 2);
    QCOMPARE(txtBook.chapters[0].title, QStringLiteral("CHAPTER 1: Dawn"));
    QCOMPARE(txtBook.chapters[1].title, QStringLiteral("CHAPTER 2: Dusk"));
    QVERIFY(txtBook.chapters[1].plainText.contains(QStringLiteral("Lanterns flickered")));
}

void ReaderTests::testPdfParsingAndImageProvider() {
    QTemporaryDir tmp;
    QVERIFY(tmp.isValid());

    const QString pdfPath = createMinimalPdfFixture(tmp.path());
    QVERIFY(!pdfPath.isEmpty());

    const QString coversDir = QDir(tmp.path()).filePath(QStringLiteral("covers"));
    const PdfDocumentInfo info = PdfParser::parseMetadata(pdfPath, coversDir, QStringLiteral("pdf-1"));
    QVERIFY2(info.ok, qPrintable(info.error));
    QCOMPARE(info.title, QStringLiteral("Minimal PDF Tome"));
    QCOMPARE(info.author, QStringLiteral("Johannes Gutenberg"));
    QCOMPARE(info.pageCount, 2);
    QVERIFY(!info.coverPath.isEmpty());
    QVERIFY(QFileInfo::exists(info.coverPath));

    const PdfPageText p0 = PdfParser::extractPageText(pdfPath, 0);
    QVERIFY(p0.plainText.contains(QStringLiteral("Genesis Beacon")));
    QVERIFY(p0.html.contains(QStringLiteral("<p>")));

    const PdfPageText p1 = PdfParser::extractPageText(pdfPath, 1);
    QVERIFY(p1.plainText.contains(QStringLiteral("Nebula Archive")));

    // Test PdfPageImageProvider rendering + LRU cache hit
    PdfPageImageProvider::registerBook(QStringLiteral("pdf-test-id"), pdfPath);
    PdfPageImageProvider provider;
    QSize sz1;
    const QImage img1 = provider.requestImage(QStringLiteral("pdf-test-id/0"), &sz1, QSize(400, 0));
    QVERIFY(!img1.isNull());
    QVERIFY(sz1.width() > 0 && sz1.height() > 0);

    // Second request hits cache
    QSize sz2;
    const QImage img2 = provider.requestImage(QStringLiteral("pdf-test-id/0"), &sz2, QSize(400, 0));
    QVERIFY(!img2.isNull());
    QCOMPARE(sz2, sz1);

    PdfPageImageProvider::unregisterBook(QStringLiteral("pdf-test-id"));
}

void ReaderTests::testLibraryManagerPersistenceAnnotationsAndSearch() {
    QTemporaryDir tmp;
    QVERIFY(tmp.isValid());

    const QString libDir = QDir(tmp.path()).filePath(QStringLiteral("library"));
    const QString epubPath = createValidEpubFixture(tmp.path());
    const QString pdfPath = createMinimalPdfFixture(tmp.path());

    QString epubId;
    QString pdfId;
    QString highlightId;

    {
        LibraryManager mgr(libDir);
        epubId = mgr.importFile(epubPath);
        QVERIFY(!epubId.isEmpty());
        pdfId = mgr.importFile(pdfPath);
        QVERIFY(!pdfId.isEmpty());
        QCOMPARE(mgr.books().size(), 2);

        // Open EPUB and navigate
        QVERIFY(mgr.openBook(epubId));
        QVERIFY(mgr.hasActiveBook());
        QVERIFY(!mgr.activeBookIsPdf());
        QCOMPARE(mgr.activeBookId(), epubId);
        QCOMPARE(mgr.chapterCount(), 2);
        QCOMPARE(mgr.currentChapterIndex(), 0);
        QCOMPARE(mgr.currentChapterTitle(), QStringLiteral("Prologue: Quiet Paper"));

        // Full-text search across chapters
        const QVariantList results = mgr.searchInActiveBook(QStringLiteral("serendipity"));
        QCOMPARE(results.size(), 2);
        QCOMPARE(results.first().toMap().value(QStringLiteral("chapterIndex")).toInt(), 1);
        QVERIFY(results.first().toMap().value(QStringLiteral("snippet")).toString().contains(QStringLiteral("serendipity")));

        mgr.nextChapter();
        QCOMPARE(mgr.currentChapterIndex(), 1);
        mgr.setScrollFraction(0.42);
        mgr.setBookSpreadMode(true);

        // Toggle bookmark ON
        QVERIFY(mgr.toggleBookmark());
        QVERIFY(mgr.currentChapterBookmarked());
        QCOMPARE(mgr.activeBookmarks().size(), 1);

        // Add highlight
        highlightId = mgr.addHighlight(QStringLiteral("secret keyword serendipity"),
                                       QStringLiteral("Great motif in ch2"),
                                       QStringLiteral("#FFB000"));
        QVERIFY(!highlightId.isEmpty());
        QCOMPARE(mgr.activeHighlights().size(), 1);

        // Export annotations to Markdown file + string
        const QString exportPath = QDir(tmp.path()).filePath(QStringLiteral("exported.md"));
        const QString md = mgr.exportAnnotationsToMarkdown(exportPath);
        QVERIFY(md.contains(QStringLiteral("# The E-Ink Sanctuary")));
        QVERIFY(md.contains(QStringLiteral("## Bookmarks")));
        QVERIFY(md.contains(QStringLiteral("secret keyword serendipity")));
        QVERIFY(md.contains(QStringLiteral("Great motif in ch2")));
        QVERIFY(QFileInfo::exists(exportPath));

        QFile exportedFile(exportPath);
        QVERIFY(exportedFile.open(QIODevice::ReadOnly));
        QCOMPARE(QString::fromUtf8(exportedFile.readAll()), md);
    }

    // Reopen LibraryManager from same directory to verify atomic JSON persistence
    {
        LibraryManager mgr2(libDir);
        QCOMPARE(mgr2.books().size(), 2);
        QCOMPARE(mgr2.lastOpenedBookId(), epubId);
        QVERIFY(mgr2.bookSpreadMode());

        QVERIFY(mgr2.openBook(epubId));
        QCOMPARE(mgr2.currentChapterIndex(), 1);
        QVERIFY(qAbs(mgr2.scrollFraction() - 0.42) < 0.01);
        QCOMPARE(mgr2.activeBookmarks().size(), 1);
        QCOMPARE(mgr2.activeHighlights().size(), 1);

        // Toggle bookmark OFF & remove highlight
        QVERIFY(!mgr2.toggleBookmark());
        QCOMPARE(mgr2.activeBookmarks().size(), 0);
        QVERIFY(mgr2.removeHighlight(highlightId));
        QCOMPARE(mgr2.activeHighlights().size(), 0);

        // Open PDF and search its pages
        QVERIFY(mgr2.openBook(pdfId));
        QVERIFY(mgr2.activeBookIsPdf());
        QCOMPARE(mgr2.chapterCount(), 2);
        const QVariantList pdfHits = mgr2.searchInActiveBook(QStringLiteral("Nebula"));
        QCOMPARE(pdfHits.size(), 1);
        QCOMPARE(pdfHits.first().toMap().value(QStringLiteral("chapterIndex")).toInt(), 1);

        // Remove book
        QVERIFY(mgr2.removeBook(epubId));
        QCOMPARE(mgr2.books().size(), 1);
    }
}

void ReaderTests::testLibraryFolderImportAndLinkedSync() {
    QTemporaryDir tmp;
    QVERIFY(tmp.isValid());

    const QString libDir = QDir(tmp.path()).filePath(QStringLiteral("library"));
    const QString importDir = QDir(tmp.path()).filePath(QStringLiteral("to_import"));
    const QString nestedDir = QDir(importDir).filePath(QStringLiteral("sub"));
    const QString linkedDir = QDir(tmp.path()).filePath(QStringLiteral("linked_books"));

    QVERIFY(QDir().mkpath(nestedDir));
    QVERIFY(QDir().mkpath(linkedDir));

    // Create files to import recursively
    {
        QFile f1(QDir(importDir).filePath(QStringLiteral("one.txt")));
        QVERIFY(f1.open(QIODevice::WriteOnly));
        f1.write("Book one body text.");

        QFile f2(QDir(nestedDir).filePath(QStringLiteral("two.md")));
        QVERIFY(f2.open(QIODevice::WriteOnly));
        f2.write("# Nested Book Two\n\nContent here.");
    }

    // Create linked book
    const QString linkedFile = QDir(linkedDir).filePath(QStringLiteral("synced.txt"));
    {
        QFile f(linkedFile);
        QVERIFY(f.open(QIODevice::WriteOnly));
        f.write("Synced external book text.");
    }

    LibraryManager mgr(libDir, linkedDir);
    // Linked folder synced automatically on load
    QCOMPARE(mgr.books().size(), 1);
    QCOMPARE(mgr.books().first().toMap().value(QStringLiteral("isLinked")).toBool(), true);

    // Recursive folder import
    const int imported = mgr.importFolder(importDir);
    QCOMPARE(imported, 2);
    QCOMPARE(mgr.books().size(), 3);

    // Re-importing same folder deduplicates cleanly
    QCOMPARE(mgr.importFolder(importDir), 0);
    QCOMPARE(mgr.books().size(), 3);

    // Removing the linked file on disk removes stale linked record on refresh
    QVERIFY(QFile::remove(linkedFile));
    mgr.refreshLibrary();
    QCOMPARE(mgr.books().size(), 2);
}

QTEST_GUILESS_MAIN(ReaderTests)
#include "reader_tests.moc"
