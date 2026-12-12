#pragma once

#include <QList>
#include <QObject>
#include <QString>
#include <QStringList>
#include <functional>

// Abstract asynchronous file/directory picker so production code uses
// xdg-desktop-portal (PortalFilePicker) while tests can inject a fake.
class FilePicker : public QObject {
    Q_OBJECT

public:
    struct Filter {
        QString label;
        QStringList patterns; // Glob patterns such as "*.md", "*.epub", "*.pdf"
    };

    struct Request {
        QString title;
        QString acceptLabel;
        QString currentFolder;
        QString currentName; // Suggested filename for saveFile()
        QList<Filter> filters;
        bool multiple = false;
    };

    // Invoked asynchronously with selected local paths (empty if cancelled or failed).
    using Callback = std::function<void(const QStringList &paths)>;

    explicit FilePicker(QObject *parent = nullptr) : QObject(parent) {}
    ~FilePicker() override = default;

    virtual void openFile(const Request &request, Callback callback) = 0;
    virtual void openDirectory(const Request &request, Callback callback) = 0;
    virtual void saveFile(const Request &request, Callback callback) = 0;
};
