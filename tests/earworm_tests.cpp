#include <QDataStream>
#include <QColor>
#include <QAccessibilityHints>
#include <QAccessible>
#include <QDir>
#include <QFile>
#include <QImage>
#include <QProcess>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QQuickItem>
#include <QQuickWindow>
#include <QStyleHints>
#include <QSettings>
#include <QStandardPaths>
#include <QTemporaryDir>
#include <QUrl>
#include <QtTest>

#include "backend.h"
#include "book.h"
#include "iconprovider.h"
#include "sleeptimer.h"
#include "theme.h"
#include "translator.h"

class EarwormTests : public QObject {
    Q_OBJECT

private:
    static QQuickItem *findVisualItem(QQuickItem *root, const QString &objectName)
    {
        if (!root)
            return nullptr;
        if (root->objectName() == objectName)
            return root;
        for (QQuickItem *child : root->childItems()) {
            if (QQuickItem *match = findVisualItem(child, objectName))
                return match;
        }
        return nullptr;
    }

    static bool writeSilentWav(const QString &path, int seconds)
    {
        constexpr quint32 sampleRate = 8000;
        const quint32 dataSize = sampleRate * seconds;
        QFile file(path);
        if (!file.open(QIODevice::WriteOnly))
            return false;

        if (file.write("RIFF", 4) != 4)
            return false;
        QDataStream stream(&file);
        stream.setByteOrder(QDataStream::LittleEndian);
        stream << quint32(36 + dataSize);
        if (file.write("WAVEfmt ", 8) != 8)
            return false;
        stream << quint32(16) << quint16(1) << quint16(1) << sampleRate << sampleRate
               << quint16(1) << quint16(8);
        if (file.write("data", 4) != 4)
            return false;
        stream << dataSize;
        return stream.status() == QDataStream::Ok && file.resize(44 + dataSize);
    }

private slots:
    void bookDefaultsToFolderName()
    {
        QTemporaryDir dir;
        Book book(dir.path());
        QCOMPARE(book.title(), QFileInfo(dir.path()).fileName());
        QCOMPARE(book.status(), QString("new"));
        QCOMPARE(book.lastPlayedMs(), qint64(0));
    }

    void bookProgressChangesStatus()
    {
        QTemporaryDir dir;
        Book book(dir.path());
        // Can't set progress without chapters, so manually test status.
        QCOMPARE(book.status(), QString("new"));
        book.markFinished();
        QCOMPARE(book.status(), QString("finished"));
        book.markNew();
        QCOMPARE(book.status(), QString("new"));
    }

    void bookBookmarks()
    {
        QTemporaryDir dir;
        Book book(dir.path());
        QCOMPARE(book.bookmarks().size(), 0);
        book.addBookmark("test");
        QCOMPARE(book.bookmarks().size(), 1);
        QCOMPARE(book.bookmarks().first().label, QString("test"));
        book.removeBookmark(0);
        QCOMPARE(book.bookmarks().size(), 0);
    }

    void bookmarksStaySortedByPlaybackPosition()
    {
        QTemporaryDir dir;
        QVERIFY(writeSilentWav(dir.filePath("01.wav"), 20));
        QVERIFY(writeSilentWav(dir.filePath("02.wav"), 20));

        Book book(dir.path());
        book.scanFiles();
        book.setProgress(1, 0);
        book.addBookmark("later chapter");
        book.setProgress(0, 5000);
        book.addBookmark("earlier position");
        book.setProgress(0, 1000);
        book.addBookmark("earliest position");

        QCOMPARE(book.bookmarks().size(), 3);
        QCOMPARE(book.bookmarks().at(0).label, QString("earliest position"));
        QCOMPARE(book.bookmarks().at(1).label, QString("earlier position"));
        QCOMPARE(book.bookmarks().at(2).label, QString("later chapter"));
    }

    void bookChapterStartTimes()
    {
        QTemporaryDir dir;
        QVERIFY(writeSilentWav(dir.filePath("01.wav"), 40));
        QVERIFY(writeSilentWav(dir.filePath("02.wav"), 60));

        Book book(dir.path());
        book.scanFiles();
        QCOMPARE(book.chapterCount(), 2);
        QCOMPARE(book.chapterDurationMs(0), qint64(40000));
        QCOMPARE(book.chapterDurationMs(1), qint64(60000));
        QCOMPARE(book.chapterStartMs(0), qint64(0));
        QCOMPARE(book.chapterStartMs(1), qint64(40000));
        QCOMPARE(book.chapterStartMs(2), qint64(100000));
    }

    void bookDetectsHourlyPartSplits()
    {
        QTemporaryDir root;
        const QString splitBookFolder = root.filePath("Hourly Book");
        for (int i = 1; i <= 2; ++i) {
            const QString chapterFolder = QDir(splitBookFolder).filePath(QString::number(i));
            QVERIFY(QDir().mkpath(chapterFolder));
            QVERIFY(writeSilentWav(QDir(chapterFolder).filePath("Hourly Book.wav"), 3600));
        }

        Book splitBook(splitBookFolder);
        splitBook.scanFiles();
        QCOMPARE(splitBook.chapterCount(), 2);
        QVERIFY(splitBook.usesPartNumbering());

        const QString namedBookFolder = root.filePath("Named Book");
        QVERIFY(QDir().mkpath(namedBookFolder));
        QVERIFY(writeSilentWav(QDir(namedBookFolder).filePath("The Beginning.wav"), 3600));
        QVERIFY(writeSilentWav(QDir(namedBookFolder).filePath("A New Journey.wav"), 3600));
        Book namedBook(namedBookFolder);
        namedBook.scanFiles();
        QVERIFY(!namedBook.usesPartNumbering());
    }

    void bookUsesEmbeddedChapterMetadata()
    {
        QTemporaryDir dir;
        const QString audioPath = dir.filePath("fallback-name.wav");
        QProcess ffmpeg;
        ffmpeg.start("ffmpeg", {
            "-y", "-v", "error", "-f", "lavfi", "-i", "anullsrc=r=8000:cl=mono",
            "-t", "1", "-metadata", "title=Chapter One", "-metadata", "album=The Book",
            "-metadata", "artist=Test Author", "-c:a", "pcm_u8", audioPath
        });
        QVERIFY2(ffmpeg.waitForFinished(30000), qPrintable(ffmpeg.errorString()));
        QCOMPARE(ffmpeg.exitStatus(), QProcess::NormalExit);
        QCOMPARE(ffmpeg.exitCode(), 0);

        Book book(dir.path());
        book.scanFiles();
        QCOMPARE(book.chapterTitle(0), QString("Chapter One"));
        QCOMPARE(book.title(), QString("The Book"));
        QCOMPARE(book.author(), QString("Test Author"));
    }

    void playerChapterChangeResetsPositionAndKeepsResume()
    {
        QTemporaryDir dir;
        QVERIFY(writeSilentWav(dir.filePath("01.wav"), 40));
        QVERIFY(writeSilentWav(dir.filePath("02.wav"), 60));

        Book book(dir.path());
        book.scanFiles();
        book.setProgress(0, 15000);
        book.setLastPlayed(1700000000000);

        Player player;
        player.loadBook(&book);
        QCOMPARE(book.lastPlayedMs(), qint64(1700000000000));
        QTRY_COMPARE(player.duration(), qint64(40000));
        QTRY_COMPARE(player.position(), qint64(15000));
        QCOMPARE(player.bookPosition(), qint64(15000));

        player.seekTo(30000);
        QTRY_COMPARE(player.position(), qint64(30000));
        player.goToChapter(1);
        QCOMPARE(player.currentChapter(), 1);
        QCOMPARE(player.position(), qint64(0));
        QCOMPARE(book.currentChapter(), 1);
        QCOMPARE(book.currentPositionMs(), qint64(0));
        QCOMPARE(player.bookPosition(), qint64(40000));
        QTRY_COMPARE(player.duration(), qint64(60000));
        QTRY_COMPARE(player.position(), qint64(0));

        const qint64 previousPlayTime = book.lastPlayedMs();
        player.play();
        QTRY_VERIFY(player.playing());
        QTRY_VERIFY(book.lastPlayedMs() > previousPlayTime);
        player.pause();
        QTRY_VERIFY(!player.playing());
        QVERIFY(book.lastPlayedMs() > previousPlayTime);
    }

    void librarySearchSortCountsAndHiddenPersistence()
    {
        QStandardPaths::setTestModeEnabled(true);
        QTemporaryDir root;
        QVERIFY(QDir().mkpath(root.filePath("Alpha")));
        QVERIFY(QDir().mkpath(root.filePath("Beta")));
        QVERIFY(writeSilentWav(root.filePath("Alpha/part.wav"), 1));
        QVERIFY(writeSilentWav(root.filePath("Beta/part.wav"), 2));

        Library library;
        library.setRootFolder(root.path());
        QCOMPARE(library.count(), 2);
        QCOMPARE(library.countForFilter("new"), 2);

        library.setSearch("Beta");
        QCOMPARE(library.count(), 1);
        QCOMPARE(library.bookAt(0)->title(), QString("Beta"));
        library.setSearch("");

        library.setSortOrder("length");
        QCOMPARE(library.bookAt(0)->title(), QString("Beta"));
        QVERIFY(library.hideBook(root.filePath("Beta")));
        QCOMPARE(library.count(), 1);
        QCOMPARE(library.hiddenBooks().size(), 1);

        Library restored;
        QCOMPARE(restored.rootFolder(), root.path());
        QCOMPARE(restored.count(), 1);
        QCOMPARE(restored.hiddenBooks().size(), 1);
        restored.setShowHidden(true);
        QCOMPARE(restored.count(), 2);
        restored.setShowHidden(false);
        QCOMPARE(restored.count(), 1);
        QVERIFY(restored.restoreBook(root.filePath("Beta")));
        QCOMPARE(restored.count(), 2);
    }

    void bookJsonRoundTrip()
    {
        QStandardPaths::setTestModeEnabled(true);
        QTemporaryDir dir;
        Book book(dir.path());
        book.setTitle("Test Book");
        book.setAuthor("Author");
        book.addBookmark("mark1");
        book.setLastPlayed(1700000000000);

        QJsonObject json = book.toJson();

        Book book2(dir.path());
        book2.fromJson(json);
        QCOMPARE(book2.title(), QString("Test Book"));
        QCOMPARE(book2.author(), QString("Author"));
        QCOMPARE(book2.bookmarks().size(), 1);
        QCOMPARE(book2.lastPlayedMs(), qint64(1700000000000));

        json.remove("lastPlayedMs");
        Book oldStateBook(dir.path());
        oldStateBook.fromJson(json);
        QCOMPARE(oldStateBook.lastPlayedMs(), qint64(0));

        book.saveState();
        Book persistedBook(dir.path());
        persistedBook.loadState();
        QCOMPARE(persistedBook.lastPlayedMs(), qint64(1700000000000));
    }

    void formatDuration()
    {
        Backend backend;
        QCOMPARE(backend.formatDuration(0), QString("0:00"));
        QCOMPARE(backend.formatDuration(61000), QString("1:01"));
        QCOMPARE(backend.formatDuration(3661000), QString("1:01:01"));
    }

    void formatSpeed()
    {
        Backend backend;
        QCOMPARE(backend.formatSpeed(1.0), QString("1.0x"));
        QCOMPARE(backend.formatSpeed(1.5), QString("1.5x"));
        QCOMPARE(backend.formatSpeed(2.0), QString("2.0x"));
    }

    void qmlActionsAreInvokable()
    {
        Backend backend;
        QVERIFY(QMetaObject::invokeMethod(&backend, "setView", Q_ARG(QString, QString("chapters"))));
        QCOMPARE(backend.view(), QString("chapters"));

        QVERIFY(QMetaObject::invokeMethod(backend.library(), "setFilter",
                                          Q_ARG(QString, QString("finished"))));
        QCOMPARE(backend.library()->filter(), QString("finished"));

        QTemporaryDir dir;
        Book book(dir.path());
        QString title;
        qint64 duration = -1;
        QVERIFY(QMetaObject::invokeMethod(&book, "chapterTitle", Q_RETURN_ARG(QString, title), Q_ARG(int, 0)));
        QVERIFY(QMetaObject::invokeMethod(&book, "chapterDurationMs",
                                          Q_RETURN_ARG(qint64, duration), Q_ARG(int, 0)));
        QCOMPARE(title, QString());
        QCOMPARE(duration, qint64(0));
    }

    void bookmarkDialogSavesAndBookmarkCanBeRemoved()
    {
        QStandardPaths::setTestModeEnabled(true);
        QTemporaryDir root;
        QVERIFY(root.isValid());
        const QString bookFolder = root.filePath("Book");
        QVERIFY(QDir().mkpath(bookFolder));
        for (int i = 1; i <= 13; ++i) {
            const QString chapterFile = QDir(bookFolder).filePath(
                QString("Book %1.wav").arg(i, 2, 10, QLatin1Char('0')));
            QVERIFY(writeSilentWav(chapterFile, 3600));
        }

        Backend backend;
        backend.library()->setRootFolder(root.path());
        QCOMPARE(backend.library()->count(), 1);
        backend.openBook(0);
        QVERIFY(backend.currentBook()->usesPartNumbering());

        QQuickStyle::setStyle("Material");
        Theme theme;
        QVERIFY(theme.setThemeMode("light"));
        QQmlApplicationEngine engine;
        engine.addImageProvider("earworm-icons", new SvgIconProvider);
        engine.rootContext()->setContextProperty("backend", &backend);
        engine.rootContext()->setContextProperty("theme", &theme);
        engine.load(QUrl("qrc:/Main.qml"));
        QVERIFY2(!engine.rootObjects().isEmpty(), "The redesigned QML must load.");
        auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
        QVERIFY(window);
        window->show();
        QTRY_VERIFY(window->isVisible());
        QObject *rootObject = window;
        QObject *remainingFunction = rootObject;
        QVariant remaining;
        QVERIFY(QMetaObject::invokeMethod(remainingFunction, "remainingAtSpeed",
                                          Q_RETURN_ARG(QVariant, remaining),
                                          Q_ARG(QVariant, QVariant(100000)),
                                          Q_ARG(QVariant, QVariant(25000)),
                                          Q_ARG(QVariant, QVariant(2.0))));
        QCOMPARE(remaining.toLongLong(), qint64(37500));
        QCOMPARE(rootObject->property("chapterTimeMode").toString(), QString("length"));

        QObject *playButton = rootObject->findChild<QObject *>("playbackButton");
        QObject *speedButton = rootObject->findChild<QObject *>("speedButton");
        QObject *sleepButton = rootObject->findChild<QObject *>("sleepTimerActionButton");
        QVERIFY(playButton);
        QVERIFY(speedButton);
        QVERIFY(sleepButton);
        backend.setView("player");
        QObject *chapterSidebar = rootObject->findChild<QObject *>("playerChapterSidebar");
        QObject *toggleChapterSidebar = rootObject->findChild<QObject *>("toggleChapterSidebarButton");
        QVERIFY(chapterSidebar);
        QVERIFY(toggleChapterSidebar);
        QTRY_VERIFY(chapterSidebar->property("visible").toBool());
        QVERIFY(QMetaObject::invokeMethod(toggleChapterSidebar, "click"));
        QTRY_VERIFY(!chapterSidebar->property("visible").toBool());
        QVERIFY(QMetaObject::invokeMethod(toggleChapterSidebar, "click"));
        QTRY_VERIFY(chapterSidebar->property("visible").toBool());
        QTest::keyClick(window, Qt::Key_H);
        QTRY_VERIFY(!chapterSidebar->property("visible").toBool());
        QTest::keyClick(window, Qt::Key_H);
        QTRY_VERIFY(chapterSidebar->property("visible").toBool());
        QVERIFY(QMetaObject::invokeMethod(speedButton, "click"));
        QObject *speedPopover = rootObject->findChild<QObject *>("speedPopover");
        QVERIFY(speedPopover);
        QTRY_VERIFY(speedPopover->property("opened").toBool());
        QTest::keyClick(window, Qt::Key_Escape);
        QTRY_VERIFY(!speedPopover->property("opened").toBool());
        QVERIFY(QMetaObject::invokeMethod(sleepButton, "click"));
        QObject *sleepPopover = rootObject->findChild<QObject *>("sleepTimerPopover");
        QVERIFY(sleepPopover);
        QTRY_VERIFY(sleepPopover->property("opened").toBool());
        QTest::keyClick(window, Qt::Key_Escape);
        QTRY_VERIFY(!sleepPopover->property("opened").toBool());

        backend.setView("chapters");
        QObject *chapterLength = rootObject->findChild<QObject *>("chapterLengthButton");
        QObject *chapterPosition = rootObject->findChild<QObject *>("chapterPositionButton");
        QVERIFY(chapterLength);
        QVERIFY(chapterPosition);
        QVERIFY(QMetaObject::invokeMethod(chapterPosition, "click"));
        QTRY_COMPARE(rootObject->property("chapterTimeMode").toString(), QString("position"));
        QVERIFY(QMetaObject::invokeMethod(chapterLength, "click"));
        QTRY_COMPARE(rootObject->property("chapterTimeMode").toString(), QString("length"));

        QVERIFY(QMetaObject::invokeMethod(rootObject, "openBookmarkDialog"));
        QObject *bookmarkName = rootObject->findChild<QObject *>("bookmarkNameField");
        QVERIFY(bookmarkName);
        bookmarkName->setProperty("text", "A remembered moment");
        QVERIFY(QMetaObject::invokeMethod(rootObject, "saveBookmark"));
        QCOMPARE(backend.bookmarkModel()->count(), 1);
        QCOMPARE(backend.currentBook()->bookmarks().first().label,
                 QString("A remembered moment"));
        backend.setView("bookmarks");
        QObject *bookmarkList = rootObject->findChild<QObject *>("bookmarksListView");
        QVERIFY(bookmarkList);
        backend.setView("settings");
        QObject *settingsView = rootObject->findChild<QObject *>("settingsView");
        QVERIFY(settingsView);
        QVERIFY(settingsView->property("visible").toBool());
        QVERIFY(rootObject->findChild<QObject *>("coverArtFitButton"));
        QVERIFY(rootObject->findChild<QObject *>("showHiddenBooks"));

        const QString screenshotDirectory = qEnvironmentVariable("EARWORM_SCREENSHOT_DIR");
        if (!screenshotDirectory.isEmpty()) {
            QVERIFY(QDir().mkpath(screenshotDirectory));
            if (theme.omarchyAvailable())
                QVERIFY(theme.setFollowOmarchyAccent(false));
            QVERIFY(QMetaObject::invokeMethod(rootObject, "openSettings"));
            const QList<QPair<QString, QString>> appearanceCases{
                {QStringLiteral("light"), QStringLiteral("terracotta")},
                {QStringLiteral("dark"), QStringLiteral("ocean")},
                {QStringLiteral("system"), QStringLiteral("sage")},
                {QStringLiteral("dark"), QStringLiteral("plum")}
            };
            const QList<QPair<QString, QSize>> viewports{
                {QStringLiteral("wide"), QSize(1440, 900)},
                {QStringLiteral("360"), QSize(360, 800)}
            };
            for (const auto &appearance : appearanceCases) {
                QVERIFY(theme.setThemeMode(appearance.first));
                QVERIFY(theme.setAccentPreset(appearance.second));
                for (const auto &viewport : viewports) {
                    window->resize(viewport.second);
                    for (const QString &screen : {
                             QStringLiteral("library"), QStringLiteral("player"),
                             QStringLiteral("chapters"), QStringLiteral("bookmarks"),
                             QStringLiteral("settings")}) {
                        if (screen == "settings")
                            QVERIFY(QMetaObject::invokeMethod(rootObject, "openSettings"));
                        else
                            backend.setView(screen);
                        QTest::qWait(180);
                        const QImage screenshot = window->grabWindow();
                        QVERIFY(!screenshot.isNull());
                        const QString path = QDir(screenshotDirectory).filePath(
                            QString("%1-%2-%3-%4.png").arg(
                                screen, appearance.first, appearance.second, viewport.first));
                        QVERIFY2(screenshot.save(path), qPrintable(path));
                    }
                }
            }
            QVERIFY(theme.setThemeMode("light"));
            QVERIFY(theme.setAccentPreset("terracotta"));
            if (theme.omarchyAvailable())
                QVERIFY(theme.setFollowOmarchyAccent(true));
        }

        backend.setView("bookmarks");
        QTRY_VERIFY(rootObject->findChild<QObject *>("bookmarksListView"));
        QVERIFY(QMetaObject::invokeMethod(rootObject, "requestBookmarkRemoval",
                                          Q_ARG(QVariant, QVariant(0))));
        QObject *bookmarkUndoButton = rootObject->findChild<QObject *>("bookmarkUndoButton");
        QVERIFY(bookmarkUndoButton);
        QTRY_VERIFY(bookmarkUndoButton->property("visible").toBool());
        QCOMPARE(backend.bookmarkModel()->count(), 1);
        QVERIFY(QMetaObject::invokeMethod(bookmarkUndoButton, "click"));
        QCOMPARE(backend.bookmarkModel()->count(), 1);
    }

    void themeFallsBack()
    {
        QStandardPaths::setTestModeEnabled(true);
        QSettings settings(QStandardPaths::writableLocation(QStandardPaths::AppConfigLocation)
                              + "/appearance.ini", QSettings::IniFormat);
        settings.setValue("appearance/accentPreset", "terracotta");
        settings.setValue("appearance/followOmarchyAccent", false);
        settings.sync();
        QTemporaryDir dir;
        Theme theme(dir.path());
        QCOMPARE(theme.accent(), QString("#A6634E"));
        QCOMPARE(theme.accentForeground(), QString("#FFFFFF"));
    }

    void themeReadsAccent()
    {
        QStandardPaths::setTestModeEnabled(true);
        QSettings settings(QStandardPaths::writableLocation(QStandardPaths::AppConfigLocation)
                              + "/appearance.ini", QSettings::IniFormat);
        settings.setValue("appearance/followOmarchyAccent", true);
        settings.sync();
        QTemporaryDir dir;
        QDir(dir.path()).mkpath("theme");
        QFile colors(dir.path() + "/theme/colors.toml");
        QVERIFY(colors.open(QIODevice::WriteOnly));
        colors.write("accent = \"#112233\"\n");
        colors.close();

        Theme theme(dir.path());
        QCOMPARE(theme.accent(), QString("#112233"));
        QCOMPARE(theme.accentForeground(), QString("#FFFFFF"));
    }

    void appearancePreferencesPersistWithoutThemeSelection()
    {
        QStandardPaths::setTestModeEnabled(true);
        const QString settingsPath = QStandardPaths::writableLocation(QStandardPaths::AppConfigLocation)
            + "/appearance.ini";
        QVERIFY(QDir().mkpath(QFileInfo(settingsPath).absolutePath()));
        QSettings settings(settingsPath, QSettings::IniFormat);
        settings.setValue("appearance/palette", "brutalism");
        settings.setValue("appearance/themeMode", "light");
        settings.setValue("appearance/accentPreset", "terracotta");
        settings.setValue("appearance/coverArtMode", "fill");
        settings.setValue("appearance/chapterTimeMode", "length");
        settings.sync();
        QCOMPARE(settings.status(), QSettings::NoError);

        QTemporaryDir dir;
        Theme theme(dir.path());
        QCOMPARE(theme.themeMode(), QString("light"));
        QCOMPARE(theme.accentPreset(), QString("terracotta"));
        QCOMPARE(theme.background(), QString("#F5F3EE"));
        QCOMPARE(theme.foreground(), QString("#292A27"));
        QCOMPARE(theme.radius(), 12);
        QVERIFY(theme.light());
        QCOMPARE(settings.value("appearance/palette").toString(), QString("brutalism"));
        QVERIFY(theme.setCoverArtMode("fit"));
        QVERIFY(theme.setChapterTimeMode("position"));
        QVERIFY(!theme.setCoverArtMode("stretch"));
        QVERIFY(!theme.setChapterTimeMode("chapter"));

        Theme restored(dir.path());
        QCOMPARE(restored.coverArtMode(), QString("fit"));
        QCOMPARE(restored.chapterTimeMode(), QString("position"));
        QVERIFY(theme.setCoverArtMode("fill"));
        QVERIFY(theme.setChapterTimeMode("length"));
        settings.sync();
        QCOMPARE(settings.value("appearance/palette").toString(), QString("brutalism"));
    }

    void themeModeFollowsSystemAndPersists()
    {
        QStandardPaths::setTestModeEnabled(true);
        QTemporaryDir dir;
        Theme theme(dir.path());
        QVERIFY(theme.setThemeMode("system"));
        theme.updateSystemDark(false);
        const QString lightBackground = theme.background();
        theme.updateSystemDark(true);
        QVERIFY(!theme.light());
        QVERIFY(theme.background() != lightBackground);
        QCOMPARE(theme.background(), QString("#171916"));
        QCOMPARE(theme.surface(), QString("#222521"));
        theme.updateSystemDark(false);
        QVERIFY(theme.light());
        QCOMPARE(theme.background(), QString("#F5F3EE"));
        QVERIFY(!theme.setThemeMode("automatic"));

        Theme restored(dir.path());
        QCOMPARE(restored.themeMode(), QString("system"));
    }

    void accentPresetsStayReadableAndPersist()
    {
        QStandardPaths::setTestModeEnabled(true);
        QTemporaryDir dir;
        Theme theme(dir.path());
        if (theme.omarchyAvailable())
            QVERIFY(theme.setFollowOmarchyAccent(false));
        const QStringList presets{"terracotta", "ocean", "sage", "plum"};
        for (const QString &preset : presets) {
            QVERIFY(theme.setAccentPreset(preset));
            const QColor accent(theme.accent());
            const QColor foreground(theme.accentForeground());
            auto luminance = [](const QColor &color) {
                auto linear = [](double value) {
                    return value <= .04045 ? value / 12.92
                        : std::pow((value + .055) / 1.055, 2.4);
                };
                return .2126 * linear(color.redF()) + .7152 * linear(color.greenF())
                     + .0722 * linear(color.blueF());
            };
            const double high = qMax(luminance(accent), luminance(foreground));
            const double low = qMin(luminance(accent), luminance(foreground));
            QVERIFY((high + .05) / (low + .05) >= 4.5);
        }
        QVERIFY(!theme.setAccentPreset("ultraviolet"));
        Theme restored(dir.path());
        QCOMPARE(restored.accentPreset(), QString("plum"));
        QCOMPARE(restored.accent(), QString("#76518F"));
    }

    void omarchyFollowingIsPlatformGated()
    {
        QStandardPaths::setTestModeEnabled(true);
        QTemporaryDir dir;
        Theme theme(dir.path());
#ifdef Q_OS_LINUX
        QVERIFY(theme.omarchyAvailable());
        QVERIFY(theme.setFollowOmarchyAccent(false));
        QVERIFY(!theme.followOmarchyAccent());
        QVERIFY(theme.setFollowOmarchyAccent(true));
        QVERIFY(theme.followOmarchyAccent());
        Theme restored(dir.path());
        QVERIFY(restored.followOmarchyAccent());
#else
        QVERIFY(!theme.omarchyAvailable());
        QVERIFY(!theme.followOmarchyAccent());
        QVERIFY(!theme.setFollowOmarchyAccent(true));
#endif
    }

    void bundledIconsRenderWithAccessibleTint()
    {
        SvgIconProvider provider;
        QSize renderedSize;
        const QImage image = provider.requestImage(
            "play?color=%23A6634E", &renderedSize, QSize(24, 24));
        QVERIFY(!image.isNull());
        QCOMPARE(renderedSize, QSize(24, 24));

        int visiblePixels = 0;
        for (int y = 0; y < image.height(); ++y) {
            for (int x = 0; x < image.width(); ++x) {
                const QColor pixel = image.pixelColor(x, y);
                if (pixel.alpha() < 32)
                    continue;
                ++visiblePixels;
                QVERIFY(pixel.red() > pixel.blue());
                QVERIFY(pixel.green() > pixel.blue());
            }
        }
        QVERIFY(visiblePixels > 0);
        QVERIFY(provider.requestImage("missing?color=%23A6634E", nullptr, {}).isNull());
    }

    void themeFollowsHyprlandRounding()
    {
        QTemporaryDir dir;
        const QString response = dir.filePath("response.json"), command = dir.filePath("hyprctl");
        auto write = [](const QString &path, const QByteArray &data) {
            QFile file(path);
            return file.open(QIODevice::WriteOnly) && file.write(data) == data.size();
        };
        QVERIFY(write(command, "#!/bin/sh\ncat '" + response.toUtf8() + "'\n"));
        QVERIFY(QFile::setPermissions(command, QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner));
        QVERIFY(write(response, "{\"int\":0}"));

        Theme theme(dir.path(), nullptr, command);
        QTRY_COMPARE(theme.radius(), 6);
        QVERIFY(write(response, "{\"int\":18}"));
        QTRY_COMPARE(theme.radius(), 18);
    }

    void translatorFallsBackToEnglish()
    {
        QTemporaryDir dir;
        Translator translator(dir.path() + "/language", dir.path());
        QCOMPARE(translator.language(), QString("en"));
        QVERIFY(translator.translate("Main", "Save").isNull());
    }

    void translatorFollowsTheLanguageFile()
    {
        QTemporaryDir dir;
        write(dir.path() + "/language", "pt-BR\n");
        write(dir.path() + "/pt.json", R"({"Save": "Guardar", "Open": "Abrir"})");
        write(dir.path() + "/pt-BR.json", R"({"Save": "Salvar"})");

        Translator translator(dir.path() + "/language", dir.path());
        QCOMPARE(translator.language(), QString("pt-BR"));
        QCOMPARE(translator.translate("Main", "Save"), QString("Salvar"));
        QCOMPARE(translator.translate("Main", "Open"), QString("Abrir"));
        QVERIFY(translator.translate("Main", "Quit").isNull());
    }

    void translatorPicksPluralForms()
    {
        QTemporaryDir dir;
        write(dir.path() + "/language", "ru\n");
        write(dir.path() + "/en.json", R"({"%n clips": {"one": "%n clip", "other": "%n clips"}})");
        write(dir.path() + "/ru.json", R"({"%n clips": {"one": "%n клип", "few": "%n клипа", "many": "%n клипов", "other": "%n клипа"}})");

        Translator translator(dir.path() + "/language", dir.path());
        QCOMPARE(translator.translate("Main", "%n clips", nullptr, 21), QString("%n клип"));
        QCOMPARE(translator.translate("Main", "%n clips", nullptr, 22), QString("%n клипа"));
        QCOMPARE(translator.translate("Main", "%n clips", nullptr, 25), QString("%n клипов"));
        QCOMPARE(Translator::pluralCategory("ar", 11), QString("many"));
        QCOMPARE(Translator::pluralCategory("ja", 1), QString("other"));
    }

private:
    static void write(const QString &path, const QByteArray &contents)
    {
        QFile file(path);
        QVERIFY(file.open(QIODevice::WriteOnly));
        file.write(contents);
    }
};

QTEST_MAIN(EarwormTests)
#include "earworm_tests.moc"
