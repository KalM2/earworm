// Library — scans a root folder for audiobook subfolders, manages the collection.

#pragma once

#include <QAbstractListModel>
#include <QFileSystemWatcher>
#include <QVariantList>
#include <QList>
#include <QObject>
#include <QTimer>
#include <QStringList>

#include "book.h"

class Library : public QAbstractListModel {
    Q_OBJECT
    Q_PROPERTY(QString rootFolder READ rootFolder WRITE setRootFolder NOTIFY rootFolderChanged)
    Q_PROPERTY(int count READ count NOTIFY countChanged)
    Q_PROPERTY(int totalBookCount READ totalBookCount NOTIFY countChanged)
    Q_PROPERTY(QString filter READ filter WRITE setFilter NOTIFY filterChanged)
    Q_PROPERTY(QString search READ search WRITE setSearch NOTIFY searchChanged)
    Q_PROPERTY(QString sortOrder READ sortOrder WRITE setSortOrder NOTIFY sortOrderChanged)
    Q_PROPERTY(Book *recentBook READ recentBook NOTIFY recentBookChanged)
    Q_PROPERTY(bool showHidden READ showHidden WRITE setShowHidden NOTIFY showHiddenChanged)
    Q_PROPERTY(QVariantList hiddenBooks READ hiddenBooks NOTIFY hiddenBooksChanged)
    Q_PROPERTY(QString error READ error NOTIFY errorChanged)

public:
    enum Roles {
        TitleRole = Qt::UserRole + 1,
        AuthorRole,
        CoverPathRole,
        StatusRole,
        ProgressRole,
        FolderRole,
        ChapterCountRole,
        TotalDurationRole,
        BookObjectRole
    };

    explicit Library(QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    QString rootFolder() const { return m_rootFolder; }
    void setRootFolder(const QString &folder);

    int count() const { return m_filtered.size(); }
    int totalBookCount() const { return m_books.size(); }
    QString error() const { return m_error; }

    QString filter() const { return m_filter; }
    Q_INVOKABLE void setFilter(const QString &filter);
    QString search() const { return m_search; }
    void setSearch(const QString &search);
    QString sortOrder() const { return m_sortOrder; }
    void setSortOrder(const QString &sortOrder);
    Book *recentBook() const;
    bool showHidden() const { return m_showHidden; }
    void setShowHidden(bool show);
    QVariantList hiddenBooks() const;
    Q_INVOKABLE int countForFilter(const QString &filter) const;
    Q_INVOKABLE bool hideBook(const QString &folder);
    Q_INVOKABLE bool restoreBook(const QString &folder);
    Q_INVOKABLE bool markBookFinished(const QString &folder);
    Q_INVOKABLE bool markBookNew(const QString &folder);
    Q_INVOKABLE Book *bookByFolder(const QString &folder) const;

    Q_INVOKABLE Book *bookAt(int index) const;
    Q_INVOKABLE void rescan();
    Q_INVOKABLE void saveAll() const;

signals:
    void rootFolderChanged();
    void countChanged();
    void filterChanged();
    void searchChanged();
    void sortOrderChanged();
    void recentBookChanged();
    void showHiddenChanged();
    void hiddenBooksChanged();
    void errorChanged();

private:
    void scan();
    void applyFilter();
    bool isHidden(const QString &folder) const;
    bool matchesSearch(const Book *book) const;
    void loadRootFolder();
    void saveRootFolder() const;
    bool saveConfig() const;

    QString m_rootFolder;
    QString m_filter; // "all", "new", "started", "finished"
    QString m_search;
    QString m_sortOrder = "recently-played";
    QStringList m_hiddenFolders;
    bool m_showHidden = false;
    QString m_error;
    QList<Book *> m_books;
    QList<Book *> m_filtered;
    QFileSystemWatcher m_watcher;
    QTimer m_debounce;
};
