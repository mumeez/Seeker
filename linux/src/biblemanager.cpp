#include "biblemanager.h"

#include <QCoreApplication>
#include <QDateTime>
#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QRegularExpression>
#include <QSaveFile>
#include <QSet>
#include <QStandardPaths>
#include <QUrl>

#include <algorithm>
#include <array>

namespace {

struct BookEntry {
    int number;
    const char *name;
    const char *shortName;
    const char *testament;
    int chapterCount;
    const char *usfmCode;
};

constexpr std::array<BookEntry, 66> kCanon = {{
    // Old Testament (1..39, 929 chapters)
    { 1, "Genesis",         "Gen",   "OT",  50, "GEN" },
    { 2, "Exodus",          "Exod",  "OT",  40, "EXO" },
    { 3, "Leviticus",       "Lev",   "OT",  27, "LEV" },
    { 4, "Numbers",         "Num",   "OT",  36, "NUM" },
    { 5, "Deuteronomy",     "Deut",  "OT",  34, "DEU" },
    { 6, "Joshua",          "Josh",  "OT",  24, "JOS" },
    { 7, "Judges",          "Judg",  "OT",  21, "JDG" },
    { 8, "Ruth",            "Ruth",  "OT",   4, "RUT" },
    { 9, "1 Samuel",        "1 Sam", "OT",  31, "1SA" },
    {10, "2 Samuel",        "2 Sam", "OT",  24, "2SA" },
    {11, "1 Kings",         "1 Kgs", "OT",  22, "1KI" },
    {12, "2 Kings",         "2 Kgs", "OT",  25, "2KI" },
    {13, "1 Chronicles",    "1 Chr", "OT",  29, "1CH" },
    {14, "2 Chronicles",    "2 Chr", "OT",  36, "2CH" },
    {15, "Ezra",            "Ezra",  "OT",  10, "EZR" },
    {16, "Nehemiah",        "Neh",   "OT",  13, "NEH" },
    {17, "Esther",          "Esth",  "OT",  10, "EST" },
    {18, "Job",             "Job",   "OT",  42, "JOB" },
    {19, "Psalms",          "Ps",    "OT", 150, "PSA" },
    {20, "Proverbs",        "Prov",  "OT",  31, "PRO" },
    {21, "Ecclesiastes",    "Eccl",  "OT",  12, "ECC" },
    {22, "Song of Solomon", "Song",  "OT",   8, "SNG" },
    {23, "Isaiah",          "Isa",   "OT",  66, "ISA" },
    {24, "Jeremiah",        "Jer",   "OT",  52, "JER" },
    {25, "Lamentations",    "Lam",   "OT",   5, "LAM" },
    {26, "Ezekiel",         "Ezek",  "OT",  48, "EZK" },
    {27, "Daniel",          "Dan",   "OT",  12, "DAN" },
    {28, "Hosea",           "Hos",   "OT",  14, "HOS" },
    {29, "Joel",            "Joel",  "OT",   3, "JOL" },
    {30, "Amos",            "Amos",  "OT",   9, "AMO" },
    {31, "Obadiah",         "Obad",  "OT",   1, "OBA" },
    {32, "Jonah",           "Jonah", "OT",   4, "JON" },
    {33, "Micah",           "Mic",   "OT",   7, "MIC" },
    {34, "Nahum",           "Nah",   "OT",   3, "NAM" },
    {35, "Habakkuk",        "Hab",   "OT",   3, "HAB" },
    {36, "Zephaniah",       "Zeph",  "OT",   3, "ZEP" },
    {37, "Haggai",          "Hag",   "OT",   2, "HAG" },
    {38, "Zechariah",       "Zech",  "OT",  14, "ZEC" },
    {39, "Malachi",         "Mal",   "OT",   4, "MAL" },
    // New Testament (40..66, 260 chapters)
    {40, "Matthew",         "Matt",  "NT",  28, "MAT" },
    {41, "Mark",            "Mark",  "NT",  16, "MRK" },
    {42, "Luke",            "Luke",  "NT",  24, "LUK" },
    {43, "John",            "John",  "NT",  21, "JHN" },
    {44, "Acts",            "Acts",  "NT",  28, "ACT" },
    {45, "Romans",          "Rom",   "NT",  16, "ROM" },
    {46, "1 Corinthians",   "1 Cor", "NT",  16, "1CO" },
    {47, "2 Corinthians",   "2 Cor", "NT",  13, "2CO" },
    {48, "Galatians",       "Gal",   "NT",   6, "GAL" },
    {49, "Ephesians",       "Eph",   "NT",   6, "EPH" },
    {50, "Philippians",     "Phil",  "NT",   4, "PHP" },
    {51, "Colossians",      "Col",   "NT",   4, "COL" },
    {52, "1 Thessalonians", "1 Thess","NT",  5, "1TH" },
    {53, "2 Thessalonians", "2 Thess","NT",  3, "2TH" },
    {54, "1 Timothy",       "1 Tim", "NT",   6, "1TI" },
    {55, "2 Timothy",       "2 Tim", "NT",   4, "2TI" },
    {56, "Titus",           "Titus", "NT",   3, "TIT" },
    {57, "Philemon",        "Phlm",  "NT",   1, "PHM" },
    {58, "Hebrews",         "Heb",   "NT",  13, "HEB" },
    {59, "James",           "Jas",   "NT",   5, "JAS" },
    {60, "1 Peter",         "1 Pet", "NT",   5, "1PE" },
    {61, "2 Peter",         "2 Pet", "NT",   3, "2PE" },
    {62, "1 John",          "1 John","NT",   5, "1JN" },
    {63, "2 John",          "2 John","NT",   1, "2JN" },
    {64, "3 John",          "3 John","NT",   1, "3JN" },
    {65, "Jude",            "Jude",  "NT",   1, "JUD" },
    {66, "Revelation",      "Rev",   "NT",  22, "REV" }
}};

constexpr int kTotalChapters = 1189;

struct CrossRefEntry {
    int verse;
    const char *kind;
    const char *label;
    const char *detail;
    int targetBook;
    int targetChapter;
};

QVariantMap makeCrossRef(const CrossRefEntry &e) {
    QVariantMap m;
    m.insert(QStringLiteral("verse"), e.verse);
    m.insert(QStringLiteral("kind"), QString::fromUtf8(e.kind));
    m.insert(QStringLiteral("label"), QString::fromUtf8(e.label));
    m.insert(QStringLiteral("detail"), QString::fromUtf8(e.detail));
    m.insert(QStringLiteral("targetBookNumber"), e.targetBook);
    m.insert(QStringLiteral("targetChapter"), e.targetChapter);
    return m;
}

QVariantList makeBundledVerses(int bookNumber, int chapter, std::initializer_list<const char *> texts) {
    QVariantList list;
    list.reserve(static_cast<int>(texts.size()));
    int vNum = 1;
    for (const char *raw : texts) {
        const QString text = QString::fromUtf8(raw);
        QVariantMap vm;
        vm.insert(QStringLiteral("pk"), bookNumber * 1000000 + chapter * 1000 + vNum);
        vm.insert(QStringLiteral("verse"), vNum);
        vm.insert(QStringLiteral("text"), text);
        vm.insert(QStringLiteral("richText"), text.toHtmlEscaped());
        vm.insert(QStringLiteral("isRedLetter"), false);
        list.append(vm);
        ++vNum;
    }
    return list;
}

QString decodeHtmlEntities(QString s) {
    s.replace(QStringLiteral("&nbsp;"), QStringLiteral(" "));
    s.replace(QStringLiteral("&amp;"), QStringLiteral("&"));
    s.replace(QStringLiteral("&lt;"), QStringLiteral("<"));
    s.replace(QStringLiteral("&gt;"), QStringLiteral(">"));
    s.replace(QStringLiteral("&quot;"), QStringLiteral("\""));
    s.replace(QStringLiteral("&#39;"), QStringLiteral("'"));
    s.replace(QStringLiteral("&apos;"), QStringLiteral("'"));
    s.replace(QStringLiteral("&rsquo;"), QStringLiteral("\u2019"));
    s.replace(QStringLiteral("&lsquo;"), QStringLiteral("\u2018"));
    s.replace(QStringLiteral("&rdquo;"), QStringLiteral("\u201D"));
    s.replace(QStringLiteral("&ldquo;"), QStringLiteral("\u201C"));
    s.replace(QStringLiteral("&mdash;"), QStringLiteral("\u2014"));
    s.replace(QStringLiteral("&ndash;"), QStringLiteral("\u2013"));
    s.replace(QStringLiteral("&hellip;"), QStringLiteral("\u2026"));

    static const QRegularExpression numericEntity(QStringLiteral("&#(\\d+);"));
    auto it = numericEntity.globalMatch(s);
    QList<QRegularExpressionMatch> matches;
    while (it.hasNext())
        matches.append(it.next());
    for (int i = matches.size() - 1; i >= 0; --i) {
        const auto &m = matches.at(i);
        bool ok = false;
        const uint code = m.captured(1).toUInt(&ok);
        if (ok && code > 0 && code <= 0x10FFFF && (code < 0xD800 || code > 0xDFFF)) {
            const char32_t codePoint = static_cast<char32_t>(code);
            s.replace(m.capturedStart(), m.capturedLength(), QString::fromUcs4(&codePoint, 1));
        }
    }
    return s;
}

QString defaultSeekerDataDir() {
    QString docs = QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation);
    if (docs.isEmpty())
        docs = QDir::homePath() + QStringLiteral("/Documents");
    return docs + QStringLiteral("/Seeker");
}

} // namespace

BibleManager::BibleManager(const QString &dataDir, QObject *parent)
    : QObject(parent)
    , m_dataDir(dataDir.isEmpty() ? defaultSeekerDataDir() : dataDir)
    , m_cacheDir(m_dataDir + QStringLiteral("/BibleCache"))
    , m_books(buildCanonList())
    , m_translations(buildTranslationsList())
    , m_bindings(buildBindingsList())
    , m_network(new QNetworkAccessManager(this)) {
    QDir().mkpath(m_dataDir);
    QDir().mkpath(m_cacheDir);

    initDefaultRibbons();
    loadRibbons();
    loadHighlights();
    loadNotes();

    loadCurrentChapter();
    loadSecondaryChapter();
}

BibleManager::~BibleManager() {
    if (QNetworkReply *r = m_primaryReply.data()) {
        m_primaryReply = nullptr;
        r->disconnect(this);
        r->abort();
        r->deleteLater();
    }
    if (QNetworkReply *r = m_secondaryReply.data()) {
        m_secondaryReply = nullptr;
        r->disconnect(this);
        r->abort();
        r->deleteLater();
    }
}

const BibleManager::BookInfo *BibleManager::findBook(int bookNumber) {
    if (bookNumber < 1 || bookNumber > static_cast<int>(kCanon.size()))
        return nullptr;
    static std::array<BookInfo, 66> s_info{};
    static const bool s_init = []() {
        for (size_t i = 0; i < kCanon.size(); ++i) {
            s_info[i] = BookInfo{
                kCanon[i].number,
                kCanon[i].name,
                kCanon[i].shortName,
                kCanon[i].testament,
                kCanon[i].chapterCount,
                kCanon[i].usfmCode
            };
        }
        return true;
    }();
    (void)s_init;
    return &s_info[static_cast<size_t>(bookNumber - 1)];
}

QVariantList BibleManager::buildCanonList() {
    QVariantList list;
    list.reserve(static_cast<int>(kCanon.size()));
    for (const auto &b : kCanon) {
        QVariantMap m;
        m.insert(QStringLiteral("bookNumber"), b.number);
        m.insert(QStringLiteral("name"), QString::fromUtf8(b.name));
        m.insert(QStringLiteral("shortName"), QString::fromUtf8(b.shortName));
        m.insert(QStringLiteral("testament"), QString::fromUtf8(b.testament));
        m.insert(QStringLiteral("chapterCount"), b.chapterCount);
        m.insert(QStringLiteral("usfmCode"), QString::fromUtf8(b.usfmCode));
        list.append(m);
    }
    return list;
}

QVariantList BibleManager::buildTranslationsList() {
    auto makeTranslation = [](const QString &slug,
                              const QString &shortName,
                              const QString &fullName,
                              const QString &description) {
        QVariantMap m;
        m.insert(QStringLiteral("id"), slug);
        m.insert(QStringLiteral("slug"), slug);
        m.insert(QStringLiteral("shortName"), shortName);
        m.insert(QStringLiteral("displayName"), shortName);
        m.insert(QStringLiteral("name"), fullName);
        m.insert(QStringLiteral("fullName"), fullName);
        m.insert(QStringLiteral("description"), description);
        return m;
    };

    return QVariantList{
        makeTranslation(QStringLiteral("KJV"),
                        QStringLiteral("KJV"),
                        QStringLiteral("King James Version (1769)"),
                        QStringLiteral("Public Domain · Classic traditional")),
        makeTranslation(QStringLiteral("BSB"),
                        QStringLiteral("BSB"),
                        QStringLiteral("Berean Standard Bible"),
                        QStringLiteral("Public Domain (CC0) · Modern balanced")),
        makeTranslation(QStringLiteral("FBV"),
                        QStringLiteral("FBV"),
                        QStringLiteral("Free Bible Version"),
                        QStringLiteral("CC BY-SA 4.0 · Readable modern"))
    };
}

QVariantList BibleManager::buildBindingsList() {
    auto makeBinding = [](const QString &id,
                          const QString &name,
                          const QString &textureId,
                          const QString &leatherTop,
                          const QString &leatherBottom,
                          const QString &linerColor,
                          const QString &stitchColor,
                          const QString &goldFoil,
                          const QString &artGilt,
                          const QStringList &ribbonColors) {
        QVariantMap m;
        m.insert(QStringLiteral("id"), id);
        m.insert(QStringLiteral("name"), name);
        m.insert(QStringLiteral("textureId"), textureId);
        m.insert(QStringLiteral("leatherTop"), leatherTop);
        m.insert(QStringLiteral("leatherBottom"), leatherBottom);
        m.insert(QStringLiteral("linerColor"), linerColor);
        m.insert(QStringLiteral("stitchColor"), stitchColor);
        m.insert(QStringLiteral("goldFoil"), goldFoil);
        m.insert(QStringLiteral("artGilt"), artGilt);
        m.insert(QStringLiteral("ribbonColors"), QVariant::fromValue(ribbonColors));
        return m;
    };

    return QVariantList{
        makeBinding(QStringLiteral("imperialBlue"),
                    QStringLiteral("Imperial Blue"),
                    QStringLiteral("leather_imperial_blue_albedo"),
                    QStringLiteral("#1E3557"), QStringLiteral("#101E33"),
                    QStringLiteral("#13223A"), QStringLiteral("#2F4E7A"),
                    QStringLiteral("#E5C168"), QStringLiteral("#A8262A"),
                    {QStringLiteral("#1E3A63"), QStringLiteral("#8C2228"), QStringLiteral("#C8A04A")}),
        makeBinding(QStringLiteral("britishTan"),
                    QStringLiteral("British Tan"),
                    QStringLiteral("leather_british_tan_albedo"),
                    QStringLiteral("#8F4F26"), QStringLiteral("#5B2F13"),
                    QStringLiteral("#4B260F"), QStringLiteral("#B5713E"),
                    QStringLiteral("#EAC97A"), QStringLiteral("#A8262A"),
                    {QStringLiteral("#5C3016"), QStringLiteral("#C8A04A"), QStringLiteral("#D8CEB8")}),
        makeBinding(QStringLiteral("firebrickRed"),
                    QStringLiteral("Firebrick Red"),
                    QStringLiteral("leather_firebrick_red_albedo"),
                    QStringLiteral("#732026"), QStringLiteral("#451014"),
                    QStringLiteral("#3D0D11"), QStringLiteral("#98363D"),
                    QStringLiteral("#E5C168"), QStringLiteral("#A8262A"),
                    {QStringLiteral("#7A1C22"), QStringLiteral("#C8A04A"), QStringLiteral("#262628")}),
        makeBinding(QStringLiteral("blackGoatskin"),
                    QStringLiteral("Black Goatskin"),
                    QStringLiteral("leather_black_goatskin_albedo"),
                    QStringLiteral("#262629"), QStringLiteral("#101012"),
                    QStringLiteral("#161618"), QStringLiteral("#3E3E44"),
                    QStringLiteral("#E5C168"), QStringLiteral("#A8262A"),
                    {QStringLiteral("#7E1F26"), QStringLiteral("#C8A04A"), QStringLiteral("#222224")}),
        makeBinding(QStringLiteral("forestGreen"),
                    QStringLiteral("Forest Green"),
                    QStringLiteral("leather_forest_green_albedo"),
                    QStringLiteral("#1E4534"), QStringLiteral("#0F261C"),
                    QStringLiteral("#122C20"), QStringLiteral("#32644D"),
                    QStringLiteral("#E5C168"), QStringLiteral("#A8262A"),
                    {QStringLiteral("#1F4B36"), QStringLiteral("#C8A04A"), QStringLiteral("#D8CEB8")})
    };
}

QString BibleManager::currentBookName() const {
    if (const auto *b = findBook(m_currentBookNumber))
        return QString::fromUtf8(b->name);
    return QStringLiteral("Genesis");
}

int BibleManager::currentChapterCount() const {
    if (const auto *b = findBook(m_currentBookNumber))
        return b->chapterCount;
    return 50;
}

double BibleManager::readingProgress() const {
    int prior = 0;
    for (const auto &b : kCanon) {
        if (b.number < m_currentBookNumber)
            prior += b.chapterCount;
        else
            break;
    }
    const int current = prior + std::max(1, m_currentChapter) - 1;
    return std::clamp(static_cast<double>(current) / static_cast<double>(kTotalChapters - 1), 0.0, 1.0);
}

QString BibleManager::normalizeSlug(const QString &slug) {
    const QString upper = slug.trimmed().toUpper();
    if (upper == QStringLiteral("KJV") || upper == QStringLiteral("1611 KJV") || upper == QStringLiteral("ENG_KJV"))
        return QStringLiteral("KJV");
    if (upper == QStringLiteral("BSB"))
        return QStringLiteral("BSB");
    if (upper == QStringLiteral("FBV") || upper == QStringLiteral("ENG_FBV"))
        return QStringLiteral("FBV");
    return QStringLiteral("KJV");
}

QString BibleManager::helloAOIdForSlug(const QString &slug) {
    const QString norm = normalizeSlug(slug);
    if (norm == QStringLiteral("BSB"))
        return QStringLiteral("BSB");
    if (norm == QStringLiteral("FBV"))
        return QStringLiteral("eng_fbv");
    return QStringLiteral("eng_kjv");
}

QString BibleManager::verseKey(int bookNumber, int chapter, int verse) {
    return QStringLiteral("%1-%2-%3").arg(bookNumber).arg(chapter).arg(verse);
}

bool BibleManager::isRedLetterVerse(int bookNumber, int chapter, int verse) {
    if (bookNumber == 40 && chapter == 5)
        return verse >= 3 && verse <= 48;
    if (bookNumber == 43 && chapter == 1) {
        return verse == 38 || verse == 39 || verse == 42 || verse == 43
            || verse == 47 || verse == 48 || verse == 50 || verse == 51;
    }
    if (bookNumber == 43 && chapter == 3) {
        return verse == 3 || verse == 5 || (verse >= 6 && verse <= 8)
            || verse == 10 || (verse >= 11 && verse <= 21);
    }
    if (bookNumber == 66 && chapter == 21)
        return verse >= 5 && verse <= 8;
    return false;
}

QVariantList BibleManager::bundledChapter(int bookNumber, int chapter) {
    auto decorateRedLetter = [bookNumber, chapter](QVariantList list) {
        for (QVariant &item : list) {
            QVariantMap m = item.toMap();
            const int v = m.value(QStringLiteral("verse")).toInt();
            if (isRedLetterVerse(bookNumber, chapter, v)) {
                m.insert(QStringLiteral("isRedLetter"), true);
            }
            item = m;
        }
        return list;
    };

    if (bookNumber == 1 && chapter == 1) {
        return decorateRedLetter(makeBundledVerses(1, 1, {
            "In the beginning God created the heaven and the earth.",
            "And the earth was without form, and void; and darkness was upon the face of the deep. And the Spirit of God moved upon the face of the waters.",
            "And God said, Let there be light: and there was light.",
            "And God saw the light, that it was good: and God divided the light from the darkness.",
            "And God called the light Day, and the darkness he called Night. And the evening and the morning were the first day.",
            "And God said, Let there be a firmament in the midst of the waters, and let it divide the waters from the waters.",
            "And God made the firmament, and divided the waters which were under the firmament from the waters which were above the firmament: and it was so.",
            "And God called the firmament Heaven. And the evening and the morning were the second day.",
            "And God said, Let the waters under the heaven be gathered together unto one place, and let the dry land appear: and it was so.",
            "And God called the dry land Earth; and the gathering together of the waters called he Seas: and God saw that it was good.",
            "And God said, Let the earth bring forth grass, the herb yielding seed, and the fruit tree yielding fruit after his kind, whose seed is in itself, upon the earth: and it was so.",
            "And the earth brought forth grass, and herb yielding seed after his kind, and the tree yielding fruit, whose seed was in itself, after his kind: and God saw that it was good.",
            "And the evening and the morning were the third day.",
            "And God said, Let there be lights in the firmament of the heaven to divide the day from the night; and let them be for signs, and for seasons, and for days, and years:",
            "And let them be for lights in the firmament of the heaven to give light upon the earth: and it was so.",
            "And God made two great lights; the greater light to rule the day, and the lesser light to rule the night: he made the stars also.",
            "And God set them in the firmament of the heaven to give light upon the earth,",
            "And to rule over the day and over the night, and to divide the light from the darkness: and God saw that it was good.",
            "And the evening and the morning were the fourth day.",
            "And God said, Let the waters bring forth abundantly the moving creature that hath life, and fowl that may fly above the earth in the open firmament of heaven.",
            "And God created great whales, and every living creature that moveth, which the waters brought forth abundantly, after their kind, and every winged fowl after his kind: and God saw that it was good.",
            "And God blessed them, saying, Be fruitful, and multiply, and fill the waters in the seas, and let fowl multiply in the earth.",
            "And the evening and the morning were the fifth day.",
            "And God said, Let the earth bring forth the living creature after his kind, cattle, and creeping thing, and beast of the earth after his kind: and it was so.",
            "And God made the beast of the earth after his kind, and cattle after their kind, and every thing that creepeth upon the earth after his kind: and God saw that it was good.",
            "And God said, Let us make man in our image, after our likeness: and let them have dominion over the fish of the sea, and over the fowl of the air, and over the cattle, and over all the earth, and over every creeping thing that creepeth upon the earth.",
            "So God created man in his own image, in the image of God created he him; male and female created he them.",
            "And God blessed them, and God said unto them, Be fruitful, and multiply, and replenish the earth, and subdue it: and have dominion over the fish of the sea, and over the fowl of the air, and over every living thing that moveth upon the earth.",
            "And God said, Behold, I have given you every herb bearing seed, which is upon the face of all the earth, and every tree, in the which is the fruit of a tree yielding seed; to you it shall be for meat.",
            "And to every beast of the earth, and to every fowl of the air, and to every thing that creepeth upon the earth, wherein there is life, I have given every green herb for meat: and it was so.",
            "And God saw every thing that he had made, and, behold, it was very good. And the evening and the morning were the sixth day."
        }));
    }

    if (bookNumber == 19 && chapter == 23) {
        return decorateRedLetter(makeBundledVerses(19, 23, {
            "The LORD is my shepherd; I shall not want.",
            "He maketh me to lie down in green pastures: he leadeth me beside the still waters.",
            "He restoreth my soul: he leadeth me in the paths of righteousness for his name's sake.",
            "Yea, though I walk through the valley of the shadow of death, I will fear no evil: for thou art with me; thy rod and thy staff they comfort me.",
            "Thou preparest a table before me in the presence of mine enemies: thou anointest my head with oil; my cup runneth over.",
            "Surely goodness and mercy shall follow me all the days of my life: and I will dwell in the house of the LORD for ever."
        }));
    }

    if (bookNumber == 43 && chapter == 1) {
        return decorateRedLetter(makeBundledVerses(43, 1, {
            "In the beginning was the Word, and the Word was with God, and the Word was God.",
            "The same was in the beginning with God.",
            "All things were made by him; and without him was not any thing made that was made.",
            "In him was life; and the life was the light of men.",
            "And the light shineth in darkness; and the darkness comprehended it not.",
            "There was a man sent from God, whose name was John.",
            "The same came for a witness, to bear witness of the Light, that all men through him might believe.",
            "He was not that Light, but was sent to bear witness of that Light.",
            "That was the true Light, which lighteth every man that cometh into the world.",
            "He was in the world, and the world was made by him, and the world knew him not.",
            "He came unto his own, and his own received him not.",
            "But as many as received him, to them gave he power to become the sons of God, even to them that believe on his name:",
            "Which were born, not of blood, nor of the will of the flesh, nor of the will of man, but of God.",
            "And the Word was made flesh, and dwelt among us, (and we beheld his glory, the glory as of the only begotten of the Father,) full of grace and truth.",
            "John bare witness of him, and cried, saying, This was he of whom I spake, He that cometh after me is preferred before me: for he was before me.",
            "And of his fulness have all we received, and grace for grace.",
            "For the law was given by Moses, but grace and truth came by Jesus Christ.",
            "No man hath seen God at any time; the only begotten Son, which is in the bosom of the Father, he hath declared him.",
            "And this is the record of John, when the Jews sent priests and Levites from Jerusalem to ask him, Who art thou?",
            "And he confessed, and denied not; but confessed, I am not the Christ.",
            "And they asked him, What then? Art thou Elias? And he saith, I am not. Art thou that prophet? And he answered, No.",
            "Then said they unto him, Who art thou? that we may give an answer to them that sent us. What sayest thou of thyself?",
            "He said, I am the voice of one crying in the wilderness, Make straight the way of the Lord, as said the prophet Esaias.",
            "And they which were sent were of the Pharisees.",
            "And they asked him, and said unto him, Why baptizest thou then, if thou be not that Christ, nor Elias, neither that prophet?",
            "John answered them, saying, I baptize with water: but there standeth one among you, whom ye know not;",
            "He it is, who coming after me is preferred before me, whose shoe's latchet I am not worthy to unloose.",
            "These things were done in Bethabara beyond Jordan, where John was baptizing.",
            "The next day John seeth Jesus coming unto him, and saith, Behold the Lamb of God, which taketh away the sin of the world.",
            "This is he of whom I said, After me cometh a man which is preferred before me: for he was before me.",
            "And I knew him not: but that he should be made manifest to Israel, therefore am I come baptizing with water.",
            "And John bare record, saying, I saw the Spirit descending from heaven like a dove, and it abode upon him.",
            "And I knew him not: but he that sent me to baptize with water, the same said unto me, Upon whom thou shalt see the Spirit descending, and remaining on him, the same is he which baptizeth with the Holy Ghost.",
            "And I saw, and bare record that this is the Son of God.",
            "Again the next day after John stood, and two of his disciples;",
            "And looking upon Jesus as he walked, he saith, Behold the Lamb of God!",
            "And the two disciples heard him speak, and they followed Jesus.",
            "Then Jesus turned, and saw them following, and saith unto them, What seek ye? They said unto him, Rabbi, (which is to say, being interpreted, Master,) where dwellest thou?",
            "He saith unto them, Come and see. They came and saw where he dwelt, and abode with him that day: for it was about the tenth hour.",
            "One of the two which heard John speak, and followed him, was Andrew, Simon Peter's brother.",
            "He first findeth his own brother Simon, and saith unto him, We have found the Messias, which is, being interpreted, the Christ.",
            "And he brought him to Jesus. And when Jesus beheld him, he said, Thou art Simon the son of Jona: thou shalt be called Cephas, which is by interpretation, A stone.",
            "The day following Jesus would go forth into Galilee, and findeth Philip, and saith unto him, Follow me.",
            "Now Philip was of Bethsaida, the city of Andrew and Peter.",
            "Philip findeth Nathanael, and saith unto him, We have found him, of whom Moses in the law, and the prophets, did write, Jesus of Nazareth, the son of Joseph.",
            "And Nathanael said unto him, Can there any good thing come out of Nazareth? Philip saith unto him, Come and see.",
            "Jesus saw Nathanael coming to him, and saith of him, Behold an Israelite indeed, in whom is no guile!",
            "Nathanael saith unto him, Whence knowest thou me? Jesus answered and said unto him, Before that Philip called thee, when thou wast under the fig tree, I saw thee.",
            "Nathanael answered and saith unto him, Rabbi, thou art the Son of God; thou art the King of Israel.",
            "Jesus answered and said unto him, Because I said unto thee, I saw thee under the fig tree, believest thou? thou shalt see greater things than these.",
            "And he saith unto him, Verily, verily, I say unto you, Hereafter ye shall see heaven open, and the angels of God ascending and descending upon the Son of man."
        }));
    }

    if (bookNumber == 43 && chapter == 3) {
        return decorateRedLetter(makeBundledVerses(43, 3, {
            "There was a man of the Pharisees, named Nicodemus, a ruler of the Jews:",
            "The same came to Jesus by night, and said unto him, Rabbi, we know that thou art a teacher come from God: for no man can do these miracles that thou doest, except God be with him.",
            "Jesus answered and said unto him, Verily, verily, I say unto thee, Except a man be born again, he cannot see the kingdom of God.",
            "Nicodemus saith unto him, How can a man be born when he is old? can he enter the second time into his mother's womb, and be born?",
            "Jesus answered, Verily, verily, I say unto thee, Except a man be born of water and of the Spirit, he cannot enter into the kingdom of God.",
            "That which is born of the flesh is flesh; and that which is born of the Spirit is spirit.",
            "Marvel not that I said unto thee, Ye must be born again.",
            "The wind bloweth where it listeth, and thou hearest the sound thereof, but canst not tell whence it cometh, and whither it goeth: so is every one that is born of the Spirit.",
            "Nicodemus answered and said unto him, How can these things be?",
            "Jesus answered and said unto him, Art thou a master of Israel, and knowest not these things?",
            "Verily, verily, I say unto thee, We speak that we do know, and testify that we have seen; and ye receive not our witness.",
            "If I have told you earthly things, and ye believe not, how shall ye believe, if I tell you of heavenly things?",
            "And no man hath ascended up to heaven, but he that came down from heaven, even the Son of man which is in heaven.",
            "And as Moses lifted up the serpent in the wilderness, even so must the Son of man be lifted up:",
            "That whosoever believeth in him should not perish, but have eternal life.",
            "For God so loved the world, that he gave his only begotten Son, that whosoever believeth in him should not perish, but have everlasting life.",
            "For God sent not his Son into the world to condemn the world; but that the world through him might be saved.",
            "He that believeth on him is not condemned: but he that believeth not is condemned already, because he hath not believed in the name of the only begotten Son of God.",
            "And this is the condemnation, that light came into the world, and men loved darkness rather than light, because their deeds were evil.",
            "For every one that doeth evil hateth the light, neither cometh to the light, lest his deeds should be reproved.",
            "But he that doeth truth cometh to the light, that his deeds may be made manifest, that they are wrought in God.",
            "After these things came Jesus and his disciples into the land of Judaea; and there he tarried with them, and baptized.",
            "And John also was baptizing in Aenon near to Salim, because there was much water there: and they came, and were baptized.",
            "For John was not yet cast into prison.",
            "Then there arose a question between some of John's disciples and the Jews about purifying.",
            "And they came unto John, and said unto him, Rabbi, he that was with thee beyond Jordan, to whom thou barest witness, behold, the same baptizeth, and all men come to him.",
            "John answered and said, A man can receive nothing, except it be given him from heaven.",
            "Ye yourselves bear me witness, that I said, I am not the Christ, but that I am sent before him.",
            "He that hath the bride is the bridegroom: but the friend of the bridegroom, which standeth and heareth him, rejoiceth greatly because of the bridegroom's voice: this my joy therefore is fulfilled.",
            "He must increase, but I must decrease.",
            "He that cometh from above is above all: he that is of the earth is earthly, and speaketh of the earth: he that cometh from heaven is above all.",
            "And what he hath seen and heard, that he testifieth; and no man receiveth his testimony.",
            "He that hath received his testimony hath set to his seal that God is true.",
            "For he whom God hath sent speaketh the words of God: for God giveth not the Spirit by measure unto him.",
            "The Father loveth the Son, and hath given all things into his hand.",
            "He that believeth on the Son hath everlasting life: and he that believeth not the Son shall not see life; but the wrath of God abideth on him."
        }));
    }

    if (bookNumber == 45 && chapter == 8) {
        return decorateRedLetter(makeBundledVerses(45, 8, {
            "There is therefore now no condemnation to them which are in Christ Jesus, who walk not after the flesh, but after the Spirit.",
            "For the law of the Spirit of life in Christ Jesus hath made me free from the law of sin and death.",
            "For what the law could not do, in that it was weak through the flesh, God sending his own Son in the likeness of sinful flesh, and for sin, condemned sin in the flesh:",
            "That the righteousness of the law might be fulfilled in us, who walk not after the flesh, but after the Spirit.",
            "For they that are after the flesh do mind the things of the flesh; but they that are after the Spirit the things of the Spirit.",
            "For to be carnally minded is death; but to be spiritually minded is life and peace.",
            "Because the carnal mind is enmity against God: for it is not subject to the law of God, neither indeed can be.",
            "So then they that are in the flesh cannot please God.",
            "But ye are not in the flesh, but in the Spirit, if so be that the Spirit of God dwell in you. Now if any man have not the Spirit of Christ, he is none of his.",
            "And if Christ be in you, the body is dead because of sin; but the Spirit is life because of righteousness.",
            "But if the Spirit of him that raised up Jesus from the dead dwell in you, he that raised up Christ from the dead shall also quicken your mortal bodies by his Spirit that dwelleth in you.",
            "Therefore, brethren, we are debtors, not to the flesh, to live after the flesh.",
            "For if ye live after the flesh, ye shall die: but if ye through the Spirit do mortify the deeds of the body, ye shall live.",
            "For as many as are led by the Spirit of God, they are the sons of God.",
            "For ye have not received the spirit of bondage again to fear; but ye have received the Spirit of adoption, whereby we cry, Abba, Father.",
            "The Spirit itself beareth witness with our spirit, that we are the children of God:",
            "And if children, then heirs; heirs of God, and joint-heirs with Christ; if so be that we suffer with him, that we may be also glorified together.",
            "For I reckon that the sufferings of this present time are not worthy to be compared with the glory which shall be revealed in us.",
            "For the earnest expectation of the creature waiteth for the manifestation of the sons of God.",
            "For the creature was made subject to vanity, not willingly, but by reason of him who hath subjected the same in hope,",
            "Because the creature itself also shall be delivered from the bondage of corruption into the glorious liberty of the children of God.",
            "For we know that the whole creation groaneth and travaileth in pain together until now.",
            "And not only they, but ourselves also, which have the firstfruits of the Spirit, even we ourselves groan within ourselves, waiting for the adoption, to wit, the redemption of our body.",
            "For we are saved by hope: but hope that is seen is not hope: for what a man seeth, why doth he yet hope for?",
            "But if we hope for that we see not, then do we with patience wait for it.",
            "Likewise the Spirit also helpeth our infirmities: for we know not what we should pray for as we ought: but the Spirit itself maketh intercession for us with groanings which cannot be uttered.",
            "And he that searcheth the hearts knoweth what is the mind of the Spirit, because he maketh intercession for the saints according to the will of God.",
            "And we know that all things work together for good to them that love God, to them who are the called according to his purpose.",
            "For whom he did foreknow, he also did predestinate to be conformed to the image of his Son, that he might be the firstborn among many brethren.",
            "Moreover whom he did predestinate, them he also called: and whom he called, them he also justified: and whom he justified, them he also glorified.",
            "What shall we then say to these things? If God be for us, who can be against us?",
            "He that spared not his own Son, but delivered him up for us all, how shall he not with him also freely give us all things?",
            "Who shall lay any thing to the charge of God's elect? It is God that justifieth.",
            "Who is he that condemneth? It is Christ that died, yea rather, that is risen again, who is even at the right hand of God, who also maketh intercession for us.",
            "Who shall separate us from the love of Christ? shall tribulation, or distress, or persecution, or famine, or nakedness, or peril, or sword?",
            "As it is written, For thy sake we are killed all the day long; we are accounted as sheep for the slaughter.",
            "Nay, in all these things we are more than conquerors through him that loved us.",
            "For I am persuaded, that neither death, nor life, nor angels, nor principalities, nor powers, nor things present, nor things to come,",
            "Nor height, nor depth, nor any other creature, shall be able to separate us from the love of God, which is in Christ Jesus our Lord."
        }));
    }

    return {};
}

QString BibleManager::stripHtmlAndDecode(const QString &raw, QString *richOut, bool *hasRedTagOut) {
    QString working = raw;

    // Remove Strong's concordance numbers (<S>1234</S>) and footnote tags (<sup>...</sup>)
    static const QRegularExpression strongsRe(QStringLiteral("<S>[^<]*</S>"), QRegularExpression::CaseInsensitiveOption);
    static const QRegularExpression supRe(QStringLiteral("<sup\\b[^>]*>.*?</sup>"), QRegularExpression::CaseInsensitiveOption | QRegularExpression::DotMatchesEverythingOption);
    static const QRegularExpression brRe(QStringLiteral("<br\\s*/?>"), QRegularExpression::CaseInsensitiveOption);

    working.replace(strongsRe, QString());
    working.replace(supRe, QString());
    working.replace(brRe, QStringLiteral(" "));

    // Detect red-letter markup (<J>...</J> or <font color="red"> / #...red)
    static const QRegularExpression redOpenRe(QStringLiteral("<(J|WJ)\\b[^>]*>|<font\\b[^>]*color\\s*=\\s*['\"]?(red|#[89a-fA-F][0-9a-fA-F][0-3][0-9a-fA-F][0-3][0-9a-fA-F])['\"]?[^>]*>"),
                                              QRegularExpression::CaseInsensitiveOption);
    static const QRegularExpression redCloseRe(QStringLiteral("</(J|WJ|font)>"), QRegularExpression::CaseInsensitiveOption);

    const bool hasRed = redOpenRe.match(working).hasMatch();
    if (hasRedTagOut)
        *hasRedTagOut = hasRed;

    // Build safe Qt RichText preserving italics (<i>) and red-letter spans
    if (richOut) {
        QString rich = working;
        // Temporarily protect <i>, </i>, <em>, </em>, red spans with sentinel markers
        static const QRegularExpression italicOpen(QStringLiteral("<(i|em)\\b[^>]*>"), QRegularExpression::CaseInsensitiveOption);
        static const QRegularExpression italicClose(QStringLiteral("</(i|em)>"), QRegularExpression::CaseInsensitiveOption);

        rich.replace(italicOpen, QStringLiteral("\x01I_OPEN\x02"));
        rich.replace(italicClose, QStringLiteral("\x01I_CLOSE\x02"));
        rich.replace(redOpenRe, QStringLiteral("\x01R_OPEN\x02"));
        rich.replace(redCloseRe, QStringLiteral("\x01R_CLOSE\x02"));

        // Strip any remaining unknown tags
        static const QRegularExpression anyTag(QStringLiteral("<[^>]+>"));
        rich.replace(anyTag, QString());
        rich = decodeHtmlEntities(rich);
        static const QRegularExpression multiSpace(QStringLiteral("\\s+"));
        rich = rich.replace(multiSpace, QStringLiteral(" ")).trimmed();
        rich = rich.toHtmlEscaped();

        rich.replace(QStringLiteral("\x01I_OPEN\x02"), QStringLiteral("<i>"));
        rich.replace(QStringLiteral("\x01I_CLOSE\x02"), QStringLiteral("</i>"));
        rich.replace(QStringLiteral("\x01R_OPEN\x02"), QStringLiteral("<span style=\"color:#8E1D21;\">"));
        rich.replace(QStringLiteral("\x01R_CLOSE\x02"), QStringLiteral("</span>"));
        *richOut = rich;
    }

    // Build clean plain text
    static const QRegularExpression allTags(QStringLiteral("<[^>]+>"));
    QString plain = working;
    plain.replace(allTags, QString());
    plain = decodeHtmlEntities(plain);
    static const QRegularExpression multiSpace(QStringLiteral("\\s+"));
    plain = plain.replace(multiSpace, QStringLiteral(" ")).trimmed();
    return plain;
}

QVariantList BibleManager::parseChapterJson(const QByteArray &jsonData,
                                            int bookNumber,
                                            int chapter) {
    QVariantList result;
    QJsonParseError err{};
    const QJsonDocument doc = QJsonDocument::fromJson(jsonData, &err);
    if (err.error != QJsonParseError::NoError)
        return result;

    // 1. Free Use Bible API (`bible.helloao.org`) chapter object format:
    //    { "chapter": { "content": [ { "type": "verse", "number": 1, "content": [...] } ] } }
    if (doc.isObject()) {
        const QJsonObject root = doc.object();
        const QJsonArray content = root.value(QStringLiteral("chapter"))
                                       .toObject()
                                       .value(QStringLiteral("content"))
                                       .toArray();
        QMap<int, QString> plainByVerse;
        QMap<int, QString> richByVerse;
        QMap<int, bool> redByVerse;

        for (const QJsonValue &entryVal : content) {
            const QJsonObject item = entryVal.toObject();
            if (item.value(QStringLiteral("type")).toString() != QStringLiteral("verse"))
                continue;
            const int verseNum = item.value(QStringLiteral("number")).toInt();
            if (verseNum <= 0)
                continue;

            QStringList plainParts;
            QStringList richParts;
            bool hasRed = false;

            if (item.value(QStringLiteral("text")).isString()) {
                const QString raw = item.value(QStringLiteral("text")).toString();
                QString rich;
                bool tagRed = false;
                const QString plain = stripHtmlAndDecode(raw, &rich, &tagRed);
                if (!plain.isEmpty()) {
                    plainParts.append(plain);
                    richParts.append(rich);
                    hasRed = hasRed || tagRed;
                }
            } else if (item.value(QStringLiteral("content")).isArray()) {
                const QJsonArray parts = item.value(QStringLiteral("content")).toArray();
                for (const QJsonValue &partVal : parts) {
                    if (partVal.isString()) {
                        const QString s = partVal.toString().simplified();
                        if (!s.isEmpty()) {
                            plainParts.append(s);
                            richParts.append(s.toHtmlEscaped());
                        }
                    } else if (partVal.isObject()) {
                        const QJsonObject partObj = partVal.toObject();
                        if (partObj.value(QStringLiteral("text")).isString()) {
                            const QString s = partObj.value(QStringLiteral("text")).toString().simplified();
                            if (!s.isEmpty()) {
                                plainParts.append(s);
                                QString r = s.toHtmlEscaped();
                                if (partObj.value(QStringLiteral("wordsOfJesus")).toBool(false)) {
                                    hasRed = true;
                                    r = QStringLiteral("<span style=\"color:#8E1D21;\">%1</span>").arg(r);
                                }
                                richParts.append(r);
                            }
                        } else if (partObj.value(QStringLiteral("lineBreak")).toBool(false)) {
                            plainParts.append(QStringLiteral(" "));
                            richParts.append(QStringLiteral(" "));
                        }
                    }
                }
            }

            static const QRegularExpression multiSpace(QStringLiteral("\\s+"));
            static const QRegularExpression spaceBeforePunct(QStringLiteral("\\s+([,.;:!?\\)\\]\\}\u201D\u2019])"));
            QString plain = plainParts.join(QLatin1Char(' ')).replace(multiSpace, QStringLiteral(" ")).trimmed();
            plain.replace(spaceBeforePunct, QStringLiteral("\\1"));
            QString rich = richParts.join(QLatin1Char(' ')).replace(multiSpace, QStringLiteral(" ")).trimmed();
            rich.replace(spaceBeforePunct, QStringLiteral("\\1"));
            if (plain.isEmpty())
                continue;

            if (plainByVerse.contains(verseNum)) {
                plainByVerse[verseNum] = (plainByVerse[verseNum] + QLatin1Char(' ') + plain).simplified();
                richByVerse[verseNum] = (richByVerse[verseNum] + QLatin1Char(' ') + rich).simplified();
                redByVerse[verseNum] = redByVerse[verseNum] || hasRed;
            } else {
                plainByVerse.insert(verseNum, plain);
                richByVerse.insert(verseNum, rich);
                redByVerse.insert(verseNum, hasRed);
            }
        }

        for (auto it = plainByVerse.constBegin(); it != plainByVerse.constEnd(); ++it) {
            const int verseNum = it.key();
            const bool red = redByVerse.value(verseNum, false)
                || (bookNumber > 0 && chapter > 0 && isRedLetterVerse(bookNumber, chapter, verseNum));
            QVariantMap vm;
            vm.insert(QStringLiteral("pk"), bookNumber * 1000000 + chapter * 1000 + verseNum);
            vm.insert(QStringLiteral("verse"), verseNum);
            vm.insert(QStringLiteral("text"), it.value());
            vm.insert(QStringLiteral("richText"), richByVerse.value(verseNum));
            vm.insert(QStringLiteral("isRedLetter"), red);
            result.append(vm);
        }
        return result;
    }

    // 2. Local offline cache verse-array format:
    if (!doc.isArray())
        return result;

    const QJsonArray arr = doc.array();
    result.reserve(arr.size());
    for (const QJsonValue &val : arr) {
        if (!val.isObject())
            continue;
        const QJsonObject obj = val.toObject();
        const int verseNum = obj.value(QStringLiteral("verse")).toInt();
        if (verseNum <= 0)
            continue;
        const int pk = obj.value(QStringLiteral("pk")).toInt();
        const QString rawText = obj.value(QStringLiteral("text")).toString();

        QString richText;
        bool hasRedTag = false;
        const QString plainText = stripHtmlAndDecode(rawText, &richText, &hasRedTag);
        if (plainText.isEmpty())
            continue;

        if (obj.contains(QStringLiteral("richText")) && !rawText.contains(QLatin1Char('<'))) {
            const QString cachedRich = obj.value(QStringLiteral("richText")).toString();
            if (!cachedRich.isEmpty())
                richText = cachedRich;
        }

        const bool red = hasRedTag
            || obj.value(QStringLiteral("isRedLetter")).toBool(false)
            || (bookNumber > 0 && chapter > 0 && isRedLetterVerse(bookNumber, chapter, verseNum));

        QVariantMap vm;
        vm.insert(QStringLiteral("pk"), pk);
        vm.insert(QStringLiteral("verse"), verseNum);
        vm.insert(QStringLiteral("text"), plainText);
        vm.insert(QStringLiteral("richText"), richText);
        vm.insert(QStringLiteral("isRedLetter"), red);
        result.append(vm);
    }

    std::sort(result.begin(), result.end(), [](const QVariant &a, const QVariant &b) {
        return a.toMap().value(QStringLiteral("verse")).toInt()
             < b.toMap().value(QStringLiteral("verse")).toInt();
    });
    return result;
}

QVariantList BibleManager::parseChapterJsonText(const QString &jsonText,
                                                int bookNumber,
                                                int chapter) const {
    return parseChapterJson(jsonText.toUtf8(), bookNumber, chapter);
}

QString BibleManager::cacheFilePath(const QString &slug, int bookNumber, int chapter) const {
    const QString norm = normalizeSlug(slug);
    return QStringLiteral("%1/%2/%3_%4.json").arg(m_cacheDir, norm).arg(bookNumber).arg(chapter);
}

bool BibleManager::writeJsonAtomically(const QString &filePath, const QByteArray &bytes) const {
    const QFileInfo fi(filePath);
    if (!QDir().mkpath(fi.absolutePath()))
        return false;

    QSaveFile file(filePath);
    file.setDirectWriteFallback(false);
    if (!file.open(QIODevice::WriteOnly))
        return false;
    if (file.write(bytes) != bytes.size()) {
        file.cancelWriting();
        return false;
    }
    return file.commit();
}

bool BibleManager::saveChapterToCache(const QString &slug,
                                      int bookNumber,
                                      int chapter,
                                      const QVariantList &verses) {
    if (verses.isEmpty())
        return false;
    const QString norm = normalizeSlug(slug);
    QJsonArray arr;
    for (const QVariant &v : verses) {
        const QVariantMap vm = v.toMap();
        QJsonObject obj;
        obj.insert(QStringLiteral("pk"), vm.value(QStringLiteral("pk")).toInt());
        obj.insert(QStringLiteral("verse"), vm.value(QStringLiteral("verse")).toInt());
        obj.insert(QStringLiteral("text"), vm.value(QStringLiteral("text")).toString());
        obj.insert(QStringLiteral("richText"), vm.value(QStringLiteral("richText")).toString());
        obj.insert(QStringLiteral("isRedLetter"), vm.value(QStringLiteral("isRedLetter")).toBool());
        arr.append(obj);
    }

    const QString path = cacheFilePath(norm, bookNumber, chapter);
    const QByteArray bytes = QJsonDocument(arr).toJson(QJsonDocument::Compact);
    if (!writeJsonAtomically(path, bytes))
        return false;

    const QString memKey = QStringLiteral("%1:%2:%3").arg(norm).arg(bookNumber).arg(chapter);
    m_memoryCache.insert(memKey, verses);
    return true;
}

QVariantList BibleManager::loadChapterFromCache(const QString &slug,
                                                int bookNumber,
                                                int chapter) const {
    const QString norm = normalizeSlug(slug);
    const QString memKey = QStringLiteral("%1:%2:%3").arg(norm).arg(bookNumber).arg(chapter);
    if (const auto it = m_memoryCache.constFind(memKey); it != m_memoryCache.constEnd())
        return it.value();

    const QString path = cacheFilePath(norm, bookNumber, chapter);
    QFile f(path);
    if (!f.exists() || !f.open(QIODevice::ReadOnly))
        return {};

    return parseChapterJson(f.readAll(), bookNumber, chapter);
}

void BibleManager::selectBook(int bookNumber) {
    const auto *b = findBook(bookNumber);
    if (!b)
        return;
    if (m_currentBookNumber == b->number && m_currentChapter == 1)
        return;
    m_currentBookNumber = b->number;
    m_currentChapter = 1;
    emit chapterChanged();
    loadCurrentChapter();
    loadSecondaryChapter();
}

void BibleManager::selectChapter(int chapter) {
    const int maxCh = currentChapterCount();
    const int clamped = std::clamp(chapter, 1, maxCh);
    if (m_currentChapter == clamped)
        return;
    m_currentChapter = clamped;
    emit chapterChanged();
    loadCurrentChapter();
    loadSecondaryChapter();
}

void BibleManager::selectBookAndChapter(int bookNumber, int chapter) {
    const auto *b = findBook(bookNumber);
    if (!b)
        return;
    const int clamped = std::clamp(chapter, 1, b->chapterCount);
    if (m_currentBookNumber == b->number && m_currentChapter == clamped)
        return;
    m_currentBookNumber = b->number;
    m_currentChapter = clamped;
    emit chapterChanged();
    loadCurrentChapter();
    loadSecondaryChapter();
}

void BibleManager::nextChapter() {
    const int maxCh = currentChapterCount();
    if (m_currentChapter < maxCh) {
        selectChapter(m_currentChapter + 1);
    } else if (m_currentBookNumber < 66) {
        selectBookAndChapter(m_currentBookNumber + 1, 1);
    }
}

void BibleManager::prevChapter() {
    if (m_currentChapter > 1) {
        selectChapter(m_currentChapter - 1);
    } else if (m_currentBookNumber > 1) {
        if (const auto *prevBook = findBook(m_currentBookNumber - 1))
            selectBookAndChapter(prevBook->number, prevBook->chapterCount);
    }
}

void BibleManager::setTranslation(const QString &slug) {
    const QString norm = normalizeSlug(slug);
    if (m_currentTranslation == norm)
        return;
    m_currentTranslation = norm;
    emit translationChanged();
    loadCurrentChapter();
}

void BibleManager::setSecondaryTranslation(const QString &slug) {
    const QString norm = normalizeSlug(slug);
    if (m_secondaryTranslation == norm)
        return;
    m_secondaryTranslation = norm;
    emit secondaryTranslationChanged();
    loadSecondaryChapter();
}

void BibleManager::updateLoadingState() {
    const bool nowLoading = (m_primaryReply != nullptr) || (m_secondaryReply != nullptr);
    if (m_loading != nowLoading) {
        m_loading = nowLoading;
        emit loadingChanged();
    }
}

void BibleManager::loadCurrentChapter() {
    if (QNetworkReply *old = m_primaryReply.data()) {
        m_primaryReply = nullptr;
        old->disconnect(this);
        old->abort();
        old->deleteLater();
    }
    ++m_primaryReqId;

    if (!m_errorMessage.isEmpty()) {
        m_errorMessage.clear();
        emit errorMessageChanged();
    }

    const QVariantList cached = loadChapterFromCache(m_currentTranslation, m_currentBookNumber, m_currentChapter);
    if (!cached.isEmpty()) {
        const QString memKey = QStringLiteral("%1:%2:%3").arg(m_currentTranslation).arg(m_currentBookNumber).arg(m_currentChapter);
        m_memoryCache.insert(memKey, cached);
        m_verses = cached;
        emit versesChanged();
        updateLoadingState();
        return;
    }

    // Immediate offline fallback for bundled chapters so first launch & offscreen renders show real Scripture immediately
    const QVariantList bundled = bundledChapter(m_currentBookNumber, m_currentChapter);
    if (!bundled.isEmpty()) {
        m_verses = bundled;
        emit versesChanged();
        // If KJV, bundled chapter is already complete; for BSB/FBV fetch remotely if network enabled
        if (m_currentTranslation == QStringLiteral("KJV") || !m_networkEnabled) {
            // Never show bundled KJV text under a BSB/FBV label without saying so.
            if (m_currentTranslation != QStringLiteral("KJV")) {
                m_errorMessage = QStringLiteral("Showing the bundled KJV text — %1 needs a network connection "
                                                "or a cached chapter.")
                                     .arg(m_currentTranslation);
                emit errorMessageChanged();
            }
            updateLoadingState();
            return;
        }
    } else {
        m_verses.clear();
        emit versesChanged();
    }

    if (m_networkEnabled) {
        fetchChapterAsync(m_currentTranslation, m_currentBookNumber, m_currentChapter, false);
    } else if (m_verses.isEmpty()) {
        m_errorMessage = QStringLiteral("Chapter not cached offline (%1 %2 %3)")
                             .arg(m_currentTranslation, currentBookName())
                             .arg(m_currentChapter);
        emit errorMessageChanged();
        updateLoadingState();
    }
}

void BibleManager::loadSecondaryChapter() {
    if (QNetworkReply *old = m_secondaryReply.data()) {
        m_secondaryReply = nullptr;
        old->disconnect(this);
        old->abort();
        old->deleteLater();
    }
    ++m_secondaryReqId;

    const QVariantList cached = loadChapterFromCache(m_secondaryTranslation, m_currentBookNumber, m_currentChapter);
    if (!cached.isEmpty()) {
        const QString memKey = QStringLiteral("%1:%2:%3").arg(m_secondaryTranslation).arg(m_currentBookNumber).arg(m_currentChapter);
        m_memoryCache.insert(memKey, cached);
        m_secondaryVerses = cached;
        emit secondaryVersesChanged();
        updateLoadingState();
        return;
    }

    const QVariantList bundled = bundledChapter(m_currentBookNumber, m_currentChapter);
    if (!bundled.isEmpty()) {
        m_secondaryVerses = bundled;
        emit secondaryVersesChanged();
        if (m_secondaryTranslation == QStringLiteral("KJV") || !m_networkEnabled) {
            // Leave the parallel column empty rather than showing KJV under another label.
            if (m_secondaryTranslation != QStringLiteral("KJV") && !m_secondaryVerses.isEmpty()) {
                m_secondaryVerses.clear();
                emit secondaryVersesChanged();
            }
            updateLoadingState();
            return;
        }
    } else {
        m_secondaryVerses.clear();
        emit secondaryVersesChanged();
    }

    if (m_networkEnabled) {
        fetchChapterAsync(m_secondaryTranslation, m_currentBookNumber, m_currentChapter, true);
    } else {
        updateLoadingState();
    }
}

void BibleManager::fetchChapterAsync(const QString &slug, int bookNumber, int chapter, bool isSecondary) {
    const auto *book = findBook(bookNumber);
    if (!book)
        return;
    const QString helloAOId = helloAOIdForSlug(slug);
    const QString usfm = QString::fromUtf8(book->usfmCode);
    const QUrl url(QStringLiteral("https://bible.helloao.org/api/%1/%2/%3.json")
                       .arg(helloAOId, usfm)
                       .arg(chapter));

    QNetworkRequest req(url);
    req.setHeader(QNetworkRequest::UserAgentHeader,
                  QStringLiteral("Seeker/%1 (Linux; Qt6)").arg(QCoreApplication::applicationVersion()));
    req.setTransferTimeout(15000);

    const int reqId = isSecondary ? m_secondaryReqId : m_primaryReqId;
    QNetworkReply *reply = m_network->get(req);

    if (isSecondary)
        m_secondaryReply = reply;
    else
        m_primaryReply = reply;
    updateLoadingState();

    connect(reply, &QNetworkReply::finished, this, [this, reply, slug, bookNumber, chapter, isSecondary, reqId]() {
        const bool isCurrent = isSecondary
            ? (reqId == m_secondaryReqId && m_secondaryReply == reply)
            : (reqId == m_primaryReqId && m_primaryReply == reply);

        if (isSecondary && m_secondaryReply == reply)
            m_secondaryReply = nullptr;
        if (!isSecondary && m_primaryReply == reply)
            m_primaryReply = nullptr;

        const auto netErr = reply->error();
        const QByteArray payload = (netErr == QNetworkReply::NoError && reply->isOpen())
            ? reply->readAll()
            : QByteArray();
        const QString errStr = reply->errorString();
        reply->deleteLater();

        if (!isCurrent) {
            updateLoadingState();
            return;
        }

        if (netErr == QNetworkReply::NoError) {
            const QVariantList parsed = parseChapterJson(payload, bookNumber, chapter);
            if (!parsed.isEmpty()) {
                saveChapterToCache(slug, bookNumber, chapter, parsed);
                if (isSecondary) {
                    m_secondaryVerses = parsed;
                    emit secondaryVersesChanged();
                } else {
                    m_verses = parsed;
                    emit versesChanged();
                    if (!m_errorMessage.isEmpty()) {
                        m_errorMessage.clear();
                        emit errorMessageChanged();
                    }
                }
                updateLoadingState();
                return;
            }
        }

        // Network failed or empty response: keep bundled fallback if already displayed
        if (!isSecondary && m_verses.isEmpty()) {
            const QVariantList fallback = bundledChapter(bookNumber, chapter);
            if (!fallback.isEmpty()) {
                m_verses = fallback;
                emit versesChanged();
            } else {
                m_errorMessage = QStringLiteral("Offline: %1").arg(errStr);
                emit errorMessageChanged();
            }
        } else if (isSecondary && m_secondaryVerses.isEmpty()) {
            const QVariantList fallback = bundledChapter(bookNumber, chapter);
            if (!fallback.isEmpty()) {
                m_secondaryVerses = fallback;
                emit secondaryVersesChanged();
            }
        }
        updateLoadingState();
    });
}

void BibleManager::initDefaultRibbons() {
    auto makeRibbon = [](int index, const QString &label, const QString &color, int book, int ch) {
        const auto *b = findBook(book);
        const QString bookName = b ? QString::fromUtf8(b->name) : QStringLiteral("Genesis");
        QVariantMap m;
        m.insert(QStringLiteral("index"), index);
        m.insert(QStringLiteral("label"), label);
        m.insert(QStringLiteral("color"), color);
        m.insert(QStringLiteral("bookNumber"), book);
        m.insert(QStringLiteral("chapter"), ch);
        m.insert(QStringLiteral("reference"), QStringLiteral("%1 %2").arg(bookName).arg(ch));
        return m;
    };

    m_ribbons = QVariantList{
        makeRibbon(0, QStringLiteral("Old Testament"), QStringLiteral("#1E3A63"), 1, 1),
        makeRibbon(1, QStringLiteral("Psalms"),        QStringLiteral("#8C2228"), 19, 23),
        makeRibbon(2, QStringLiteral("New Testament"), QStringLiteral("#C8A04A"), 43, 1)
    };
}

void BibleManager::loadRibbons() {
    QFile f(m_dataDir + QStringLiteral("/bible-ribbons.json"));
    if (!f.exists() || !f.open(QIODevice::ReadOnly))
        return;

    const QJsonDocument doc = QJsonDocument::fromJson(f.readAll());
    if (!doc.isArray() || doc.array().size() != 3)
        return;

    const QJsonArray arr = doc.array();
    QVariantList loaded;
    loaded.reserve(3);
    for (int i = 0; i < 3; ++i) {
        const QJsonObject obj = arr.at(i).toObject();
        const QVariantMap def = m_ribbons.at(i).toMap();
        const int bookNum = std::clamp(obj.value(QStringLiteral("bookNumber")).toInt(def.value(QStringLiteral("bookNumber")).toInt()), 1, 66);
        const auto *b = findBook(bookNum);
        const int maxCh = b ? b->chapterCount : 1;
        const int ch = std::clamp(obj.value(QStringLiteral("chapter")).toInt(def.value(QStringLiteral("chapter")).toInt()), 1, maxCh);
        const QString label = obj.value(QStringLiteral("label")).toString(def.value(QStringLiteral("label")).toString());
        const QString color = obj.value(QStringLiteral("color")).toString(def.value(QStringLiteral("color")).toString());

        QVariantMap m;
        m.insert(QStringLiteral("index"), i);
        m.insert(QStringLiteral("label"), label);
        m.insert(QStringLiteral("color"), color);
        m.insert(QStringLiteral("bookNumber"), bookNum);
        m.insert(QStringLiteral("chapter"), ch);
        m.insert(QStringLiteral("reference"), QStringLiteral("%1 %2").arg(b ? QString::fromUtf8(b->name) : QStringLiteral("Genesis")).arg(ch));
        loaded.append(m);
    }
    m_ribbons = loaded;
}

void BibleManager::saveRibbons() const {
    QJsonArray arr;
    for (const QVariant &item : m_ribbons) {
        const QVariantMap m = item.toMap();
        QJsonObject obj;
        obj.insert(QStringLiteral("index"), m.value(QStringLiteral("index")).toInt());
        obj.insert(QStringLiteral("label"), m.value(QStringLiteral("label")).toString());
        obj.insert(QStringLiteral("color"), m.value(QStringLiteral("color")).toString());
        obj.insert(QStringLiteral("bookNumber"), m.value(QStringLiteral("bookNumber")).toInt());
        obj.insert(QStringLiteral("chapter"), m.value(QStringLiteral("chapter")).toInt());
        arr.append(obj);
    }
    writeJsonAtomically(m_dataDir + QStringLiteral("/bible-ribbons.json"),
                        QJsonDocument(arr).toJson(QJsonDocument::Indented));
}

void BibleManager::setRibbonToCurrent(int index) {
    if (index < 0 || index >= m_ribbons.size())
        return;
    QVariantMap m = m_ribbons.at(index).toMap();
    m.insert(QStringLiteral("bookNumber"), m_currentBookNumber);
    m.insert(QStringLiteral("chapter"), m_currentChapter);
    m.insert(QStringLiteral("reference"), QStringLiteral("%1 %2").arg(currentBookName()).arg(m_currentChapter));
    m_ribbons[index] = m;
    saveRibbons();
    emit ribbonsChanged();
}

void BibleManager::jumpToRibbon(int index) {
    if (index < 0 || index >= m_ribbons.size())
        return;
    const QVariantMap m = m_ribbons.at(index).toMap();
    const int bookNum = m.value(QStringLiteral("bookNumber"), 1).toInt();
    const int ch = m.value(QStringLiteral("chapter"), 1).toInt();
    selectBookAndChapter(bookNum, ch);
}

void BibleManager::loadHighlights() {
    QFile f(m_dataDir + QStringLiteral("/bible-highlights.json"));
    if (!f.exists() || !f.open(QIODevice::ReadOnly))
        return;
    const QJsonDocument doc = QJsonDocument::fromJson(f.readAll());
    if (!doc.isObject())
        return;
    m_verseHighlights = doc.object().toVariantMap();
}

void BibleManager::saveHighlights() const {
    const QJsonObject obj = QJsonObject::fromVariantMap(m_verseHighlights);
    writeJsonAtomically(m_dataDir + QStringLiteral("/bible-highlights.json"),
                        QJsonDocument(obj).toJson(QJsonDocument::Indented));
}

void BibleManager::setVerseHighlight(int bookNumber, int chapter, int verse, const QString &color) {
    if (bookNumber < 1 || bookNumber > 66 || chapter < 1 || verse < 1)
        return;
    const QString key = verseKey(bookNumber, chapter, verse);
    const QString trimmed = color.trimmed();
    if (trimmed.isEmpty()) {
        if (m_verseHighlights.remove(key) > 0) {
            saveHighlights();
            emit verseHighlightsChanged();
        }
        return;
    }

    const auto *b = findBook(bookNumber);
    const QString bookName = b ? QString::fromUtf8(b->name) : QStringLiteral("Genesis");
    QString preview;
    if (bookNumber == m_currentBookNumber && chapter == m_currentChapter) {
        for (const QVariant &v : m_verses) {
            const QVariantMap vm = v.toMap();
            if (vm.value(QStringLiteral("verse")).toInt() == verse) {
                preview = vm.value(QStringLiteral("text")).toString().left(160);
                break;
            }
        }
    }

    QVariantMap entry;
    entry.insert(QStringLiteral("id"), key);
    entry.insert(QStringLiteral("bookNumber"), bookNumber);
    entry.insert(QStringLiteral("chapter"), chapter);
    entry.insert(QStringLiteral("verse"), verse);
    entry.insert(QStringLiteral("color"), trimmed);
    entry.insert(QStringLiteral("reference"), QStringLiteral("%1 %2:%3").arg(bookName).arg(chapter).arg(verse));
    entry.insert(QStringLiteral("preview"), preview);
    entry.insert(QStringLiteral("translation"), m_currentTranslation);
    entry.insert(QStringLiteral("updatedIso"), QDateTime::currentDateTimeUtc().toString(Qt::ISODate));

    m_verseHighlights.insert(key, entry);
    saveHighlights();
    emit verseHighlightsChanged();
}

void BibleManager::loadNotes() {
    QFile f(m_dataDir + QStringLiteral("/bible-notes.json"));
    if (!f.exists() || !f.open(QIODevice::ReadOnly))
        return;
    const QJsonDocument doc = QJsonDocument::fromJson(f.readAll());
    if (!doc.isObject())
        return;
    m_verseNotes = doc.object().toVariantMap();
}

void BibleManager::saveNotes() const {
    const QJsonObject obj = QJsonObject::fromVariantMap(m_verseNotes);
    writeJsonAtomically(m_dataDir + QStringLiteral("/bible-notes.json"),
                        QJsonDocument(obj).toJson(QJsonDocument::Indented));
}

void BibleManager::setVerseNote(int bookNumber, int chapter, int verse, const QString &note) {
    if (bookNumber < 1 || bookNumber > 66 || chapter < 1 || verse < 1)
        return;
    const QString key = verseKey(bookNumber, chapter, verse);
    const QString trimmed = note.trimmed();
    if (trimmed.isEmpty()) {
        if (m_verseNotes.remove(key) > 0) {
            saveNotes();
            emit verseNotesChanged();
        }
        return;
    }

    const auto *b = findBook(bookNumber);
    const QString bookName = b ? QString::fromUtf8(b->name) : QStringLiteral("Genesis");
    QString preview;
    if (bookNumber == m_currentBookNumber && chapter == m_currentChapter) {
        for (const QVariant &v : m_verses) {
            const QVariantMap vm = v.toMap();
            if (vm.value(QStringLiteral("verse")).toInt() == verse) {
                preview = vm.value(QStringLiteral("text")).toString().left(160);
                break;
            }
        }
    }

    QVariantMap entry;
    entry.insert(QStringLiteral("id"), key);
    entry.insert(QStringLiteral("bookNumber"), bookNumber);
    entry.insert(QStringLiteral("chapter"), chapter);
    entry.insert(QStringLiteral("verse"), verse);
    entry.insert(QStringLiteral("note"), trimmed);
    entry.insert(QStringLiteral("reference"), QStringLiteral("%1 %2:%3").arg(bookName).arg(chapter).arg(verse));
    entry.insert(QStringLiteral("preview"), preview);
    entry.insert(QStringLiteral("translation"), m_currentTranslation);
    entry.insert(QStringLiteral("updatedIso"), QDateTime::currentDateTimeUtc().toString(Qt::ISODate));

    m_verseNotes.insert(key, entry);
    saveNotes();
    emit verseNotesChanged();
}

QVariantList BibleManager::currentChapterHighlights() const {
    QVariantList out;
    for (auto it = m_verseHighlights.constBegin(); it != m_verseHighlights.constEnd(); ++it) {
        const QVariantMap m = it.value().toMap();
        if (m.value(QStringLiteral("bookNumber")).toInt() == m_currentBookNumber
            && m.value(QStringLiteral("chapter")).toInt() == m_currentChapter) {
            out.append(m);
        }
    }
    std::sort(out.begin(), out.end(), [](const QVariant &a, const QVariant &b) {
        return a.toMap().value(QStringLiteral("verse")).toInt()
             < b.toMap().value(QStringLiteral("verse")).toInt();
    });
    return out;
}

QVariantList BibleManager::currentChapterNotes() const {
    QVariantList out;
    for (auto it = m_verseNotes.constBegin(); it != m_verseNotes.constEnd(); ++it) {
        const QVariantMap m = it.value().toMap();
        if (m.value(QStringLiteral("bookNumber")).toInt() == m_currentBookNumber
            && m.value(QStringLiteral("chapter")).toInt() == m_currentChapter) {
            out.append(m);
        }
    }
    std::sort(out.begin(), out.end(), [](const QVariant &a, const QVariant &b) {
        return a.toMap().value(QStringLiteral("verse")).toInt()
             < b.toMap().value(QStringLiteral("verse")).toInt();
    });
    return out;
}

QVariantMap BibleManager::bindingByName(const QString &name) const {
    const QString needle = name.trimmed();
    for (const QVariant &v : m_bindings) {
        const QVariantMap m = v.toMap();
        if (m.value(QStringLiteral("name")).toString().compare(needle, Qt::CaseInsensitive) == 0
            || m.value(QStringLiteral("id")).toString().compare(needle, Qt::CaseInsensitive) == 0) {
            return m;
        }
    }
    return m_bindings.isEmpty() ? QVariantMap{} : m_bindings.first().toMap();
}

QVariantList BibleManager::crossReferences() const {
    QVariantList list;
    const auto addList = [&list](std::initializer_list<CrossRefEntry> entries) {
        for (const auto &e : entries)
            list.append(makeCrossRef(e));
    };

    if (m_currentBookNumber == 1 && m_currentChapter == 1) {
        addList({
            { 1, "Cross-Ref", "John 1:1-3", "In the beginning was the Word, and the Word was with God, and the Word was God.", 43, 1 },
            { 1, "Cross-Ref", "Hebrews 11:3", "Through faith we understand that the worlds were framed by the word of God.", 58, 11 },
            { 2, "KJV Note",  "\"without form\"", "Heb. tohu wa-bohu — wasteland, empty, and unformed before God's creative word.", 0, 0 },
            { 3, "Cross-Ref", "2 Corinthians 4:6", "For God, who commanded the light to shine out of darkness, hath shined in our hearts.", 47, 4 },
            { 26, "KJV Note", "\"Let us make man\"", "Plural deliberation of the Godhead; compare Genesis 3:22, 11:7, and Isaiah 6:8.", 23, 6 },
            { 27, "Cross-Ref", "Matthew 19:4", "He which made them at the beginning made them male and female.", 40, 19 }
        });
    } else if (m_currentBookNumber == 19 && m_currentChapter == 23) {
        addList({
            { 1, "Cross-Ref", "John 10:11", "I am the good shepherd: the good shepherd giveth his life for the sheep.", 43, 10 },
            { 1, "Cross-Ref", "Isaiah 40:11", "He shall feed his flock like a shepherd: he shall gather the lambs with his arm.", 23, 40 },
            { 2, "KJV Note",  "\"green pastures\"", "Heb. pastures of tender grass; \"still waters\" — waters of quietness and rest.", 0, 0 },
            { 4, "KJV Note",  "\"shadow of death\"", "Heb. tsalmaveth — deepest gloom or mortal peril.", 0, 0 },
            { 6, "Cross-Ref", "Psalm 27:4", "That I may dwell in the house of the LORD all the days of my life.", 19, 27 }
        });
    } else if (m_currentBookNumber == 20 && m_currentChapter == 3) {
        addList({
            { 5, "Cross-Ref", "Psalm 37:5", "Commit thy way unto the LORD; trust also in him; and he shall bring it to pass.", 19, 37 },
            { 6, "KJV Note",  "\"direct thy paths\"", "Heb. make smooth or straight thy ways.", 0, 0 },
            { 11, "Cross-Ref", "Hebrews 12:5-6", "My son, despise not thou the chastening of the Lord.", 58, 12 }
        });
    } else if (m_currentBookNumber == 23 && m_currentChapter == 53) {
        addList({
            { 1, "Cross-Ref", "John 12:38", "Lord, who hath believed our report? and to whom hath the arm of the Lord been revealed?", 43, 12 },
            { 4, "Cross-Ref", "Matthew 8:17", "Himself took our infirmities, and bare our sicknesses.", 40, 8 },
            { 5, "Cross-Ref", "1 Peter 2:24", "Who his own self bare our sins in his own body on the tree.", 60, 2 },
            { 6, "Cross-Ref", "1 Peter 2:25", "For ye were as sheep going astray; but are now returned unto the Shepherd.", 60, 2 },
            { 7, "Cross-Ref", "Acts 8:32-35", "He was led as a sheep to the slaughter; Philip preached unto him Jesus.", 44, 8 },
            { 12, "Cross-Ref", "Luke 22:37", "And he was reckoned among the transgressors.", 42, 22 }
        });
    } else if (m_currentBookNumber == 40 && m_currentChapter == 5) {
        addList({
            { 3, "Cross-Ref", "Isaiah 57:15", "I dwell in the high and holy place, with him also that is of a contrite and humble spirit.", 23, 57 },
            { 5, "Cross-Ref", "Psalm 37:11", "But the meek shall inherit the earth; and shall delight themselves in the abundance of peace.", 19, 37 },
            { 8, "Cross-Ref", "Psalm 24:3-4", "He that hath clean hands, and a pure heart.", 19, 24 },
            { 14, "Cross-Ref", "John 8:12", "I am the light of the world: he that followeth me shall not walk in darkness.", 43, 8 }
        });
    } else if (m_currentBookNumber == 43 && m_currentChapter == 1) {
        addList({
            { 1, "Cross-Ref", "Genesis 1:1", "In the beginning God created the heaven and the earth.", 1, 1 },
            { 1, "KJV Note",  "\"the Word\"", "Gk. Logos — the eternal self-expression and wisdom of God (cf. Rev. 19:13).", 66, 19 },
            { 3, "Cross-Ref", "Colossians 1:16", "For by him were all things created, that are in heaven, and that are in earth.", 51, 1 },
            { 5, "KJV Note",  "\"comprehended\"", "Gk. katelaben — either \"grasped/understood\" or \"overcame/extinguished.\"", 0, 0 },
            { 14, "KJV Note", "\"dwelt among us\"", "Gk. eskenosen — literally \"pitched His tabernacle / tented among us\" (cf. Exod. 40:34).", 2, 40 },
            { 29, "Cross-Ref", "Isaiah 53:7", "He is brought as a lamb to the slaughter.", 23, 53 }
        });
    } else if (m_currentBookNumber == 43 && m_currentChapter == 3) {
        addList({
            { 3, "KJV Note",  "\"born again\"", "1611 margin: \"Or, from above\" (Gk. anothen carries both senses).", 0, 0 },
            { 14, "Cross-Ref", "Numbers 21:9", "Moses made a serpent of brass, and put it upon a pole.", 4, 21 },
            { 16, "Cross-Ref", "Romans 5:8", "God commendeth his love toward us, in that, while we were yet sinners, Christ died for us.", 45, 5 },
            { 16, "Cross-Ref", "1 John 4:9", "In this was manifested the love of God toward us, because that God sent his only begotten Son.", 62, 4 }
        });
    } else if (m_currentBookNumber == 45 && m_currentChapter == 8) {
        addList({
            { 1, "Cross-Ref", "John 5:24", "He that heareth my word... shall not come into condemnation.", 43, 5 },
            { 15, "KJV Note", "\"Abba, Father\"", "Aramaic term of intimate filial trust used by Jesus in Mark 14:36.", 41, 14 },
            { 28, "Cross-Ref", "Genesis 50:20", "God meant it unto good, to bring to pass, as it is this day.", 1, 50 },
            { 38, "Cross-Ref", "John 10:28-29", "Neither shall any man pluck them out of my hand.", 43, 10 }
        });
    } else if (m_currentBookNumber == 46 && m_currentChapter == 13) {
        addList({
            { 1, "KJV Note",  "\"charity\"", "Gk. agape — self-giving, covenantal love; rendered \"charity\" in the 1611 Authorized Version.", 0, 0 },
            { 4, "Cross-Ref", "Proverbs 10:12", "Hatred stirreth up strifes: but love covereth all sins.", 20, 10 },
            { 12, "KJV Note", "\"through a glass, darkly\"", "1611 margin: \"in a riddle\" — referring to polished bronze mirrors of Corinth.", 0, 0 }
        });
    } else if (m_currentBookNumber == 49 && m_currentChapter == 2) {
        addList({
            { 8, "Cross-Ref", "Romans 3:24", "Being justified freely by his grace through the redemption that is in Christ Jesus.", 45, 3 },
            { 10, "KJV Note", "\"workmanship\"", "Gk. poiema — a crafted work or poem, created in Christ Jesus unto good works.", 0, 0 },
            { 14, "Cross-Ref", "Isaiah 9:6", "His name shall be called Wonderful, Counsellor, The mighty God, The Prince of Peace.", 23, 9 }
        });
    } else if (m_currentBookNumber == 66 && m_currentChapter == 21) {
        addList({
            { 1, "Cross-Ref", "Isaiah 65:17", "For, behold, I create new heavens and a new earth.", 23, 65 },
            { 4, "Cross-Ref", "Isaiah 25:8", "He will swallow up death in victory; and the Lord GOD will wipe away tears.", 23, 25 },
            { 6, "Cross-Ref", "Revelation 1:8", "I am Alpha and Omega, the beginning and the ending, saith the Lord.", 66, 1 }
        });
    }
    return list;
}

bool BibleManager::jumpToReference(const QString &reference) {
    const QString trimmed = reference.trimmed();
    if (trimmed.isEmpty())
        return false;

    static const QRegularExpression refRe(
        QStringLiteral("^([1-3]?\\s*[A-Za-z][A-Za-z\\s\\.]+?)\\s+(\\d+)(?:[:\\.,\\s]+(\\d+))?$"));
    const QRegularExpressionMatch match = refRe.match(trimmed);
    if (!match.hasMatch())
        return false;

    QString bookQuery = match.captured(1).toLower();
    bookQuery.remove(QLatin1Char('.'));
    bookQuery = bookQuery.simplified();
    const int chapterNum = match.captured(2).toInt();

    static const QHash<QString, int> aliases = {
        {QStringLiteral("gen"), 1}, {QStringLiteral("ex"), 2}, {QStringLiteral("exod"), 2},
        {QStringLiteral("lev"), 3}, {QStringLiteral("num"), 4}, {QStringLiteral("deut"), 5},
        {QStringLiteral("josh"), 6}, {QStringLiteral("judg"), 7}, {QStringLiteral("1 sam"), 9},
        {QStringLiteral("1sam"), 9}, {QStringLiteral("2 sam"), 10}, {QStringLiteral("2sam"), 10},
        {QStringLiteral("1 kgs"), 11}, {QStringLiteral("2 kgs"), 12}, {QStringLiteral("1 chr"), 13},
        {QStringLiteral("2 chr"), 14}, {QStringLiteral("neh"), 16}, {QStringLiteral("est"), 17},
        {QStringLiteral("ps"), 19}, {QStringLiteral("psa"), 19}, {QStringLiteral("psalm"), 19},
        {QStringLiteral("prov"), 20}, {QStringLiteral("eccl"), 21}, {QStringLiteral("song"), 22},
        {QStringLiteral("isa"), 23}, {QStringLiteral("jer"), 24}, {QStringLiteral("lam"), 25},
        {QStringLiteral("ezek"), 26}, {QStringLiteral("dan"), 27}, {QStringLiteral("hos"), 28},
        {QStringLiteral("obad"), 31}, {QStringLiteral("mic"), 33}, {QStringLiteral("nah"), 34},
        {QStringLiteral("hab"), 35}, {QStringLiteral("zeph"), 36}, {QStringLiteral("hag"), 37},
        {QStringLiteral("zech"), 38}, {QStringLiteral("mal"), 39}, {QStringLiteral("matt"), 40},
        {QStringLiteral("mt"), 40}, {QStringLiteral("mk"), 41}, {QStringLiteral("lk"), 42},
        {QStringLiteral("jn"), 43}, {QStringLiteral("rom"), 45}, {QStringLiteral("1 cor"), 46},
        {QStringLiteral("1cor"), 46}, {QStringLiteral("2 cor"), 47}, {QStringLiteral("2cor"), 47},
        {QStringLiteral("gal"), 48}, {QStringLiteral("eph"), 49}, {QStringLiteral("phil"), 50},
        {QStringLiteral("col"), 51}, {QStringLiteral("1 thess"), 52}, {QStringLiteral("2 thess"), 53},
        {QStringLiteral("1 tim"), 54}, {QStringLiteral("2 tim"), 55}, {QStringLiteral("tit"), 56},
        {QStringLiteral("phlm"), 57}, {QStringLiteral("heb"), 58}, {QStringLiteral("jas"), 59},
        {QStringLiteral("1 pet"), 60}, {QStringLiteral("2 pet"), 61}, {QStringLiteral("1 jn"), 62},
        {QStringLiteral("2 jn"), 63}, {QStringLiteral("3 jn"), 64}, {QStringLiteral("rev"), 66}
    };

    int matchedBook = aliases.value(bookQuery, 0);
    if (matchedBook == 0) {
        QString compactQuery = bookQuery;
        compactQuery.remove(QLatin1Char(' '));
        for (const auto &b : kCanon) {
            const QString name = QString::fromUtf8(b.name).toLower();
            QString compactName = name;
            compactName.remove(QLatin1Char(' '));
            const QString shortN = QString::fromUtf8(b.shortName).toLower();
            const QString usfm = QString::fromUtf8(b.usfmCode).toLower();
            if (name == bookQuery || name.startsWith(bookQuery)
                || compactName.startsWith(compactQuery)
                || shortN == bookQuery || usfm == compactQuery) {
                matchedBook = b.number;
                break;
            }
        }
    }

    if (matchedBook == 0)
        return false;

    selectBookAndChapter(matchedBook, chapterNum);
    return true;
}

void BibleManager::searchOffline(const QString &query, int maxResults) {
    const QString needle = query.trimmed();
    m_searchResults.clear();

    if (needle.size() < 2 || maxResults <= 0) {
        emit searchResultsChanged();
        return;
    }

    QSet<QString> visitedChapters;
    QSet<QString> seenVerses;

    auto scanChapter = [&](int bookNum, int chNum, const QVariantList &chapterVerses, const QString &translationLabel) {
        const auto *b = findBook(bookNum);
        const QString bookName = b ? QString::fromUtf8(b->name) : QStringLiteral("Genesis");
        for (const QVariant &v : chapterVerses) {
            if (m_searchResults.size() >= maxResults)
                return;
            const QVariantMap vm = v.toMap();
            const QString text = vm.value(QStringLiteral("text")).toString();
            if (!text.contains(needle, Qt::CaseInsensitive))
                continue;
            const int verseNum = vm.value(QStringLiteral("verse")).toInt();
            const QString vKey = verseKey(bookNum, chNum, verseNum);
            if (seenVerses.contains(vKey))
                continue;
            seenVerses.insert(vKey);

            QVariantMap hit;
            hit.insert(QStringLiteral("bookNumber"), bookNum);
            hit.insert(QStringLiteral("bookName"), bookName);
            hit.insert(QStringLiteral("chapter"), chNum);
            hit.insert(QStringLiteral("verse"), verseNum);
            hit.insert(QStringLiteral("reference"), QStringLiteral("%1 %2:%3").arg(bookName).arg(chNum).arg(verseNum));
            hit.insert(QStringLiteral("text"), text);
            hit.insert(QStringLiteral("translation"), translationLabel);
            m_searchResults.append(hit);
        }
    };

    // 1. Search current chapter first
    visitedChapters.insert(QStringLiteral("%1_%2").arg(m_currentBookNumber).arg(m_currentChapter));
    scanChapter(m_currentBookNumber, m_currentChapter, m_verses, m_currentTranslation);

    // 2. Search all cached chapters on disk for the active translation (canonical order)
    if (m_searchResults.size() < maxResults) {
        struct DiskEntry {
            int book;
            int chapter;
            QString path;
        };
        QList<DiskEntry> entries;
        const QString transDir = m_cacheDir + QLatin1Char('/') + m_currentTranslation;
        QDirIterator it(transDir, {QStringLiteral("*.json")}, QDir::Files);
        while (it.hasNext()) {
            const QString path = it.next();
            const QString stem = QFileInfo(path).completeBaseName();
            const QStringList parts = stem.split(QLatin1Char('_'));
            if (parts.size() != 2)
                continue;
            bool okB = false, okC = false;
            const int bNum = parts.at(0).toInt(&okB);
            const int cNum = parts.at(1).toInt(&okC);
            if (!okB || !okC || bNum < 1 || bNum > 66 || cNum < 1)
                continue;
            entries.append({bNum, cNum, path});
        }

        std::sort(entries.begin(), entries.end(), [](const DiskEntry &a, const DiskEntry &b) {
            if (a.book != b.book)
                return a.book < b.book;
            return a.chapter < b.chapter;
        });

        for (const auto &entry : entries) {
            if (m_searchResults.size() >= maxResults)
                break;
            const QString chKey = QStringLiteral("%1_%2").arg(entry.book).arg(entry.chapter);
            if (visitedChapters.contains(chKey))
                continue;
            visitedChapters.insert(chKey);
            const QVariantList verses = loadChapterFromCache(m_currentTranslation, entry.book, entry.chapter);
            if (!verses.isEmpty())
                scanChapter(entry.book, entry.chapter, verses, m_currentTranslation);
        }
    }

    // 3. Also search the 5 bundled offline chapters (if not already visited from cache)
    if (m_searchResults.size() < maxResults) {
        static constexpr std::array<std::pair<int, int>, 5> kBundledList = {{
            {1, 1}, {19, 23}, {43, 1}, {43, 3}, {45, 8}
        }};
        for (const auto &[bNum, cNum] : kBundledList) {
            if (m_searchResults.size() >= maxResults)
                break;
            const QString chKey = QStringLiteral("%1_%2").arg(bNum).arg(cNum);
            if (visitedChapters.contains(chKey))
                continue;
            visitedChapters.insert(chKey);
            scanChapter(bNum, cNum, bundledChapter(bNum, cNum), QStringLiteral("KJV"));
        }
    }

    emit searchResultsChanged();
}
