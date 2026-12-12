// seeker — calm native Linux CRT Markdown terminal, e-ink writer, EPUB/PDF e-reader, and 3D study Bible.

#include <QGuiApplication>
#include <QIcon>
#include <QKeySequence>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QSGRendererInterface>
#include <QTimer>
#include <QUrl>

#include "backend.h"
#include "pbrtextures.h"
#include "pdfparser.h"
#include "theme.h"
#include "translator.h"

int main(int argc, char *argv[]) {
    QGuiApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("seeker"));
    app.setApplicationVersion(QStringLiteral(SEEKER_VERSION));

    // Matches the window to seeker.desktop so Wayland app_id and the Omarchy
    // launcher bind the installed icon.
    app.setDesktopFileName(QStringLiteral("seeker"));
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("seeker"), QIcon(QStringLiteral(":/seeker.svg"))));

    QQuickStyle::setStyle(QStringLiteral("Material"));

    Translator translator;
    app.installTranslator(&translator);

    Theme theme;
    Backend backend;

    // Optional file path argument (e.g. `seeker notes.md` or `seeker book.epub`).
    const QStringList args = app.arguments();
    if (args.size() > 1 && !args.at(1).startsWith(QLatin1Char('-'))) {
        backend.openFileArgument(args.at(1));
    }

    // Optional mode override for offscreen verification (`SEEKER_START_MODE=terminal|writer|reader|bible`).
    if (const QString startMode = qEnvironmentVariable("SEEKER_START_MODE"); !startMode.isEmpty()) {
        backend.config()->setActiveMode(startMode);
    }

    QQmlApplicationEngine engine;
    QObject::connect(&translator, &Translator::changed, &engine, &QQmlEngine::retranslate);

    // Register GPU PBR texture & PDF page image providers before loading QML.
    engine.addImageProvider(QStringLiteral("pbr"), new PbrTextureProvider());
    engine.addImageProvider(QString::fromLatin1(PdfPageImageProvider::kProviderName), new PdfPageImageProvider());

    engine.rootContext()->setContextProperty(QStringLiteral("translator"), &translator);
    engine.rootContext()->setContextProperty(QStringLiteral("theme"), &theme);
    engine.rootContext()->setContextProperty(QStringLiteral("backend"), &backend);
    engine.rootContext()->setContextProperty(QStringLiteral("config"), backend.config());
    engine.rootContext()->setContextProperty(QStringLiteral("notes"), backend.notes());
    engine.rootContext()->setContextProperty(QStringLiteral("library"), backend.library());
    engine.rootContext()->setContextProperty(QStringLiteral("bible"), backend.bible());
    engine.rootContext()->setContextProperty(QStringLiteral("audio"), backend.audio());

    engine.load(QUrl(QStringLiteral("qrc:/Main.qml")));
    if (engine.rootObjects().isEmpty())
        return 1;

    if (auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().constFirst())) {
        QObject::connect(window, &QQuickWindow::sceneGraphInitialized, window, [window, &backend] {
            const auto *ri = window->rendererInterface();
            const bool supported = ri && (ri->graphicsApi() != QSGRendererInterface::Software);
            QMetaObject::invokeMethod(&backend, [&backend, supported] {
                backend.setShadersSupported(supported);
            }, Qt::QueuedConnection);
        }, Qt::DirectConnection);
    }

    // `omarchy agent look app` offscreen screenshot harness.
    if (const QString shot = qEnvironmentVariable("OMARCHY_LOOK_SCREENSHOT"); !shot.isEmpty()) {
        const QStringList size = qEnvironmentVariable("OMARCHY_LOOK_SIZE").split(QLatin1Char('x'));
        if (auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().constFirst()); window && size.size() == 2)
            window->resize(size[0].toInt(), size[1].toInt());
        const QStringList keys = qEnvironmentVariable("OMARCHY_LOOK_KEYS").split(QLatin1Char(' '), Qt::SkipEmptyParts);
        for (int i = 0; i < keys.size(); ++i) {
            QTimer::singleShot(800 + i * 350, &app, [&engine, key = QKeySequence(keys[i])] {
                for (QObject *shortcut : engine.rootObjects().constFirst()->findChildren<QObject *>()) {
                    if (qstrcmp(shortcut->metaObject()->className(), "QQuickShortcut") == 0
                        && shortcut->property("enabled").toBool()
                        && QKeySequence(shortcut->property("sequence").toString()) == key) {
                        QMetaObject::invokeMethod(shortcut, "activated");
                        break;
                    }
                }
            });
        }
        const int delay = qEnvironmentVariableIsSet("OMARCHY_LOOK_DELAY_MS")
                              ? qEnvironmentVariableIntValue("OMARCHY_LOOK_DELAY_MS")
                              : 1600;
        QTimer::singleShot(800 + keys.size() * 350 + delay, &app, [&engine, shot] {
            if (auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().constFirst()))
                window->grabWindow().save(shot);
            QCoreApplication::quit();
        });
    }

    return app.exec();
}
