#pragma once

#include "filepicker.h"

#include <QDBusMessage>
#include <QHash>
#include <QString>
#include <QVariantMap>
#include <memory>

// xdg-desktop-portal FileChooser implementation over the D-Bus session bus.
// Uses org.freedesktop.portal.FileChooser (OpenFile / OpenFile+directory / SaveFile)
// with per-request handle tokens and safe lifetime cleanup.
class PortalFilePicker : public FilePicker {
    Q_OBJECT

public:
    explicit PortalFilePicker(QObject *parent = nullptr);
    ~PortalFilePicker() override;

    QString parentWindowHandle() const { return m_parentWindowHandle; }
    void setParentWindowHandle(const QString &handle) { m_parentWindowHandle = handle; }

    void openFile(const Request &request, Callback callback) override;
    void openDirectory(const Request &request, Callback callback) override;
    void saveFile(const Request &request, Callback callback) override;

private slots:
    void onPortalResponse(uint response, const QVariantMap &results, const QDBusMessage &message);

private:
    struct PendingRequest;

    void invokePortal(const QString &method, const Request &request, bool directoryMode, Callback callback);
    void subscribePath(const std::shared_ptr<PendingRequest> &pending, const QString &objectPath);
    void finishRequest(const std::shared_ptr<PendingRequest> &pending, const QStringList &paths);

    QString m_parentWindowHandle;
    quint64 m_nextToken = 1;
    QHash<QString, std::shared_ptr<PendingRequest>> m_pendingByPath;
};
