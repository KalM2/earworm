// Library — folder-based audiobook scanner and collection model.
// Follows Omacut (MIT, David Heinemeier Hansson).

#include "library.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QJsonArray>
#include <QSaveFile>
#include <QStandardPaths>
#include <algorithm>

namespace {

QString normalizedFolder(const QString &folder) {
    return QDir::cleanPath(QFileInfo(folder).absoluteFilePath());
}

}

Library::Library(QObject *parent)
    : QAbstractListModel(parent), m_filter("all") {
    m_debounce.setSingleShot(true);
    m_debounce.setInterval(500);
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, [this] { m_debounce.start(); });
    connect(&m_debounce, &QTimer::timeout, this, &Library::rescan);

    loadRootFolder();
}

int Library::rowCount(const QModelIndex &) const {
    return m_filtered.size();
}

QVariant Library::data(const QModelIndex &index, int role) const {
    if (!index.isValid() || index.row() < 0 || index.row() >= m_filtered.size())
        return {};

    Book *book = m_filtered[index.row()];
    switch (role) {
    case TitleRole: return book->title();
    case AuthorRole: return book->author();
    case CoverPathRole: return book->coverPath();
    case StatusRole: return book->status();
    case ProgressRole: return book->progressPercent();
    case FolderRole: return book->folder();
    case ChapterCountRole: return book->chapterCount();
    case TotalDurationRole: return book->totalDurationMs();
    case BookObjectRole: return QVariant::fromValue(book);
    default: return {};
    }
}

QHash<int, QByteArray> Library::roleNames() const {
    return {
        {TitleRole, "title"},
        {AuthorRole, "author"},
        {CoverPathRole, "coverPath"},
        {StatusRole, "status"},
        {ProgressRole, "progress"},
        {FolderRole, "folder"},
        {ChapterCountRole, "chapterCount"},
        {TotalDurationRole, "totalDuration"},
        {BookObjectRole, "bookObject"}
    };
}

void Library::setRootFolder(const QString &folder) {
    if (m_rootFolder == folder) return;
    m_rootFolder = folder;
    saveRootFolder();
    emit rootFolderChanged();
    scan();
}

void Library::setFilter(const QString &filter) {
    if (filter != "all" && filter != "new" && filter != "started" && filter != "finished")
        return;
    if (m_filter == filter) return;
    m_filter = filter;
    emit filterChanged();
    applyFilter();
}

void Library::setSearch(const QString &search) {
    if (m_search == search)
        return;
    m_search = search;
    emit searchChanged();
    applyFilter();
}

void Library::setSortOrder(const QString &sortOrder) {
    if (sortOrder != "recently-played" && sortOrder != "title"
        && sortOrder != "author" && sortOrder != "length")
        return;
    if (m_sortOrder == sortOrder)
        return;
    m_sortOrder = sortOrder;
    emit sortOrderChanged();
    applyFilter();
}

Book *Library::recentBook() const {
    Book *recent = nullptr;
    for (Book *book : m_books) {
        if ((!m_showHidden && isHidden(book->folder())) || book->lastPlayedMs() <= 0)
            continue;
        if (!recent || book->lastPlayedMs() > recent->lastPlayedMs())
            recent = book;
    }
    return recent;
}

void Library::setShowHidden(bool show) {
    if (m_showHidden == show)
        return;
    m_showHidden = show;
    emit showHiddenChanged();
    applyFilter();
}

QVariantList Library::hiddenBooks() const {
    QVariantList result;
    for (const QString &folder : m_hiddenFolders) {
        Book *book = bookByFolder(folder);
        result.append(QVariantMap{
            {"folder", folder},
            {"title", book ? book->title() : QFileInfo(folder).fileName()}
        });
    }
    return result;
}

int Library::countForFilter(const QString &filter) const {
    if (filter != "all" && filter != "new" && filter != "started" && filter != "finished")
        return 0;
    int total = 0;
    for (const Book *book : m_books) {
        if ((!m_showHidden && isHidden(book->folder())) || !matchesSearch(book))
            continue;
        if (filter == "all" || book->status() == filter)
            ++total;
    }
    return total;
}

bool Library::hideBook(const QString &folder) {
    if (folder.trimmed().isEmpty())
        return false;
    const QString normalized = normalizedFolder(folder);
    if (normalized.isEmpty() || isHidden(normalized))
        return false;
    m_hiddenFolders.append(normalized);
    if (!saveConfig()) {
        m_hiddenFolders.removeAll(normalized);
        m_error = tr("Could not update hidden books");
        emit errorChanged();
        return false;
    }
    m_error.clear();
    emit errorChanged();
    emit hiddenBooksChanged();
    applyFilter();
    return true;
}

bool Library::restoreBook(const QString &folder) {
    if (folder.trimmed().isEmpty())
        return false;
    const QString normalized = normalizedFolder(folder);
    if (!isHidden(normalized))
        return false;
    const QStringList previous = m_hiddenFolders;
    m_hiddenFolders.removeAll(normalized);
    if (!saveConfig()) {
        m_hiddenFolders = previous;
        m_error = tr("Could not update hidden books");
        emit errorChanged();
        return false;
    }
    m_error.clear();
    emit errorChanged();
    emit hiddenBooksChanged();
    applyFilter();
    return true;
}

bool Library::markBookFinished(const QString &folder) {
    Book *book = bookByFolder(folder);
    if (!book)
        return false;
    book->markFinished();
    return true;
}

bool Library::markBookNew(const QString &folder) {
    Book *book = bookByFolder(folder);
    if (!book)
        return false;
    book->markNew();
    return true;
}

Book *Library::bookByFolder(const QString &folder) const {
    const QString normalized = normalizedFolder(folder);
    for (Book *book : m_books) {
        if (normalizedFolder(book->folder()) == normalized)
            return book;
    }
    return nullptr;
}

Book *Library::bookAt(int index) const {
    if (index >= 0 && index < m_filtered.size())
        return m_filtered[index];
    return nullptr;
}

void Library::rescan() {
    scan();
}

void Library::scan() {
    if (m_rootFolder.isEmpty() || !QDir(m_rootFolder).exists()) {
        m_books.clear();
        applyFilter();
        return;
    }

    // Remove old watches.
    auto watched = m_watcher.directories();
    if (!watched.isEmpty())
        m_watcher.removePaths(watched);

    m_watcher.addPath(m_rootFolder);

    // Find all subfolders that contain audio files.
    QStringList audioExts = {"mp3", "m4a", "m4b", "ogg", "opus", "flac", "wma", "wav", "aac"};
    QStringList audioFilters;
    for (const auto &ext : audioExts)
        audioFilters << ("*." + ext);

    QDir rootDir(m_rootFolder);
    QStringList bookFolders;

    // Each immediate subfolder with audio files is a book.
    for (const auto &entry : rootDir.entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
        QString subPath = rootDir.absoluteFilePath(entry);
        QDir subDir(subPath);
        if (!subDir.entryList(audioFilters, QDir::Files).isEmpty())
            bookFolders << subPath;
    }

    // Also check if the root folder itself contains audio files (single-book mode).
    if (!rootDir.entryList(audioFilters, QDir::Files).isEmpty() && bookFolders.isEmpty())
        bookFolders << m_rootFolder;

    // Build a set of existing folders to detect new and removed books.
    QHash<QString, Book *> existing;
    for (auto *book : m_books)
        existing[normalizedFolder(book->folder())] = book;

    QList<Book *> newBooks;
    for (const auto &folder : bookFolders) {
        m_watcher.addPath(folder);

        const QString normalized = normalizedFolder(folder);
        if (existing.contains(normalized)) {
            newBooks.append(existing.take(normalized));
        } else {
            auto *book = new Book(folder, this);
            book->scanFiles();
            book->loadState();
            connect(book, &Book::progressChanged, this, [this, book] {
                book->saveState();
                const int row = m_filtered.indexOf(book);
                if (row >= 0)
                    emit dataChanged(index(row), index(row), {StatusRole, ProgressRole});
            });
            connect(book, &Book::statusChanged, this, &Library::applyFilter);
            connect(book, &Book::lastPlayedChanged, this, [this, book] {
                book->saveState();
                applyFilter();
            });
            connect(book, &Book::bookmarksChanged, this, [book] { book->saveState(); });
            newBooks.append(book);
        }
    }

    // Delete removed books.
    for (auto *book : existing)
        book->deleteLater();

    // Sort by title.
    std::sort(newBooks.begin(), newBooks.end(), [](const Book *a, const Book *b) {
        return a->title().toLower() < b->title().toLower();
    });

    m_books = newBooks;
    applyFilter();

    emit hiddenBooksChanged();
}

void Library::applyFilter() {
    beginResetModel();

    m_filtered.clear();
    for (auto *book : m_books) {
        if (!m_showHidden && isHidden(book->folder()))
            continue;
        if (m_filter != "all" && book->status() != m_filter)
            continue;
        if (!matchesSearch(book))
            continue;
        m_filtered.append(book);
    }

    std::sort(m_filtered.begin(), m_filtered.end(), [this](const Book *a, const Book *b) {
        if (m_sortOrder == "recently-played" && a->lastPlayedMs() != b->lastPlayedMs())
            return a->lastPlayedMs() > b->lastPlayedMs();
        if (m_sortOrder == "author" && a->author().compare(b->author(), Qt::CaseInsensitive) != 0)
            return a->author().compare(b->author(), Qt::CaseInsensitive) < 0;
        if (m_sortOrder == "length" && a->totalDurationMs() != b->totalDurationMs())
            return a->totalDurationMs() > b->totalDurationMs();
        return a->title().compare(b->title(), Qt::CaseInsensitive) < 0;
    });

    endResetModel();
    emit countChanged();
    emit recentBookChanged();
}

bool Library::isHidden(const QString &folder) const {
    const QString normalized = normalizedFolder(folder);
    return std::any_of(m_hiddenFolders.cbegin(), m_hiddenFolders.cend(),
                       [&normalized](const QString &hidden) {
                           return normalizedFolder(hidden) == normalized;
                       });
}

bool Library::matchesSearch(const Book *book) const {
    if (m_search.trimmed().isEmpty())
        return true;
    return book->title().contains(m_search.trimmed(), Qt::CaseInsensitive)
        || book->author().contains(m_search.trimmed(), Qt::CaseInsensitive);
}

void Library::saveAll() const {
    for (const auto *book : m_books)
        book->saveState();
}

void Library::loadRootFolder() {
    QString configDir = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
    QFile file(configDir + "/config.json");
    if (!file.open(QIODevice::ReadOnly)) return;

    auto doc = QJsonDocument::fromJson(file.readAll());
    const QJsonObject config = doc.object();
    QString folder = config.value("rootFolder").toString();
    for (const auto &value : config.value("hiddenFolders").toArray()) {
        if (value.isString())
            m_hiddenFolders.append(normalizedFolder(value.toString()));
    }
    if (!folder.isEmpty() && QDir(folder).exists()) {
        m_rootFolder = folder;
        emit const_cast<Library *>(this)->rootFolderChanged();
        const_cast<Library *>(this)->scan();
    }
}

void Library::saveRootFolder() const {
    saveConfig();
}

bool Library::saveConfig() const {
    QString configDir = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
    if (!QDir().mkpath(configDir))
        return false;

    const QString path = configDir + "/config.json";
    QJsonObject obj;
    QFile existing(path);
    if (existing.open(QIODevice::ReadOnly))
        obj = QJsonDocument::fromJson(existing.readAll()).object();
    obj["rootFolder"] = m_rootFolder;
    QJsonArray hidden;
    for (const QString &folder : m_hiddenFolders)
        hidden.append(folder);
    obj["hiddenFolders"] = hidden;

    QSaveFile file(path);
    if (!file.open(QIODevice::WriteOnly))
        return false;
    const QByteArray contents = QJsonDocument(obj).toJson(QJsonDocument::Compact);
    if (file.write(contents) != contents.size())
        return false;
    return file.commit();
}
