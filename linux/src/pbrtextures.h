#pragma once

#include <QHash>
#include <QImage>
#include <QMutex>
#include <QQuickImageProvider>
#include <QSize>
#include <QString>
#include <QStringList>

class PbrTextureProvider : public QQuickImageProvider {
public:
    explicit PbrTextureProvider(const QString &extraBlenderDir = QString());

    QImage requestImage(const QString &id, QSize *size, const QSize &requestedSize) override;

    static QStringList supportedTextureNames();
    static QImage generateProcedural(const QString &name, int dimension = 512);
    static QString sanitizeName(const QString &id);

private:
    QImage tryLoadBlenderAsset(const QString &safeName) const;

    QString m_extraBlenderDir;
    mutable QMutex m_mutex;
    QHash<QString, QImage> m_cache;
};
