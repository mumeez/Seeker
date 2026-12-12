#include "portalfilepicker.h"

#include <QCoreApplication>
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMetaType>
#include <QDBusObjectPath>
#include <QDBusPendingCall>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QPointer>
#include <QTimer>
#include <QUrl>
#include <mutex>

namespace {

struct PortalFilterRule {
    quint32 type = 0; // 0 = glob pattern, 1 = MIME type
    QString pattern;
};

struct PortalFilter {
    QString label;
    QList<PortalFilterRule> rules;
};

} // namespace

Q_DECLARE_METATYPE(PortalFilterRule)
Q_DECLARE_METATYPE(QList<PortalFilterRule>)
Q_DECLARE_METATYPE(PortalFilter)
Q_DECLARE_METATYPE(QList<PortalFilter>)

static QDBusArgument &operator<<(QDBusArgument &arg, const PortalFilterRule &rule) {
    arg.beginStructure();
    arg << rule.type << rule.pattern;
    arg.endStructure();
    return arg;
}

static const QDBusArgument &operator>>(const QDBusArgument &arg, PortalFilterRule &rule) {
    arg.beginStructure();
    arg >> rule.type >> rule.pattern;
    arg.endStructure();
    return arg;
}

static QDBusArgument &operator<<(QDBusArgument &arg, const PortalFilter &filter) {
    arg.beginStructure();
    arg << filter.label << filter.rules;
    arg.endStructure();
    return arg;
}

static const QDBusArgument &operator>>(const QDBusArgument &arg, PortalFilter &filter) {
    arg.beginStructure();
    arg >> filter.label >> filter.rules;
    arg.endStructure();
    return arg;
}

namespace {

constexpr auto kPortalService = "org.freedesktop.portal.Desktop";
constexpr auto kPortalPath = "/org/freedesktop/portal/desktop";
constexpr auto kFileChooserInterface = "org.freedesktop.portal.FileChooser";
constexpr auto kRequestInterface = "org.freedesktop.portal.Request";

void ensurePortalMetaTypesRegistered() {
    static std::once_flag flag;
    std::call_once(flag, [] {
        qDBusRegisterMetaType<PortalFilterRule>();
        qDBusRegisterMetaType<QList<PortalFilterRule>>();
        qDBusRegisterMetaType<PortalFilter>();
        qDBusRegisterMetaType<QList<PortalFilter>>();
    });
}

QString sanitizeBusSender(const QString &baseService) {
    QString out = baseService;
    if (out.startsWith(QLatin1Char(':')))
        out.remove(0, 1);
    out.replace(QLatin1Char('.'), QLatin1Char('_'));
    return out;
}

} // namespace

struct PortalFilePicker::PendingRequest {
    QStringList subscribedPaths;
    FilePicker::Callback callback;
    bool finished = false;
};

PortalFilePicker::PortalFilePicker(QObject *parent) : FilePicker(parent) {
    ensurePortalMetaTypesRegistered();
}

PortalFilePicker::~PortalFilePicker() {
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (bus.isConnected()) {
        for (auto it = m_pendingByPath.cbegin(); it != m_pendingByPath.cend(); ++it) {
            bus.disconnect(QLatin1String(kPortalService), it.key(), QLatin1String(kRequestInterface),
                           QStringLiteral("Response"), this,
                           SLOT(onPortalResponse(uint,QVariantMap,QDBusMessage)));
        }
    }
    m_pendingByPath.clear();
}

void PortalFilePicker::openFile(const Request &request, Callback callback) {
    invokePortal(QStringLiteral("OpenFile"), request, false, std::move(callback));
}

void PortalFilePicker::openDirectory(const Request &request, Callback callback) {
    invokePortal(QStringLiteral("OpenFile"), request, true, std::move(callback));
}

void PortalFilePicker::saveFile(const Request &request, Callback callback) {
    invokePortal(QStringLiteral("SaveFile"), request, false, std::move(callback));
}

void PortalFilePicker::subscribePath(const std::shared_ptr<PendingRequest> &pending, const QString &objectPath) {
    if (objectPath.isEmpty() || pending->subscribedPaths.contains(objectPath))
        return;

    QDBusConnection bus = QDBusConnection::sessionBus();
    bus.connect(QLatin1String(kPortalService), objectPath, QLatin1String(kRequestInterface),
                QStringLiteral("Response"), this, SLOT(onPortalResponse(uint,QVariantMap,QDBusMessage)));
    pending->subscribedPaths.append(objectPath);
    m_pendingByPath.insert(objectPath, pending);
}

void PortalFilePicker::finishRequest(const std::shared_ptr<PendingRequest> &pending, const QStringList &paths) {
    if (!pending || pending->finished)
        return;
    pending->finished = true;

    QDBusConnection bus = QDBusConnection::sessionBus();
    for (const QString &path : pending->subscribedPaths) {
        if (bus.isConnected()) {
            bus.disconnect(QLatin1String(kPortalService), path, QLatin1String(kRequestInterface),
                           QStringLiteral("Response"), this,
                           SLOT(onPortalResponse(uint,QVariantMap,QDBusMessage)));
        }
        m_pendingByPath.remove(path);
    }
    pending->subscribedPaths.clear();

    auto cb = std::move(pending->callback);
    if (cb)
        cb(paths);
}

void PortalFilePicker::onPortalResponse(uint response, const QVariantMap &results, const QDBusMessage &message) {
    const auto it = m_pendingByPath.constFind(message.path());
    if (it == m_pendingByPath.constEnd())
        return;

    const std::shared_ptr<PendingRequest> pending = it.value();
    QStringList localPaths;
    if (response == 0) {
        const QStringList uris = results.value(QStringLiteral("uris")).toStringList();
        localPaths.reserve(uris.size());
        for (const QString &uri : uris) {
            const QUrl url(uri);
            if (url.isLocalFile()) {
                localPaths.append(url.toLocalFile());
            } else if (!uri.isEmpty()) {
                localPaths.append(uri);
            }
        }
    }

    finishRequest(pending, localPaths);
}

void PortalFilePicker::invokePortal(const QString &method, const Request &request, bool directoryMode,
                                    Callback callback) {
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected()) {
        if (callback) {
            QPointer<PortalFilePicker> guard(this);
            QTimer::singleShot(0, this, [guard, cb = std::move(callback)] {
                if (guard)
                    cb({});
            });
        }
        return;
    }

    const QString token = QStringLiteral("seeker_%1_%2")
                              .arg(QCoreApplication::applicationPid())
                              .arg(m_nextToken++);
    const QString sender = sanitizeBusSender(bus.baseService());
    const QString predictedPath
        = QStringLiteral("/org/freedesktop/portal/desktop/request/%1/%2").arg(sender, token);

    QVariantMap options;
    options.insert(QStringLiteral("handle_token"), token);

    if (!request.acceptLabel.isEmpty())
        options.insert(QStringLiteral("accept_label"), request.acceptLabel);

    if (method == QLatin1String("OpenFile")) {
        options.insert(QStringLiteral("multiple"), request.multiple);
        if (directoryMode)
            options.insert(QStringLiteral("directory"), true);
    } else if (method == QLatin1String("SaveFile")) {
        if (!request.currentName.isEmpty())
            options.insert(QStringLiteral("current_name"), request.currentName);
    }

    if (!request.currentFolder.isEmpty()) {
        QByteArray folderBytes = request.currentFolder.toUtf8();
        folderBytes.append('\0');
        options.insert(QStringLiteral("current_folder"), folderBytes);
    }

    if (!directoryMode && !request.filters.isEmpty()) {
        QList<PortalFilter> portalFilters;
        portalFilters.reserve(request.filters.size());
        for (const Filter &filter : request.filters) {
            PortalFilter pf;
            pf.label = filter.label;
            for (const QString &pattern : filter.patterns) {
                pf.rules.append(PortalFilterRule{0u, pattern});
            }
            if (!pf.rules.isEmpty())
                portalFilters.append(std::move(pf));
        }
        if (!portalFilters.isEmpty())
            options.insert(QStringLiteral("filters"), QVariant::fromValue(portalFilters));
    }

    auto pending = std::make_shared<PendingRequest>();
    pending->callback = std::move(callback);
    subscribePath(pending, predictedPath);

    QDBusMessage msg = QDBusMessage::createMethodCall(QLatin1String(kPortalService), QLatin1String(kPortalPath),
                                                      QLatin1String(kFileChooserInterface), method);
    msg << m_parentWindowHandle << request.title << options;

    auto *watcher = new QDBusPendingCallWatcher(bus.asyncCall(msg), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, pending](QDBusPendingCallWatcher *w) {
        w->deleteLater();
        if (pending->finished)
            return;

        QDBusPendingReply<QDBusObjectPath> reply = *w;
        if (reply.isError()) {
            finishRequest(pending, {});
            return;
        }

        const QString actualPath = reply.value().path();
        if (!actualPath.isEmpty())
            subscribePath(pending, actualPath);
    });
}
