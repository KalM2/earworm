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
        QQmlApplicationEngine engine;
        engine.rootContext()->setContextProperty("backend", &backend);
        engine.rootContext()->setContextProperty("theme", &theme);
        engine.load(QUrl("qrc:/Main.qml"));
        QVERIFY(!engine.rootObjects().isEmpty());
        QObject *rootObject = engine.rootObjects().first();
        auto *window = qobject_cast<QQuickWindow *>(rootObject);
        QVERIFY(window);
        window->show();
        QTRY_VERIFY(window->isVisible());
        const auto textIsCentered = [](QObject *text) {
            return text
                && text->property("horizontalAlignment").toInt() == int(Qt::AlignHCenter)
                && text->property("verticalAlignment").toInt() == int(Qt::AlignVCenter);
        };
        const auto accessibleName = [](QObject *item) {
            QAccessibleInterface *interface = QAccessible::queryAccessibleInterface(item);
            return interface ? interface->text(QAccessible::Name) : QString();
        };
        QCOMPARE(rootObject->property("reducedMotion").toBool(),
                 QGuiApplication::styleHints()->accessibility()->motionPreference()
                     == Qt::MotionPreference::ReducedMotion);
        const QObjectList buttonTextItems = rootObject->findChildren<QObject *>("buttonText");
        for (QObject *textItem : buttonTextItems)
            QVERIFY(textIsCentered(textItem));
        const QObjectList actionTextItems = rootObject->findChildren<QObject *>("actionButtonText");
        for (QObject *textItem : actionTextItems)
            QVERIFY(textIsCentered(textItem));

        QObject *buttonGalleryPage = rootObject->findChild<QObject *>("buttonGalleryPage");
        QObject *buttonGalleryGrid = rootObject->findChild<QObject *>("buttonGalleryGrid");
        QVERIFY(buttonGalleryPage);
        QVERIFY(buttonGalleryGrid);
        QTest::keyClick(window, Qt::Key_F12, Qt::ControlModifier | Qt::ShiftModifier);
        QTRY_VERIFY(buttonGalleryPage->property("visible").toBool());
        QCOMPARE(buttonGalleryGrid->property("count").toInt(), 15);
        QTest::keyClick(window, Qt::Key_Escape);
        QTRY_VERIFY(!buttonGalleryPage->property("visible").toBool());

        backend.setView("library");
        QObject *openFolderButton = rootObject->findChild<QObject *>("openFolderButton");
        QObject *emptyLibraryAction = rootObject->findChild<QObject *>("emptyLibraryAction");
        QVERIFY(openFolderButton);
        QVERIFY(emptyLibraryAction);
        QTRY_VERIFY(openFolderButton->property("visible").toBool());
        QTRY_VERIFY(!emptyLibraryAction->property("visible").toBool());

        backend.setView("chapters");
        QObject *chapterLengthButton = rootObject->findChild<QObject *>("chapterLengthButton");
        QObject *chapterPositionButton = rootObject->findChild<QObject *>("chapterPositionButton");
        QVERIFY(chapterLengthButton);
        QVERIFY(chapterPositionButton);
        QCOMPARE(rootObject->property("chapterTimeMode").toString(), QString("length"));
        QVERIFY(QMetaObject::invokeMethod(chapterPositionButton, "click"));
        QTRY_COMPARE(rootObject->property("chapterTimeMode").toString(), QString("position"));
        QVERIFY(QMetaObject::invokeMethod(chapterLengthButton, "click"));
        QTRY_COMPARE(rootObject->property("chapterTimeMode").toString(), QString("length"));

        QVariant remaining;
        QVERIFY(QMetaObject::invokeMethod(rootObject, "remainingAtSpeed",
                                          Q_RETURN_ARG(QVariant, remaining),
                                          Q_ARG(QVariant, QVariant(100000)),
                                          Q_ARG(QVariant, QVariant(25000)),
                                          Q_ARG(QVariant, QVariant(2.0))));
        QCOMPARE(remaining.toLongLong(), qint64(37500));

        window->resize(400, 360);
        QTRY_VERIFY(rootObject->property("compactLayout").toBool());
        QTRY_VERIFY(rootObject->property("narrowLayout").toBool());
        QTRY_VERIFY(rootObject->property("stackedLayout").toBool());
        backend.setView("library");
        QObject *libraryHeader = rootObject->findChild<QObject *>("libraryHeader");
        QVERIFY(libraryHeader);
        QTRY_VERIFY(libraryHeader->property("height").toReal() > 45);
        window->resize(360, 600);
        QObject *compactSearch = rootObject->findChild<QObject *>("compactLibrarySearch");
        QObject *compactSort = rootObject->findChild<QObject *>("compactLibrarySort");
        QObject *librarySettings = rootObject->findChild<QObject *>("librarySettingsButton");
        QObject *allFilter = nullptr;
        QObject *allFilterLabel = nullptr;
        QVERIFY(compactSearch);
        QVERIFY(compactSort);
        QVERIFY(librarySettings);
        QTRY_VERIFY(compactSearch->property("visible").toBool());
        QTRY_VERIFY(compactSort->property("visible").toBool());
        QObject *bookGrid = rootObject->findChild<QObject *>("bookGrid");
        QObject *filtersRow = rootObject->findChild<QObject *>("libraryFilters");
        QObject *libraryView = rootObject->findChild<QObject *>("libraryView");
        QVERIFY(bookGrid);
        QVERIFY(filtersRow);
        QVERIFY(libraryView);
        QQuickItem *filterTabs = findVisualItem(qobject_cast<QQuickItem *>(filtersRow),
                                                "libraryFilterTabs");
        QVERIFY(filterTabs);
        for (const char *filterName : {"libraryFilter_all", "libraryFilter_new",
                                       "libraryFilter_started", "libraryFilter_finished"}) {
            QQuickItem *filter = findVisualItem(filterTabs, filterName);
            QVERIFY(filter);
            QTRY_VERIFY(filter->x() + filter->width() <= filterTabs->width() + 1);
        }
        QTRY_VERIFY(compactSort->property("x").toReal() + compactSort->property("width").toReal()
                    <= libraryView->property("width").toReal() + 1);
        QTRY_VERIFY((allFilter = findVisualItem(qobject_cast<QQuickItem *>(filtersRow),
                                                "libraryFilter_all")));
        QTRY_VERIFY((allFilterLabel = findVisualItem(qobject_cast<QQuickItem *>(filtersRow),
                                                     "libraryFilterLabel_all")));
        QTRY_COMPARE(qRound(librarySettings->property("width").toReal()), 48);
        QTRY_COMPARE(qRound(librarySettings->property("height").toReal()), 48);
        QTRY_VERIFY(allFilter->property("height").toReal() >= 44);
        QVERIFY(textIsCentered(allFilterLabel));
        QVERIFY(textIsCentered(compactSort->findChild<QObject *>("comboText")));
        QObject *compactSortIndicator = compactSort->findChild<QObject *>("comboIndicator");
        QVERIFY(compactSortIndicator);
        QVERIFY(qAbs(compactSortIndicator->property("x").toReal()
                     + compactSortIndicator->property("width").toReal() / 2
                     - compactSort->property("width").toReal() + 12) < 1);
        QObject *compactSortIcon = compactSortIndicator->findChild<QObject *>("playerControlIcon");
        QVERIFY(compactSortIcon);
        QCOMPARE(compactSortIcon->property("iconType").toString(), QString("chevronDown"));
        QObject *compactSortImage = compactSortIcon->findChild<QObject *>("playerControlIconImage");
        QVERIFY(compactSortImage);
        QTRY_COMPARE(compactSortImage->property("status").toInt(), 1);
        QCOMPARE(accessibleName(compactSort), QString("Sort audiobooks"));
        QObject *sortPopup = compactSort->property("popup").value<QObject *>();
        QVERIFY(sortPopup);
        QVERIFY(QMetaObject::invokeMethod(sortPopup, "open"));
        QTRY_VERIFY(sortPopup->property("visible").toBool());
        auto *sortPopupContent = sortPopup->property("contentItem").value<QQuickItem *>();
        QVERIFY(sortPopupContent);
        QObject *sortOptionText = findVisualItem(sortPopupContent, "sortOptionText");
        QVERIFY(sortOptionText);
        QVERIFY(textIsCentered(sortOptionText));
        QQuickItem *titleOption = findVisualItem(sortPopupContent, "sortOptionDelegate_1");
        QVERIFY(titleOption);
        QVERIFY(QMetaObject::invokeMethod(titleOption, "click"));
        QTRY_COMPARE(backend.library()->sortOrder(), QString("title"));
        QTRY_COMPARE(compactSort->property("currentIndex").toInt(), 1);
        QTRY_VERIFY(!sortPopup->property("visible").toBool());
        QVERIFY(QMetaObject::invokeMethod(sortPopup, "open"));
        QTRY_VERIFY(sortPopup->property("visible").toBool());
        sortPopupContent = sortPopup->property("contentItem").value<QQuickItem *>();
        QQuickItem *recentOption = findVisualItem(sortPopupContent, "sortOptionDelegate_0");
        QVERIFY(recentOption);
        QVERIFY(QMetaObject::invokeMethod(recentOption, "click"));
        QTRY_COMPARE(backend.library()->sortOrder(), QString("recently-played"));
        QTRY_COMPARE(compactSort->property("currentIndex").toInt(), 0);
        QCOMPARE(accessibleName(librarySettings), QString("Settings"));
        QTRY_VERIFY(openFolderButton->property("x").toReal() + openFolderButton->property("width").toReal()
                    <= libraryHeader->property("width").toReal() + 1);
        QTRY_VERIFY(librarySettings->property("x").toReal() + librarySettings->property("width").toReal()
                    <= libraryHeader->property("width").toReal() + 1);
        QTRY_VERIFY(bookGrid->property("cellWidth").toReal() >= 200);
        window->resize(400, 360);
        backend.setView("player");
        QObject *coverSlot = rootObject->findChild<QObject *>("playerCoverSlot");
        QObject *playerScrollView = rootObject->findChild<QObject *>("playerScrollView");
        QObject *playerView = rootObject->findChild<QObject *>("playerView");
        QObject *playerControlsStack = rootObject->findChild<QObject *>("playerControlsStack");
        QObject *playerHeader = rootObject->findChild<QObject *>("playerHeader");
        QObject *libraryBackButton = rootObject->findChild<QObject *>("libraryBackButton");
        QObject *bookmarksListButton = rootObject->findChild<QObject *>("bookmarksListButton");
        QObject *settingsButton = rootObject->findChild<QObject *>("settingsButton");
        QObject *coverInfo = rootObject->findChild<QObject *>("playerCoverInfo");
        QObject *bookInfo = rootObject->findChild<QObject *>("playerBookInfo");
        QObject *chapterPositionLabel = rootObject->findChild<QObject *>("chapterPositionLabel");
        QObject *currentChapterTitle = rootObject->findChild<QObject *>("currentChapterTitle");
        QObject *seekArea = rootObject->findChild<QObject *>("playerSeekArea");
        QObject *playerControls = rootObject->findChild<QObject *>("playerControls");
        QObject *actionBar = rootObject->findChild<QObject *>("playerActionBar");
        QObject *playbackButton = rootObject->findChild<QObject *>("playbackButton");
        QObject *speedButton = rootObject->findChild<QObject *>("speedButton");
        QObject *sleepTimerButton = rootObject->findChild<QObject *>("sleepTimerActionButton");
        QObject *speedPopover = rootObject->findChild<QObject *>("speedPopover");
        QObject *sleepTimerPopover = rootObject->findChild<QObject *>("sleepTimerPopover");
        QVERIFY(coverSlot);
        QVERIFY(playerScrollView);
        QVERIFY(playerView);
        QVERIFY(playerControlsStack);
        QVERIFY(playerHeader);
        QVERIFY(libraryBackButton);
        QVERIFY(bookmarksListButton);
        QVERIFY(settingsButton);
        QVERIFY(coverInfo);
        QVERIFY(bookInfo);
        QVERIFY(chapterPositionLabel);
        QVERIFY(currentChapterTitle);
        QTRY_COMPARE(chapterPositionLabel->property("text").toString(),
                     QString("Part 1 of 13"));
        QTRY_VERIFY(!currentChapterTitle->property("visible").toBool());
        QVERIFY(seekArea);
        QVERIFY(playerControls);
        QVERIFY(actionBar);
        QVERIFY(playbackButton);
        QVERIFY(speedButton);
        QVERIFY(sleepTimerButton);
        QVERIFY(speedPopover);
        QVERIFY(sleepTimerPopover);
        const char *controlNames[] = {
            "rewindButton", "rewind10Button", "playbackButton",
            "forward10Button", "forwardButton"
        };
        for (const char *controlName : controlNames) {
            QObject *control = rootObject->findChild<QObject *>(controlName);
            QVERIFY(control);
            if (QByteArray(controlName) == "playbackButton") {
                QTRY_COMPARE(qRound(control->property("width").toReal()), 76);
                QTRY_COMPARE(qRound(control->property("height").toReal()), 76);
            } else {
                QTRY_COMPARE(qRound(control->property("width").toReal()), 48);
                QTRY_COMPARE(qRound(control->property("height").toReal()), 48);
            }
        }
        QTRY_VERIFY(playbackButton->property("hardShadow").toBool());
        QTRY_VERIFY(playbackButton->property("compactHardShadow").toBool());
        QTRY_VERIFY(playbackButton->property("strongBorder").toBool());
        QObject *playIcon = playbackButton->findChild<QObject *>("playerControlIcon");
        QVERIFY(playIcon);
        QObject *playIconImage = playIcon->findChild<QObject *>("playerControlIconImage");
        QVERIFY(playIconImage);
        QTRY_COMPARE(playIconImage->property("status").toInt(), 1);
        const QString svgSource = playIconImage->property("source").toString();
        QVERIFY(svgSource.startsWith("data:image/svg+xml,"));
        const QString svgMarkup = QUrl::fromPercentEncoding(svgSource.mid(19).toUtf8());
        QVERIFY(svgMarkup.contains("<svg"));
        const qsizetype strokeStart = svgMarkup.indexOf("stroke=\"") + 8;
        const qsizetype strokeEnd = svgMarkup.indexOf('"', strokeStart);
        QVERIFY(strokeStart >= 8 && strokeEnd > strokeStart);
        QCOMPARE(QColor(svgMarkup.mid(strokeStart, strokeEnd - strokeStart)),
                 QColor(theme.accentForeground()));
        const qreal iconCenterX = playIconImage->property("x").toReal()
                + playIconImage->property("width").toReal() / 2;
        const qreal expectedCenterX = playIcon->property("width").toReal() / 2
                + playIcon->property("iconSize").toReal() * 0.08;
        QVERIFY(qAbs(iconCenterX - expectedCenterX) < 1);
        const qreal iconCenterY = playIconImage->property("y").toReal()
                + playIconImage->property("height").toReal() / 2;
        QVERIFY(qAbs(iconCenterY - playIcon->property("height").toReal() / 2) < 1);
        QObject *actionRow = speedButton->findChild<QObject *>("actionButtonContentRow");
        QVERIFY(actionRow);
        QTRY_VERIFY(qAbs(actionRow->property("x").toReal()
                    + actionRow->property("width").toReal() / 2
                    - actionRow->parent()->property("width").toReal() / 2) < 1);
        const char *minimalControls[] = {
            "rewindButton", "rewind10Button", "forward10Button", "forwardButton"
        };
        for (const char *controlName : minimalControls) {
            QObject *control = rootObject->findChild<QObject *>(controlName);
            QVERIFY(control);
            QCOMPARE(control->property("hardShadow").toBool(), false);
            QCOMPARE(control->property("buttonVariant").toString(), QString("square"));
        }
        QCOMPARE(speedButton->property("hardShadow").toBool(), false);
        QCOMPARE(sleepTimerButton->property("hardShadow").toBool(), false);
        QCOMPARE(libraryBackButton->property("hardShadow").toBool(), false);
        QCOMPARE(bookmarksListButton->property("hardShadow").toBool(), false);
        QCOMPARE(settingsButton->property("hardShadow").toBool(), false);

        QVERIFY(QMetaObject::invokeMethod(speedButton, "click"));
        QTRY_VERIFY(speedPopover->property("opened").toBool());
        QObject *speedDown = rootObject->findChild<QObject *>("speedDownFineButton");
        QObject *speedUp = rootObject->findChild<QObject *>("speedUpFineButton");
        QVERIFY(speedDown);
        QVERIFY(speedUp);
        for (QObject *button : {speedDown, speedUp}) {
            QVERIFY(button->property("width").toReal() >= 76);
            QVERIFY(button->property("height").toReal() >= 44);
            QVERIFY(textIsCentered(button->findChild<QObject *>("actionButtonText")));
            QObject *buttonIcon = button->findChild<QObject *>("actionButtonIcon");
            QVERIFY(buttonIcon);
            QObject *buttonImage = buttonIcon->findChild<QObject *>("playerControlIconImage");
            QVERIFY(buttonImage);
            QTRY_COMPARE(buttonImage->property("status").toInt(), 1);
        }
        QTest::keyClick(window, Qt::Key_Escape);
        QTRY_VERIFY(!speedPopover->property("opened").toBool());
        QVERIFY(QMetaObject::invokeMethod(sleepTimerButton, "click"));
        QTRY_VERIFY(sleepTimerPopover->property("opened").toBool());
        QVERIFY(!backend.sleepTimer()->active());
        QTest::keyClick(window, Qt::Key_Escape);
        QTRY_VERIFY(!sleepTimerPopover->property("opened").toBool());
        QVERIFY(!backend.sleepTimer()->active());

        QTRY_VERIFY(playerScrollView->property("contentHeight").toReal()
                    > playerScrollView->property("availableHeight").toReal());
        auto bottom = [](QObject *item) {
            return item->property("y").toReal() + item->property("height").toReal();
        };
        QTRY_VERIFY(bottom(coverSlot) <= bookInfo->property("y").toReal() + 1);
        QTRY_VERIFY(bookInfo->property("y").toReal() >= -1);
        QTRY_VERIFY(bottom(bookInfo) <= coverInfo->property("height").toReal() + 1);
        QTRY_VERIFY(bottom(playerControlsStack) <= bookInfo->property("height").toReal() + 1);
        QTRY_VERIFY(bottom(seekArea) <= playerControls->property("y").toReal() + 1);
        QTRY_VERIFY(bottom(playerControls) <= actionBar->property("y").toReal() + 1);
        QTRY_VERIFY(bottom(actionBar) <= playerControlsStack->property("height").toReal() + 1);

        window->resize(960, 680);
        QTRY_VERIFY(!rootObject->property("compactLayout").toBool());
        QTRY_VERIFY(!rootObject->property("stackedLayout").toBool());
        QTRY_VERIFY(bookInfo->property("x").toReal() > coverSlot->property("x").toReal());
        QObject *pressTranslation = speedButton->findChild<QObject *>("pressTranslation");
        auto *speedQuickItem = qobject_cast<QQuickItem *>(speedButton);
        QVERIFY(pressTranslation);
        QVERIFY(speedQuickItem);
        speedButton->setProperty("reducedMotion", false);
        const QPoint pressPosition = speedQuickItem->mapToScene(
            QPointF(speedQuickItem->width() / 2, speedQuickItem->height() / 2)).toPoint();
        QTest::mousePress(window, Qt::LeftButton, Qt::NoModifier, pressPosition);
        QTRY_VERIFY(speedButton->property("down").toBool());
        QTRY_COMPARE(pressTranslation->property("x").toReal(), 2.0);
        speedButton->setProperty("reducedMotion", true);
        QTRY_COMPARE(pressTranslation->property("x").toReal(), 0.0);
        QTest::mouseRelease(window, Qt::LeftButton, Qt::NoModifier, pressPosition);
        speedButton->setProperty("reducedMotion", rootObject->property("reducedMotion"));
        QTRY_VERIFY(!speedButton->property("down").toBool());
        if (speedPopover->property("opened").toBool())
            QVERIFY(QMetaObject::invokeMethod(speedPopover, "close"));

        window->resize(1440, 900);
        QTRY_COMPARE(qRound(playerView->property("width").toReal()), 1100);
        window->resize(360, 600);
        QTRY_VERIFY(playerScrollView->property("contentWidth").toReal()
                    <= playerScrollView->property("availableWidth").toReal() + 1);
        QTRY_VERIFY(playerControls->property("x").toReal() >= -1);
        QTRY_VERIFY(playerControls->property("x").toReal()
                    + playerControls->property("width").toReal()
                    <= playerControls->parent()->property("width").toReal() + 1);
        const QVariantList palettes = theme.palettes();
        QCOMPARE(palettes.size(), 6);
        for (const QVariant &palette : palettes) {
            const QString paletteId = palette.toMap().value("id").toString();
            QVERIFY(theme.previewPalette(paletteId));
            QCOMPARE(theme.primaryShadowOffset(), theme.brutalist() ? 0 : 4);
            QCOMPARE(theme.primaryHoverShadowOffset(), theme.brutalist() ? 0 : 8);
            QTRY_COMPARE(playIcon->property("iconColor").value<QColor>(),
                         QColor(theme.accentForeground()));
            QTRY_COMPARE(qRound(playbackButton->property("width").toReal()), 76);
            for (QObject *textItem : buttonTextItems)
                QVERIFY(textIsCentered(textItem));
            for (QObject *textItem : actionTextItems)
                QVERIFY(textIsCentered(textItem));

            backend.setView("library");
            QTRY_VERIFY(librarySettings->property("visible").toBool());
            QTRY_COMPARE(qRound(librarySettings->property("width").toReal()), 48);
            QTRY_VERIFY(openFolderButton->property("height").toReal() >= 48);
            QVERIFY(textIsCentered(openFolderButton->findChild<QObject *>("buttonText")));
            QVERIFY(textIsCentered(allFilterLabel));
            QObject *settingsIcon = librarySettings->findChild<QObject *>("playerControlIcon");
            QVERIFY(settingsIcon);
            QCOMPARE(settingsIcon->property("iconColor").value<QColor>(), QColor(theme.foreground()));
            QObject *sortIcon = compactSort->findChild<QObject *>("playerControlIcon");
            QVERIFY(sortIcon);
            QCOMPARE(sortIcon->property("iconColor").value<QColor>(), QColor(theme.foreground()));
            QVERIFY(textIsCentered(compactSort->findChild<QObject *>("comboText")));

            backend.setView("player");
            QTRY_VERIFY(playerControls->property("visible").toBool());
            for (const char *name : {"rewindButton", "rewind10Button", "forward10Button",
                                     "forwardButton"}) {
                QObject *button = rootObject->findChild<QObject *>(name);
                QVERIFY(button);
                QCOMPARE(qRound(button->property("width").toReal()), 48);
                QCOMPARE(qRound(button->property("height").toReal()), 48);
            }
            for (const char *name : {"libraryBackButton", "bookmarksListButton",
                                     "settingsButton", "speedButton",
                                     "sleepTimerActionButton", "bookmarkActionButton",
                                     "chaptersActionButton"}) {
                QObject *button = rootObject->findChild<QObject *>(name);
                QVERIFY(button);
                QVERIFY(button->property("height").toReal() >= 44);
                QVERIFY(textIsCentered(button->findChild<QObject *>("actionButtonText")));
                QObject *actionIcon = button->findChild<QObject *>("actionButtonIcon");
                QVERIFY(actionIcon);
                QCOMPARE(actionIcon->property("iconColor").value<QColor>(),
                         QColor(theme.foreground()));
                QObject *row = button->findChild<QObject *>("actionButtonContentRow");
                QObject *actionLabel = button->findChild<QObject *>("actionButtonText");
                QVERIFY(row);
                QVERIFY(actionLabel);
                QTRY_VERIFY(qAbs(row->property("x").toReal()
                             + row->property("width").toReal() / 2
                             - row->parent()->property("width").toReal() / 2) < 1);
                QVERIFY(actionLabel->property("x").toReal()
                        >= actionIcon->property("x").toReal()
                           + actionIcon->property("width").toReal() + 7);
                QVERIFY(button->property("width").toReal()
                        >= row->property("implicitWidth").toReal() + 31);
            }
            QTRY_VERIFY(qAbs(actionRow->property("x").toReal()
                         + actionRow->property("width").toReal() / 2
                         - actionRow->parent()->property("width").toReal() / 2) < 1);
        }

        QObject *rewindButton = rootObject->findChild<QObject *>("rewindButton");
        QObject *forwardButton = rootObject->findChild<QObject *>("forwardButton");
        QVERIFY(rewindButton);
        QVERIFY(forwardButton);
        QObject *rewindImage = rewindButton->findChild<QObject *>("playerControlIconImage");
        QObject *forwardImage = forwardButton->findChild<QObject *>("playerControlIconImage");
        QVERIFY(rewindImage);
        QVERIFY(forwardImage);
        const QString rewindSvg = QUrl::fromPercentEncoding(
            rewindImage->property("source").toString().mid(19).toUtf8());
        const QString forwardSvg = QUrl::fromPercentEncoding(
            forwardImage->property("source").toString().mid(19).toUtf8());
        QVERIFY(rewindSvg.contains(">30</text>"));
        QVERIFY(forwardSvg.contains(">30</text>"));
        QObject *rewind10Image = rootObject->findChild<QObject *>("rewind10Button")
                                     ->findChild<QObject *>("playerControlIconImage");
        QObject *forward10Image = rootObject->findChild<QObject *>("forward10Button")
                                      ->findChild<QObject *>("playerControlIconImage");
        QVERIFY(rewind10Image);
        QVERIFY(forward10Image);
        const QString rewind10Svg = QUrl::fromPercentEncoding(
            rewind10Image->property("source").toString().mid(19).toUtf8());
        const QString forward10Svg = QUrl::fromPercentEncoding(
            forward10Image->property("source").toString().mid(19).toUtf8());
        QVERIFY(rewind10Svg.contains(">10</text>"));
        QVERIFY(forward10Svg.contains(">10</text>"));

        const QString screenshotDirectory = qEnvironmentVariable("EARWORM_SCREENSHOT_DIR");
        if (!screenshotDirectory.isEmpty()) {
            QVERIFY(QDir().mkpath(screenshotDirectory));
            QVERIFY(QMetaObject::invokeMethod(playerControlsStack, "closePopovers"));
            QTRY_VERIFY(!speedPopover->property("visible").toBool());
            QTRY_VERIFY(!sleepTimerPopover->property("visible").toBool());
            backend.player()->goToChapter(3);
            QTRY_COMPARE(chapterPositionLabel->property("text").toString(),
                         QString("Part 4 of 13"));
            QTRY_VERIFY(!currentChapterTitle->property("visible").toBool());
            backend.addBookmark("Screenshot note");
            const QList<QPair<QString, QSize>> viewports{
                {QStringLiteral("wide"), QSize(1440, 900)},
                {QStringLiteral("360"), QSize(360, 800)}
            };
            for (const QVariant &palette : theme.palettes()) {
                const QString paletteId = palette.toMap().value("id").toString();
                QVERIFY(theme.previewPalette(paletteId));
                for (const auto &viewport : viewports) {
                    window->resize(viewport.second);
                    for (const QString &screen : {
                             QStringLiteral("player"), QStringLiteral("library"),
                             QStringLiteral("chapters"), QStringLiteral("bookmarks"),
                             QStringLiteral("settings")}) {
                        if (screen == "settings") {
                            QVERIFY(QMetaObject::invokeMethod(rootObject, "openThemePicker"));
                        } else {
                            backend.setView(screen);
                        }
                        QTest::qWait(150);
                        if (screen == "bookmarks" || screen == "chapters") {
                            QObject *backButton = rootObject->findChild<QObject *>(
                                screen == "bookmarks" ? "bookmarksBackButton" : "chaptersBackButton");
                            QVERIFY(backButton);
                            QTRY_VERIFY(backButton->property("visible").toBool());
                            QVERIFY(backButton->property("width").toReal() >= 44);
                            QCOMPARE(accessibleName(backButton), QString("Back to Player"));
                            QObject *actionRow = backButton->findChild<QObject *>(
                                "actionButtonContentRow");
                            QObject *actionIcon = backButton->findChild<QObject *>("actionButtonIcon");
                            QObject *actionLabel = backButton->findChild<QObject *>("actionButtonText");
                            QVERIFY(actionRow);
                            QVERIFY(actionIcon);
                            QVERIFY(actionLabel);
                            QVERIFY(qAbs(actionRow->property("x").toReal()
                                         + actionRow->property("width").toReal() / 2
                                         - actionRow->parent()->property("width").toReal() / 2) < 1);
                            QVERIFY(actionLabel->property("x").toReal()
                                    >= actionIcon->property("x").toReal()
                                       + actionIcon->property("width").toReal() + 7);
                        }
                        const QImage screenshot = window->grabWindow();
                        QVERIFY(!screenshot.isNull());
                        const QString path = QDir(screenshotDirectory).filePath(
                            paletteId + "-" + screen + "-" + viewport.first + ".png");
                        QVERIFY2(screenshot.save(path), qPrintable(path));
                        if (screen == "settings")
                            QVERIFY(QMetaObject::invokeMethod(rootObject, "cancelThemeChoice"));
                    }
                }
            }
            backend.currentBook()->removeBookmark(0);
            backend.player()->goToChapter(0);
            QVERIFY(theme.previewPalette("neo-brutalism"));
            backend.setView("player");
            window->resize(360, 600);
        }

        QVERIFY(theme.previewPalette("neo-brutalism"));
        window->resize(800, 600);
        QTRY_VERIFY(rootObject->property("stackedLayout").toBool());
        QTRY_VERIFY(playerScrollView->property("contentWidth").toReal()
                    <= playerScrollView->property("availableWidth").toReal() + 1);
        window->resize(960, 680);
        window->resize(960, 1000);
        backend.setView("library");
        QTRY_VERIFY(bookGrid->property("height").toReal() > 300);
        QObject *wideSort = rootObject->findChild<QObject *>("librarySort");
        QVERIFY(wideSort);
        QTRY_VERIFY(wideSort->property("visible").toBool());
        QTRY_COMPARE(qRound(wideSort->property("height").toReal()), 44);
        QVERIFY(textIsCentered(wideSort->findChild<QObject *>("comboText")));
        QCOMPARE(accessibleName(wideSort), QString("Sort audiobooks"));
        QObject *wideSortIndicator = wideSort->findChild<QObject *>("comboIndicator");
        QVERIFY(wideSortIndicator);
        QObject *wideSortIcon = wideSortIndicator->findChild<QObject *>("playerControlIcon");
        QVERIFY(wideSortIcon);
        QCOMPARE(wideSortIcon->property("iconType").toString(), QString("chevronDown"));
        QQuickItem *bookActions = findVisualItem(qobject_cast<QQuickItem *>(bookGrid),
                                                 "bookActionsButton");
        QVERIFY(bookActions);
        QCOMPARE(qRound(bookActions->width()), 48);
        QCOMPARE(qRound(bookActions->height()), 48);
        QCOMPARE(accessibleName(bookActions), QString("Book actions"));
        QObject *bookActionIcon = bookActions->findChild<QObject *>("playerControlIcon");
        QVERIFY(bookActionIcon);
        QObject *bookActionImage = bookActionIcon->findChild<QObject *>("playerControlIconImage");
        QVERIFY(bookActionImage);
        QTRY_COMPARE(bookActionImage->property("status").toInt(), 1);
        backend.setView("player");
        window->resize(960, 680);

        QVERIFY(QMetaObject::invokeMethod(rootObject, "openBookmarkDialog"));
        QObject *nameField = rootObject->findChild<QObject *>("bookmarkNameField");
        QObject *bookmarkSave = rootObject->findChild<QObject *>("bookmarkSaveButton");
        QObject *bookmarkCancel = rootObject->findChild<QObject *>("bookmarkCancelButton");
        QVERIFY(nameField);
        QVERIFY(bookmarkSave);
        QVERIFY(bookmarkCancel);
        QTRY_VERIFY(bookmarkSave->property("height").toReal() >= 44);
        QTRY_VERIFY(bookmarkCancel->property("height").toReal() >= 44);
        QVERIFY(textIsCentered(bookmarkSave->findChild<QObject *>("buttonText")));
        QVERIFY(textIsCentered(bookmarkCancel->findChild<QObject *>("buttonText")));
        QTRY_VERIFY(nameField->property("activeFocus").toBool());
        QTest::keyClick(window, Qt::Key_S);
        QCOMPARE(nameField->property("text").toString(), QString("s"));
        nameField->setProperty("text", "Slow bookmark");
        QCOMPARE(nameField->property("text").toString(), QString("Slow bookmark"));
        QTest::keyClick(window, Qt::Key_Return);
        QTRY_COMPARE(backend.bookmarkModel()->count(), 1);
        QCOMPARE(backend.currentBook()->bookmarks().first().label, QString("Slow bookmark"));

        QVERIFY(QMetaObject::invokeMethod(rootObject, "openBookmarkDialog"));
        QVERIFY(QMetaObject::invokeMethod(bookmarkCancel, "click"));
        QObject *dialog = rootObject->findChild<QObject *>("bookmarkDialog");
        QVERIFY(dialog);
        QTRY_VERIFY(!dialog->property("visible").toBool());
        QCOMPARE(backend.bookmarkModel()->count(), 1);
        backend.setView("bookmarks");
        QQuickItem *bookmarksList = findVisualItem(window->contentItem(), "bookmarksListView");
        QVERIFY(bookmarksList);
        QQuickItem *removeBookmarkButton = nullptr;
        QTRY_VERIFY((removeBookmarkButton = findVisualItem(bookmarksList, "removeBookmarkButton")));
        QObject *bookmarkUndoButton = rootObject->findChild<QObject *>("bookmarkUndoButton");
        QObject *bookmarkDeleteTimer = rootObject->findChild<QObject *>("bookmarkDeleteTimer");
        QVERIFY(bookmarkUndoButton);
        QVERIFY(bookmarkDeleteTimer);
        bookmarkDeleteTimer->setProperty("interval", 6000);
        QVERIFY(QMetaObject::invokeMethod(removeBookmarkButton, "click"));
        QTRY_VERIFY(bookmarkUndoButton->property("visible").toBool());
        QCOMPARE(backend.bookmarkModel()->count(), 1);
        QVERIFY(QMetaObject::invokeMethod(bookmarkUndoButton, "click"));
        QTRY_VERIFY(!bookmarkUndoButton->property("visible").toBool());
        QCOMPARE(backend.bookmarkModel()->count(), 1);
        bookmarkDeleteTimer->setProperty("interval", 1);
        QVERIFY(QMetaObject::invokeMethod(removeBookmarkButton, "click"));
        QTRY_COMPARE(backend.bookmarkModel()->count(), 0);

        QTemporaryDir emptyLibrary;
        QVERIFY(emptyLibrary.isValid());
        backend.setView("library");
        backend.library()->setRootFolder(emptyLibrary.path());
        QTRY_COMPARE(backend.library()->count(), 0);
        QTRY_VERIFY(openFolderButton->property("visible").toBool());
        QTRY_VERIFY(emptyLibraryAction->property("visible").toBool());

        QVERIFY(QMetaObject::invokeMethod(rootObject, "openThemePicker"));
        QObject *themeDialog = rootObject->findChild<QObject *>("themePicker");
        QVERIFY(themeDialog);
        QTRY_VERIFY(themeDialog->property("visible").toBool());
        QObject *themeGrid = rootObject->findChild<QObject *>("themeGrid");
        QVERIFY(themeGrid);
        QCOMPARE(themeGrid->property("count").toInt(), 6);
        QObject *themeCancelButton = rootObject->findChild<QObject *>("themeCancelButton");
        QObject *themeApplyButton = rootObject->findChild<QObject *>("themeApplyButton");
        QVERIFY(themeCancelButton);
        QVERIFY(themeApplyButton);
        QVERIFY(textIsCentered(themeCancelButton->findChild<QObject *>("buttonText")));
        QVERIFY(textIsCentered(themeApplyButton->findChild<QObject *>("buttonText")));
        QTRY_VERIFY(themeCancelButton->property("height").toReal() >= 44);
        QTRY_VERIFY(themeApplyButton->property("height").toReal() >= 44);
        for (const QVariant &palette : theme.palettes()) {
            const QString paletteId = palette.toMap().value("id").toString();
            const QString paletteName = palette.toMap().value("name").toString();
            QQuickItem *paletteButton = findVisualItem(qobject_cast<QQuickItem *>(themeGrid),
                                                       "themePaletteButton_" + paletteId);
            QVERIFY(paletteButton);
            QVERIFY(paletteButton->width() >= 44);
            QVERIFY(paletteButton->height() >= 44);
            QCOMPARE(accessibleName(paletteButton), paletteName);
            QQuickItem *paletteContent = findVisualItem(paletteButton, "themePaletteContent");
            QQuickItem *paletteColumn = findVisualItem(paletteButton, "themePaletteContentColumn");
            QQuickItem *swatches = findVisualItem(paletteButton, "themePaletteSwatches");
            QObject *paletteLabel = findVisualItem(paletteButton, "themePaletteName");
            QVERIFY(paletteContent);
            QVERIFY(paletteColumn);
            QVERIFY(swatches);
            QVERIFY(paletteLabel);
            QVERIFY(qAbs(paletteColumn->x() + paletteColumn->width() / 2
                         - paletteContent->width() / 2) < 1);
            QVERIFY(qAbs(swatches->x() + swatches->width() / 2
                         - paletteColumn->width() / 2) < 1);
            QVERIFY(textIsCentered(paletteLabel));
            QVERIFY(QMetaObject::invokeMethod(paletteButton, "click"));
            QTRY_COMPARE(theme.paletteId(), paletteId);
            QTRY_COMPARE(playIcon->property("iconColor").value<QColor>(),
                         QColor(theme.accentForeground()));
        }
        QVERIFY(themeDialog->property("visible").toBool());
        QVERIFY(QMetaObject::invokeMethod(themeCancelButton, "click"));
        QCOMPARE(theme.paletteId(), QString("neo-brutalism"));
        QVERIFY(QMetaObject::invokeMethod(rootObject, "openThemePicker"));
        QQuickItem *brutalismButton = findVisualItem(qobject_cast<QQuickItem *>(themeGrid),
                                                     "themePaletteButton_brutalism");
        QVERIFY(brutalismButton);
        QVERIFY(QMetaObject::invokeMethod(brutalismButton, "click"));
        QVERIFY(QMetaObject::invokeMethod(themeApplyButton, "click"));
        QCOMPARE(theme.paletteId(), QString("brutalism"));
        QTRY_VERIFY(!themeDialog->property("visible").toBool());
        QVERIFY(theme.setPalette("neo-brutalism"));
    }

    void themeFallsBack()
    {
        QTemporaryDir dir;
        Theme theme(dir.path());
        QCOMPARE(theme.accent(), QString("#FFD60A"));
        QCOMPARE(theme.accentForeground(), QString("black"));
    }

    void themeReadsAccent()
    {
        QTemporaryDir dir;
        QDir(dir.path()).mkpath("theme");
        QFile colors(dir.path() + "/theme/colors.toml");
        QVERIFY(colors.open(QIODevice::WriteOnly));
        colors.write("accent = \"#112233\"\n");
        colors.close();

        Theme theme(dir.path());
        QCOMPARE(theme.accent(), QString("#112233"));
        QCOMPARE(theme.accentForeground(), QString("white"));
    }

    void themePaletteSelectionPersists()
    {
        QStandardPaths::setTestModeEnabled(true);
        const QString settingsPath = QStandardPaths::writableLocation(QStandardPaths::AppConfigLocation)
            + "/appearance.ini";
        QVERIFY(QDir().mkpath(QFileInfo(settingsPath).absolutePath()));
        QSettings settings(settingsPath, QSettings::IniFormat);
        settings.setValue("appearance/palette", "neo-brutalism");
        settings.setValue("appearance/coverArtMode", "fill");
        settings.setValue("appearance/chapterTimeMode", "length");
        settings.sync();
        QCOMPARE(settings.status(), QSettings::NoError);

        QTemporaryDir dir;
        Theme theme(dir.path());
        QCOMPARE(theme.paletteId(), QString("neo-brutalism"));
        QCOMPARE(theme.background(), QString("#f5efde"));
        QCOMPARE(theme.palettes().size(), 6);
        QCOMPARE(theme.palettes().at(0).toMap().value("id").toString(), QString("brutalism"));
        QCOMPARE(theme.palettes().at(1).toMap().value("id").toString(), QString("brutalism-dark"));
        QCOMPARE(theme.palettes().at(2).toMap().value("id").toString(), QString("neo-brutalism"));
        QVERIFY(theme.previewPalette("brutalism"));
        QCOMPARE(theme.background(), QString("#F4F0E6"));
        QCOMPARE(theme.radius(), 0);
        QCOMPARE(theme.shadowOffset(), 0);
        QCOMPARE(theme.borderWidth(), 2);
        QCOMPARE(theme.thinBorderWidth(), 2);
        QCOMPARE(theme.strongBorderWidth(), 2);
        QVERIFY(theme.brutalist());
        QVERIFY(theme.uppercaseLabels());
        QCOMPARE(settings.value("appearance/palette").toString(), QString("neo-brutalism"));
        QVERIFY(theme.previewPalette("brutalism-dark"));
        QCOMPARE(theme.background(), QString("#111111"));
        QCOMPARE(theme.foreground(), QString("#F4F0E6"));
        QCOMPARE(theme.interactionBackground(), QString("#F4F0E6"));
        QCOMPARE(theme.interactionForeground(), QString("#111111"));
        QVERIFY(theme.previewPalette("brutalism"));
        QVERIFY(theme.setPalette("brutalism"));
        QCOMPARE(theme.accent(), QString("#FFD400"));
        QCOMPARE(theme.accentForeground(), QString("black"));
        QVERIFY(theme.light());
        QVERIFY(!theme.setPalette("not-a-palette"));
        QVERIFY(theme.setCoverArtMode("fit"));
        QVERIFY(theme.setChapterTimeMode("position"));
        QVERIFY(!theme.setCoverArtMode("stretch"));
        QVERIFY(!theme.setChapterTimeMode("chapter"));

        Theme restored(dir.path());
        QCOMPARE(restored.paletteId(), QString("brutalism"));
        QCOMPARE(restored.paletteName(), QString("Brutalism"));
        QCOMPARE(restored.coverArtMode(), QString("fit"));
        QCOMPARE(restored.chapterTimeMode(), QString("position"));
        QVERIFY(theme.setCoverArtMode("fill"));
        QVERIFY(theme.setChapterTimeMode("length"));
        QVERIFY(theme.setPalette("neo-brutalism"));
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
        QCOMPARE(theme.radius(), 0);
        QVERIFY(write(response, "{\"int\":6}"));
        QTRY_COMPARE(theme.radius(), 6);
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
