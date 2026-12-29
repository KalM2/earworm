// FolderPicker uses xdg-desktop-portal on Linux and the native Qt picker elsewhere.

#pragma once

#include <QObject>
#include <QString>
#include <QVariantMap>
#include <QtGlobal>
#ifdef Q_OS_LINUX
#include <QDBusObjectPath>
#endif

class FolderPicker : public QObject {
    Q_OBJECT

public:
    explicit FolderPicker(QObject *parent = nullptr);

    Q_INVOKABLE void openFolder(const QString &title);

signals:
    void folderSelected(const QString &path);
    void cancelled();
    void failed(const QString &message);

private slots:
#ifdef Q_OS_LINUX
    void onResponse(uint response, const QVariantMap &results);
#endif

private:
#ifdef Q_OS_LINUX
    QDBusObjectPath m_requestPath;
#endif
};
