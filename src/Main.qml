import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 1000
    height: 760
    minimumWidth: 360
    minimumHeight: 420
    visible: true
    title: qsTr("Earworm")
    color: theme.background

    readonly property bool narrowLayout: width < 600
    readonly property bool compactLayout: width < 760 || height < 620
    readonly property bool wideChapterSidebar: width >= 920 && height >= 560
    readonly property int pageMargin: narrowLayout ? theme.spaceLG + theme.spaceXS : theme.space2XL
    readonly property int coverSize: narrowLayout
        ? Math.max(180, Math.min(250, width - 76))
        : Math.min(compactLayout ? 250 : 320, Math.max(240, height * 0.43))
    readonly property string chapterTimeMode: theme.chapterTimeMode
    property bool helpVisible: false
    property bool bookmarkVisible: false
    property bool settingsSaveError: false
    property bool errorVisible: false
    property bool chapterSidebarExpanded: true
    property string settingsReturnView: "library"
    property string lastHiddenFolder: ""
    property string lastHiddenTitle: ""
    property int pendingBookmarkIndex: -1
    property var pendingBookmarkBook: null

    Material.theme: theme.light ? Material.Light : Material.Dark
    Material.primary: theme.accent
    Material.accent: theme.accent
    Material.background: theme.background
    Material.foreground: theme.foreground
    Material.roundedScale: theme.radius

    function formatShortDuration(milliseconds) {
        const totalMinutes = Math.max(0, Math.round(milliseconds / 60000))
        const hours = Math.floor(totalMinutes / 60)
        const minutes = totalMinutes % 60
        return hours > 0 ? qsTr("%1h %2m").arg(hours).arg(minutes)
                         : qsTr("%1m").arg(minutes)
    }

    function remainingAtSpeed(totalMs, positionMs, speed) {
        return Math.ceil(Math.max(0, totalMs - positionMs) / Math.max(0.01, speed))
    }

    function coverVariant(title) {
        let hash = 0
        for (let i = 0; i < title.length; ++i)
            hash = (hash * 31 + title.charCodeAt(i)) | 0
        return Math.abs(hash) % 2 === 0
                ? Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, 0.14)
                : theme.border
    }

    function openSettings() {
        helpVisible = false
        bookmarkVisible = false
        audiobookControls.closePopovers()
        settingsSaveError = false
        settingsReturnView = backend.view === "settings" ? settingsReturnView : backend.view
        backend.setView("settings")
    }

    function closeSettings() {
        backend.setView(settingsReturnView === "settings" ? "library" : settingsReturnView)
    }

    function saveCoverArtMode(mode) {
        settingsSaveError = !theme.setCoverArtMode(mode)
    }

    function saveChapterTimeMode(mode) {
        settingsSaveError = !theme.setChapterTimeMode(mode)
    }

    function saveThemeMode(mode) {
        settingsSaveError = !theme.setThemeMode(mode)
    }

    function saveAccentPreset(preset) {
        settingsSaveError = !theme.setAccentPreset(preset)
    }

    function saveFollowOmarchyAccent(enabled) {
        settingsSaveError = !theme.setFollowOmarchyAccent(enabled)
    }

    function openBookmarkDialog() {
        if (!backend.currentBook)
            return
        helpVisible = false
        audiobookControls.closePopovers()
        bookmarkNameField.text = ""
        bookmarkVisible = true
        Qt.callLater(function() {
            bookmarkNameField.forceActiveFocus()
            bookmarkNameField.selectAll()
        })
    }

    function saveBookmark() {
        backend.addBookmark(bookmarkNameField.text.trim())
        bookmarkVisible = false
    }

    function requestBookmarkRemoval(index) {
        if (pendingBookmarkIndex >= 0) {
            const previousIndex = pendingBookmarkIndex
            if (pendingBookmarkBook)
                pendingBookmarkBook.removeBookmark(previousIndex)
            if (previousIndex < index)
                index -= 1
        }
        pendingBookmarkBook = backend.currentBook
        pendingBookmarkIndex = index
        bookmarkDeleteTimer.restart()
    }

    function undoBookmarkRemoval() {
        bookmarkDeleteTimer.stop()
        pendingBookmarkIndex = -1
        pendingBookmarkBook = null
    }

    function commitBookmarkRemoval() {
        const book = pendingBookmarkBook
        const index = pendingBookmarkIndex
        pendingBookmarkIndex = -1
        pendingBookmarkBook = null
        if (book && index >= 0)
            book.removeBookmark(index)
    }

    function hideLibraryBook(folder, title) {
        if (!backend.library.hideBook(folder))
            return
        lastHiddenFolder = folder
        lastHiddenTitle = title
        hideUndoTimer.restart()
    }

    function undoHideBook() {
        if (lastHiddenFolder)
            backend.library.restoreBook(lastHiddenFolder)
        lastHiddenFolder = ""
        lastHiddenTitle = ""
        hideUndoTimer.stop()
    }

    Connections {
        target: backend
        function onErrorChanged() {
            if (backend.error === "") {
                win.errorVisible = false
                errorHideTimer.stop()
            } else {
                win.errorVisible = true
                errorHideTimer.restart()
            }
        }
    }

    Timer {
        id: errorHideTimer
        interval: 8000
        onTriggered: win.errorVisible = false
    }
    Timer {
        id: hideUndoTimer
        interval: 6000
        onTriggered: {
            win.lastHiddenFolder = ""
            win.lastHiddenTitle = ""
        }
    }
    Timer {
        id: bookmarkDeleteTimer
        objectName: "bookmarkDeleteTimer"
        interval: 6000
        onTriggered: win.commitBookmarkRemoval()
    }

    Shortcut { sequence: "?"; context: Qt.ApplicationShortcut; enabled: !win.bookmarkVisible; onActivated: win.helpVisible = !win.helpVisible }
    Shortcut { sequence: "Q"; context: Qt.ApplicationShortcut; enabled: !win.bookmarkVisible; onActivated: Qt.quit() }
    Shortcut { sequence: "Space"; context: Qt.ApplicationShortcut; enabled: !win.bookmarkVisible; onActivated: backend.player.togglePlayPause() }
    Shortcut { sequence: "Right"; context: Qt.ApplicationShortcut; enabled: !win.bookmarkVisible; onActivated: backend.player.skipForward(30) }
    Shortcut { sequence: "Left"; context: Qt.ApplicationShortcut; enabled: !win.bookmarkVisible; onActivated: backend.player.skipBackward(10) }
    Shortcut { sequence: "N"; context: Qt.ApplicationShortcut; enabled: !win.bookmarkVisible; onActivated: backend.player.nextChapter() }
    Shortcut { sequence: "P"; context: Qt.ApplicationShortcut; enabled: !win.bookmarkVisible; onActivated: backend.player.previousChapter() }
    Shortcut { sequence: "]"; context: Qt.ApplicationShortcut; enabled: !win.bookmarkVisible; onActivated: backend.player.speedUp() }
    Shortcut { sequence: "["; context: Qt.ApplicationShortcut; enabled: !win.bookmarkVisible; onActivated: backend.player.speedDown() }
    Shortcut { sequence: "B"; context: Qt.ApplicationShortcut; enabled: !win.bookmarkVisible; onActivated: win.openBookmarkDialog() }
    Shortcut { sequence: "S"; context: Qt.ApplicationShortcut; enabled: !win.bookmarkVisible; onActivated: audiobookControls.toggleSleepTimer() }
    Shortcut { sequence: "T"; context: Qt.ApplicationShortcut; enabled: !win.bookmarkVisible; onActivated: {
        if (backend.view === "settings") win.closeSettings()
        else win.openSettings()
    }}
    Shortcut { sequence: "Escape"; context: Qt.ApplicationShortcut; onActivated: {
        if (win.bookmarkVisible) win.bookmarkVisible = false
        else if (win.helpVisible) win.helpVisible = false
        else if (backend.view === "settings") win.closeSettings()
        else if (audiobookControls.sleepTimerOpen || audiobookControls.speedPopoverOpen)
            audiobookControls.closePopovers()
        else if (backend.view !== "library") backend.backToLibrary()
    }}
    Shortcut { sequence: "O"; context: Qt.ApplicationShortcut; enabled: !win.bookmarkVisible; onActivated: backend.chooseFolder() }
    Shortcut { sequence: "C"; context: Qt.ApplicationShortcut; enabled: !win.bookmarkVisible; onActivated: {
        if (backend.view === "player") backend.setView("chapters")
        else if (backend.view === "chapters") backend.setView("player")
    }}
    Shortcut { sequence: "M"; context: Qt.ApplicationShortcut; enabled: !win.bookmarkVisible; onActivated: {
        if (backend.view === "player") backend.setView("bookmarks")
        else if (backend.view === "bookmarks") backend.setView("player")
    }}
    Shortcut { sequence: "H"; context: Qt.ApplicationShortcut; enabled: backend.view === "player" && win.wideChapterSidebar; onActivated: win.chapterSidebarExpanded = !win.chapterSidebarExpanded }

    Item {
        anchors.fill: parent
        LayoutMirroring.enabled: Qt.application.layoutDirection === Qt.RightToLeft
        LayoutMirroring.childrenInherit: true

        ColumnLayout {
            id: libraryView
            objectName: "libraryView"
            anchors.fill: parent
            anchors.margins: win.pageMargin
            spacing: theme.spaceLG
            visible: backend.view === "library"

            RowLayout {
                objectName: "libraryHeader"
                Layout.fillWidth: true
                spacing: theme.spaceMD

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: theme.spaceXS / 4
                    Label {
                        Layout.fillWidth: true
                        text: qsTr("Your library")
                        font.family: theme.displayFontFamily
                        font.pixelSize: narrowLayout ? 23 : 29
                        font.weight: Font.DemiBold
                        color: theme.foreground
                        elide: Text.ElideRight
                    }
                    Label {
                        text: qsTr("EARWORM  ·  A QUIET PLACE TO LISTEN")
                        font.family: theme.uiFontFamily
                        font.pixelSize: theme.textMicro
                        font.letterSpacing: 1
                        color: theme.muted
                        visible: !narrowLayout
                    }
                }

                Item { Layout.fillWidth: true }

                TextField {
                    id: librarySearch
                    objectName: "librarySearch"
                    Layout.preferredWidth: 240
                    Layout.minimumWidth: 100
                    visible: !narrowLayout
                    Accessible.name: qsTr("Search audiobooks")
                    placeholderText: qsTr("Search your library")
                    text: backend.library.search
                    font.family: theme.uiFontFamily
                    font.pixelSize: theme.textBody
                    color: theme.foreground
                    onTextEdited: backend.library.search = text
                    background: Rectangle {
                        color: theme.surface
                        border.color: librarySearch.activeFocus ? theme.accent : theme.border
                        border.width: librarySearch.activeFocus ? 1.5 : 1
                        radius: theme.smallRadius
                    }
                }

                QuietButton {
                    objectName: "openFolderButton"
                    text: narrowLayout ? qsTr("Add") : qsTr("Add books")
                    buttonVariant: "primary"
                    iconType: "plus"
                    Accessible.name: qsTr("Open Folder")
                    onClicked: backend.chooseFolder()
                }

                QuietButton {
                    objectName: "librarySettingsButton"
                    buttonVariant: "square"
                    iconType: "settings"
                    Accessible.name: qsTr("Settings")
                    onClicked: win.openSettings()
                }
            }

            TextField {
                id: compactLibrarySearch
                objectName: "compactLibrarySearch"
                Layout.fillWidth: true
                visible: narrowLayout
                Accessible.name: qsTr("Search audiobooks")
                placeholderText: qsTr("Search your library")
                text: backend.library.search
                font.family: theme.uiFontFamily
                font.pixelSize: theme.textBody
                color: theme.foreground
                onTextEdited: backend.library.search = text
                background: Rectangle {
                    color: theme.surface
                    border.color: compactLibrarySearch.activeFocus ? theme.accent : theme.border
                    border.width: compactLibrarySearch.activeFocus ? 1.5 : 1
                    radius: theme.smallRadius
                }
            }

            Item {
                id: continueListening
                objectName: "continueListening"
                Layout.fillWidth: true
                Layout.preferredHeight: narrowLayout ? 112 : 126
                visible: backend.library.recentBook !== null && backend.library.count > 0

                Rectangle {
                    anchors.fill: parent
                    color: theme.surface
                    border.color: theme.border
                    border.width: 1
                    radius: theme.largeRadius
                }

                RowLayout {
                    z: 1
                    anchors.fill: parent
                    anchors.margins: narrowLayout ? 12 : 16
                    spacing: theme.spaceMD

                    Item {
                        Layout.preferredWidth: narrowLayout ? 68 : 88
                        Layout.preferredHeight: narrowLayout ? 84 : 94
                        Rectangle {
                            anchors.fill: parent
                            color: backend.library.recentBook
                                   ? win.coverVariant(backend.library.recentBook.title) : theme.background
                            radius: theme.smallRadius
                            Image {
                                anchors.fill: parent
                                source: backend.library.recentBook && backend.library.recentBook.coverPath
                                        ? "file://" + backend.library.recentBook.coverPath : ""
                                fillMode: theme.coverArtMode === "fit"
                                          ? Image.PreserveAspectFit : Image.PreserveAspectCrop
                                visible: backend.library.recentBook && backend.library.recentBook.coverPath !== ""
                            }
                            Label {
                                anchors.centerIn: parent
                                text: backend.library.recentBook
                                      ? backend.library.recentBook.title.charAt(0).toUpperCase() : ""
                                color: theme.accent
                                font.pixelSize: theme.textTitle
                                font.weight: Font.DemiBold
                                visible: !backend.library.recentBook
                                         || backend.library.recentBook.coverPath === ""
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        spacing: theme.spaceXS
                        Label {
                            text: qsTr("PICK UP WHERE YOU LEFT OFF")
                            color: theme.muted
                            font.pixelSize: theme.textMicro
                            font.letterSpacing: 1
                            font.weight: Font.DemiBold
                        }
                        Label {
                            Layout.fillWidth: true
                            text: backend.library.recentBook ? backend.library.recentBook.title : ""
                            color: theme.foreground
                            font.pixelSize: narrowLayout ? 14 : 16
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }
                        Label {
                            Layout.fillWidth: true
                            text: backend.library.recentBook
                                  ? qsTr("Part %1  ·  %2 left").arg(backend.library.recentBook.currentChapter + 1)
                                    .arg(win.formatShortDuration(Math.max(0,
                                      backend.library.recentBook.chapterDurationMs(
                                          backend.library.recentBook.currentChapter)
                                      - backend.library.recentBook.currentPositionMs)))
                                  : ""
                            color: theme.muted
                            font.pixelSize: theme.textCaption
                            elide: Text.ElideRight
                        }
                        Rectangle {
                            Layout.fillWidth: true
                            height: 3
                            color: theme.border
                            radius: 2
                            Rectangle {
                                width: parent.width * Math.min(1, backend.library.recentBook
                                    ? backend.library.recentBook.progressPercent / 100 : 0)
                                height: parent.height
                                color: theme.accent
                                radius: 2
                            }
                        }
                    }

                    QuietButton {
                        text: narrowLayout ? qsTr("Resume") : qsTr("Keep listening")
                        buttonVariant: "toolbar"
                        Accessible.name: qsTr("Resume")
                        onClicked: {
                            if (backend.library.recentBook)
                                backend.openBookFolder(backend.library.recentBook.folder)
                        }
                    }
                }
            }

            RowLayout {
                objectName: "libraryFilters"
                Layout.fillWidth: true
                visible: backend.library.totalBookCount > 0
                spacing: theme.spaceSM

                Flow {
                    objectName: "libraryFilterTabs"
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: theme.spaceXS
                    Repeater {
                        model: [
                            { label: qsTr("All"), value: "all" },
                            { label: qsTr("New"), value: "new" },
                            { label: qsTr("Started"), value: "started" },
                            { label: qsTr("Finished"), value: "finished" }
                        ]
                        delegate: QuietButton {
                            objectName: "libraryFilter_" + modelData.value
                            required property var modelData
                            buttonVariant: "text"
                            tabStyle: true
                            highlighted: backend.library.filter === modelData.value
                            textObjectName: "libraryFilterLabel_" + modelData.value
                            text: modelData.label + "  " + backend.library.countForFilter(modelData.value)
                            Accessible.name: modelData.label + " "
                                              + backend.library.countForFilter(modelData.value)
                            onClicked: backend.library.setFilter(modelData.value)
                        }
                    }
                }

                ThemedComboBox {
                    id: librarySort
                    objectName: "librarySort"
                    implicitWidth: 180
                    visible: !narrowLayout
                    Accessible.name: qsTr("Sort audiobooks")
                    model: [qsTr("Recently played"), qsTr("Title"), qsTr("Author"), qsTr("Length")]
                    currentIndex: ["recently-played", "title", "author", "length"]
                                  .indexOf(backend.library.sortOrder)
                    onActivated: backend.library.sortOrder =
                        ["recently-played", "title", "author", "length"][currentIndex]
                }
            }

            ThemedComboBox {
                id: compactLibrarySort
                objectName: "compactLibrarySort"
                Layout.fillWidth: true
                visible: narrowLayout && backend.library.totalBookCount > 0
                Accessible.name: qsTr("Sort audiobooks")
                model: [qsTr("Recently played"), qsTr("Title"), qsTr("Author"), qsTr("Length")]
                currentIndex: ["recently-played", "title", "author", "length"]
                              .indexOf(backend.library.sortOrder)
                onActivated: backend.library.sortOrder =
                    ["recently-played", "title", "author", "length"][currentIndex]
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: backend.library.count === 0
                ColumnLayout {
                    anchors.centerIn: parent
                    width: Math.min(parent.width, 340)
                    spacing: theme.spaceMD
                    Label {
                        Layout.fillWidth: true
                        text: !backend.library.rootFolder
                              ? qsTr("A good story starts here")
                              : backend.library.totalBookCount === 0
                                ? qsTr("No audiobooks found")
                                : qsTr("Nothing matches just yet")
                        font.family: theme.displayFontFamily
                        font.pixelSize: theme.textTitle - 3
                        font.weight: Font.DemiBold
                        color: theme.foreground
                        wrapMode: Text.WordWrap
                        horizontalAlignment: Text.AlignHCenter
                    }
                    Label {
                        Layout.fillWidth: true
                        text: !backend.library.rootFolder
                              ? qsTr("Choose a folder containing your audiobook files.")
                              : qsTr("Try another search or adjust your library filters.")
                        font.pixelSize: theme.textBody
                        color: theme.muted
                        wrapMode: Text.WordWrap
                        horizontalAlignment: Text.AlignHCenter
                    }
                    QuietButton {
                        objectName: "emptyLibraryAction"
                        Layout.alignment: Qt.AlignHCenter
                        buttonVariant: "primary"
                        text: !backend.library.rootFolder ? qsTr("Choose a folder") : qsTr("Show all books")
                        onClicked: {
                            if (!backend.library.rootFolder)
                                backend.chooseFolder()
                            else {
                                backend.library.filter = "all"
                                backend.library.search = ""
                                backend.library.showHidden = true
                            }
                        }
                    }
                }
            }

            GridView {
                id: bookGrid
                objectName: "bookGrid"
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: backend.library.count > 0
                readonly property int columns: Math.max(1, Math.min(5,
                    Math.floor((width + theme.spaceMD) / 300)))
                cellWidth: Math.floor((width - (columns - 1) * theme.spaceMD) / columns)
                cellHeight: cellWidth + theme.space2XL * 3
                clip: true
                model: backend.library
                boundsBehavior: Flickable.StopAtBounds

                delegate: Item {
                    id: bookCard
                    required property int index
                    required property string title
                    required property string author
                    required property string coverPath
                    required property string status
                    required property real progress
                    required property string folder
                    required property var totalDuration
                    width: bookGrid.cellWidth
                    height: bookGrid.cellHeight
                    readonly property real artSize: width - 24
                    property bool hovered: false
                    property bool pressed: false
                    activeFocusOnTab: true
                    Accessible.role: Accessible.Button
                    Accessible.name: title + (author ? qsTr(" by ") + author : "")
                    Keys.onReturnPressed: backend.openBook(index)
                    Keys.onEnterPressed: backend.openBook(index)

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        color: bookCard.pressed ? theme.border
                            : bookCard.hovered ? theme.surface : "transparent"
                        border.color: bookCard.activeFocus ? theme.accent
                            : bookCard.hovered ? theme.border : "transparent"
                        border.width: bookCard.activeFocus ? 2 : 1
                        radius: theme.largeRadius
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: theme.spaceSM
                        spacing: theme.spaceSM - theme.spaceXS / 2
                        Item {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: Math.min(bookCard.artSize, narrowLayout ? 280 : 320)
                            Layout.preferredHeight: Math.min(bookCard.artSize, narrowLayout ? 280 : 320)
                            Rectangle {
                                anchors.fill: parent
                                color: win.coverVariant(title)
                                radius: theme.smallRadius
                                Image {
                                    anchors.fill: parent
                                    source: coverPath ? "file://" + coverPath : ""
                                    fillMode: theme.coverArtMode === "fit"
                                              ? Image.PreserveAspectFit : Image.PreserveAspectCrop
                                    visible: coverPath !== ""
                                }
                                Label {
                                    anchors.fill: parent
                                    anchors.margins: theme.spaceMD
                                    text: title
                                    color: theme.accent
                                    font.pixelSize: Math.max(17, Math.min(25, parent.width / 8))
                                    font.weight: Font.DemiBold
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 5
                                    elide: Text.ElideRight
                                    verticalAlignment: Text.AlignVCenter
                                    visible: !coverPath
                                }
                                Label {
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    anchors.margins: 8
                                    text: qsTr("New")
                                    visible: status === "new"
                                    color: theme.foreground
                                    font.pixelSize: theme.textMicro
                                    leftPadding: 8
                                    rightPadding: 8
                                    topPadding: 4
                                    bottomPadding: 4
                                    background: Rectangle {
                                        color: theme.surface
                                        radius: 8
                                    }
                                }
                                Label {
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: 8
                                    text: qsTr("Finished")
                                    visible: status === "finished"
                                    color: theme.foreground
                                    font.pixelSize: theme.textMicro
                                    leftPadding: 8
                                    rightPadding: 8
                                    topPadding: 4
                                    bottomPadding: 4
                                    background: Rectangle {
                                        color: theme.surface
                                        radius: 8
                                    }
                                }
                            }
                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: 3
                                color: theme.border
                                radius: 2
                                visible: status === "started"
                                Rectangle {
                                    width: parent.width * Math.max(0, Math.min(1, progress / 100))
                                    height: parent.height
                                    color: theme.accent
                                    radius: 2
                                }
                            }
                        }
                        Label {
                            Layout.fillWidth: true
                            text: title
                            font.pixelSize: theme.textBody
                            font.weight: Font.DemiBold
                            color: theme.foreground
                            elide: Text.ElideRight
                            maximumLineCount: 2
                            wrapMode: Text.WordWrap
                        }
                        Label {
                            Layout.fillWidth: true
                            text: author || qsTr("Unknown author")
                            font.pixelSize: theme.textCaption
                            color: theme.muted
                            elide: Text.ElideRight
                        }
                        Label {
                            text: win.formatShortDuration(totalDuration)
                            font.pixelSize: theme.textMicro
                            color: theme.muted
                            visible: totalDuration > 0
                        }
                    }

                    QuietButton {
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 6
                        objectName: "bookActionsButton"
                        buttonVariant: "square"
                        iconType: "more"
                        implicitWidth: 36
                        implicitHeight: 36
                        Accessible.name: qsTr("Book actions")
                        z: 3
                        onClicked: bookMenu.open()
                    }
                    Menu {
                        id: bookMenu
                        MenuItem {
                            text: qsTr("Mark finished")
                            visible: status !== "finished"
                            onTriggered: backend.library.markBookFinished(folder)
                        }
                        MenuItem {
                            text: qsTr("Mark unplayed")
                            visible: status !== "new"
                            onTriggered: backend.library.markBookNew(folder)
                        }
                        MenuItem {
                            text: qsTr("Remove from library")
                            onTriggered: win.hideLibraryBook(folder, title)
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        z: 1
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onEntered: bookCard.hovered = true
                        onExited: {
                            bookCard.hovered = false
                            bookCard.pressed = false
                        }
                        onPressed: bookCard.pressed = true
                        onReleased: bookCard.pressed = false
                        onClicked: {
                            bookCard.forceActiveFocus()
                            if (mouse.button === Qt.RightButton)
                                bookMenu.open()
                            else
                                backend.openBook(index)
                        }
                    }
                }
            }

            Label {
                Layout.fillWidth: true
                text: backend.library.error
                color: theme.accent
                visible: backend.library.error !== ""
                font.pixelSize: theme.textSmall
            }
        }

        ColumnLayout {
            objectName: "playerView"
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(parent.width - 2 * win.pageMargin, 1040)
            visible: backend.view === "player" && backend.currentBook
            spacing: 0

            ScrollView {
                id: playerScrollView
                objectName: "playerScrollView"
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: availableWidth
                clip: true

                ColumnLayout {
                    width: playerScrollView.availableWidth
                    height: Math.max(implicitHeight, playerScrollView.availableHeight)
                    spacing: theme.spaceMD

                    RowLayout {
                        objectName: "playerHeader"
                        Layout.fillWidth: true
                        spacing: theme.spaceXS
                        QuietButton {
                            objectName: "libraryBackButton"
                            buttonVariant: "toolbar"
                            iconType: "back"
                            text: qsTr("Library")
                            Accessible.name: qsTr("Back to Library")
                            onClicked: backend.backToLibrary()
                        }
                        Item { Layout.fillWidth: true }
                        QuietButton {
                            objectName: "bookmarksListButton"
                            buttonVariant: "toolbar"
                            iconType: "bookmarks"
                            text: narrowLayout ? "" : qsTr("Bookmarks")
                            Accessible.name: qsTr("Open bookmarks")
                            onClicked: backend.setView("bookmarks")
                        }
                        QuietButton {
                            objectName: "toggleChapterSidebarButton"
                            buttonVariant: "toolbar"
                            iconType: "chapters"
                            text: chapterSidebarExpanded ? qsTr("Hide chapters") : qsTr("Chapters")
                            visible: wideChapterSidebar
                            highlighted: chapterSidebarExpanded
                            Accessible.name: chapterSidebarExpanded
                                ? qsTr("Hide chapter sidebar") : qsTr("Show chapter sidebar")
                            onClicked: chapterSidebarExpanded = !chapterSidebarExpanded
                        }
                        QuietButton {
                            objectName: "mobileChaptersButton"
                            buttonVariant: "toolbar"
                            iconType: "chapters"
                            text: qsTr("Chapters")
                            visible: narrowLayout && backend.currentBook
                                     && (backend.currentBook.usesPartNumbering
                                         || backend.currentBook.hasNamedChapters)
                            Accessible.name: qsTr("Open chapters")
                            onClicked: backend.setView("chapters")
                        }
                        QuietButton {
                            objectName: "settingsButton"
                            buttonVariant: "square"
                            iconType: "settings"
                            Accessible.name: qsTr("Settings")
                            onClicked: win.openSettings()
                        }
                    }

                    GridLayout {
                        id: playerCoverInfo
                        objectName: "playerCoverInfo"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        columns: narrowLayout ? 1 : chapterSidebarExpanded && wideChapterSidebar ? 3 : 2
                        columnSpacing: narrowLayout ? theme.spaceLG : theme.spaceXL
                        rowSpacing: theme.spaceLG

                        Item {
                            id: playerCoverSlot
                            objectName: "playerCoverSlot"
                            Layout.column: 0
                            Layout.row: 0
                            Layout.fillWidth: narrowLayout
                            Layout.preferredWidth: narrowLayout ? playerCoverInfo.width : coverSize
                            Layout.preferredHeight: coverSize
                            Rectangle {
                                width: coverSize
                                height: coverSize
                                anchors.centerIn: parent
                                color: win.coverVariant(backend.currentBook ? backend.currentBook.title : "")
                                radius: theme.largeRadius
                                clip: true
                                Image {
                                    anchors.fill: parent
                                    source: backend.currentBook && backend.currentBook.coverPath
                                            ? "file://" + backend.currentBook.coverPath : ""
                                    fillMode: theme.coverArtMode === "fit"
                                              ? Image.PreserveAspectFit : Image.PreserveAspectCrop
                                    visible: backend.currentBook && backend.currentBook.coverPath !== ""
                                }
                                Label {
                                    anchors.centerIn: parent
                                    text: backend.currentBook ? backend.currentBook.title.charAt(0).toUpperCase() : ""
                                    color: theme.accent
                                    font.pixelSize: Math.min(86, coverSize * 0.32)
                                    font.weight: Font.DemiBold
                                    visible: !backend.currentBook || !backend.currentBook.coverPath
                                             || backend.currentBook.coverPath === ""
                                }
                            }
                        }

                        ColumnLayout {
                            id: playerBookInfo
                            objectName: "playerBookInfo"
                            Layout.column: narrowLayout ? 0 : 1
                            Layout.row: narrowLayout ? 1 : 0
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            Layout.alignment: Qt.AlignVCenter
                            spacing: theme.spaceSM + theme.spaceXS / 2

                            Label {
                                Layout.fillWidth: true
                                text: backend.currentBook ? backend.currentBook.title : ""
                                font.family: theme.displayFontFamily
                                font.pixelSize: narrowLayout ? 24 : 32
                                font.weight: Font.DemiBold
                                color: theme.foreground
                                wrapMode: Text.WordWrap
                                maximumLineCount: 3
                                elide: Text.ElideRight
                            }
                            Label {
                                Layout.fillWidth: true
                                text: backend.currentBook ? backend.currentBook.author : ""
                                font.pixelSize: theme.textSection - 1
                                color: theme.muted
                                visible: backend.currentBook && backend.currentBook.author !== ""
                            }
                            Rectangle {
                                Layout.topMargin: 4
                                Layout.bottomMargin: 2
                                Layout.fillWidth: true
                                height: 1
                                color: theme.border
                            }
                            Label {
                                objectName: "currentChapterTitle"
                                Layout.fillWidth: true
                                text: backend.player.currentChapterTitle
                                font.pixelSize: theme.textBody
                                font.weight: Font.Medium
                                color: theme.foreground
                                elide: Text.ElideRight
                                visible: backend.currentBook
                                    && !backend.currentBook.usesPartNumbering
                                    && backend.player.currentChapterTitle.trim() !== ""
                                    && backend.player.currentChapterTitle.trim().toLowerCase()
                                       !== backend.currentBook.title.trim().toLowerCase()
                            }
                            Label {
                                objectName: "chapterPositionLabel"
                                Layout.fillWidth: true
                                text: {
                                    if (!backend.currentBook)
                                        return ""
                                    const label = backend.currentBook.usesPartNumbering
                                        ? qsTr("Part %1 of %2") : qsTr("Chapter %1 of %2")
                                    return label.arg(backend.player.currentChapter + 1)
                                                .arg(backend.currentBook.chapterCount)
                                }
                                font.pixelSize: theme.textSmall
                                color: theme.muted
                            }
                            ColumnLayout {
                                objectName: "bookProgressSummary"
                                Layout.fillWidth: true
                                spacing: theme.spaceSM
                                Label {
                                    Layout.fillWidth: true
                                    text: backend.currentBook
                                        ? qsTr("%1% listened  ·  %2 left at %3")
                                          .arg(Math.round(100 * backend.player.bookPosition
                                                / Math.max(1, backend.currentBook.totalDurationMs)))
                                          .arg(backend.formatDuration(win.remainingAtSpeed(
                                                backend.currentBook.totalDurationMs,
                                                backend.player.bookPosition,
                                                backend.player.speed)))
                                          .arg(backend.formatSpeed(backend.player.speed))
                                        : ""
                                    font.pixelSize: theme.textSmall
                                    color: theme.muted
                                    wrapMode: Text.WordWrap
                                }
                                Rectangle {
                                    objectName: "bookProgressLine"
                                    Layout.fillWidth: true
                                    height: 4
                                    color: theme.border
                                    radius: 2
                                    visible: backend.currentBook
                                             && backend.currentBook.totalDurationMs > 0
                                    Rectangle {
                                        width: parent.width * Math.max(0, Math.min(1,
                                            backend.currentBook && backend.currentBook.totalDurationMs > 0
                                              ? backend.player.bookPosition
                                                / backend.currentBook.totalDurationMs : 0))
                                        height: parent.height
                                        color: theme.accent
                                        radius: 2
                                    }
                                }
                            }
                            AudiobookControls {
                                id: audiobookControls
                                Layout.fillWidth: true
                                compactLayout: win.compactLayout
                                onBookmarkRequested: win.openBookmarkDialog()
                            }
                        }

                        ColumnLayout {
                            id: playerChapterSidebar
                            objectName: "playerChapterSidebar"
                            Layout.column: 2
                            Layout.row: 0
                            Layout.fillHeight: true
                            Layout.fillWidth: true
                            Layout.minimumWidth: 190
                            Layout.preferredWidth: 230
                            spacing: theme.spaceMD
                            visible: wideChapterSidebar && chapterSidebarExpanded

                            RowLayout {
                                Layout.fillWidth: true
                                Label {
                                    Layout.fillWidth: true
                                    text: backend.currentBook && backend.currentBook.usesPartNumbering
                                        ? qsTr("Parts") : qsTr("Chapters")
                                    font.pixelSize: theme.textBody
                                    font.weight: Font.DemiBold
                                    color: theme.foreground
                                    elide: Text.ElideRight
                                }
                                Label {
                                    text: backend.currentBook ? String(backend.currentBook.chapterCount) : ""
                                    font.pixelSize: theme.textSmall
                                    color: theme.muted
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                color: theme.surface
                                border.color: theme.border
                                border.width: 1
                                radius: theme.largeRadius
                                clip: true

                                ListView {
                                    id: playerChapterList
                                    objectName: "playerChapterList"
                                    anchors.fill: parent
                                    anchors.margins: theme.spaceSM
                                    clip: true
                                    spacing: theme.spaceXS
                                    model: backend.currentBook ? backend.currentBook.chapterCount : 0
                                    currentIndex: backend.player.currentChapter
                                    delegate: Button {
                                        required property int index
                                        width: playerChapterList.width
                                        height: 54
                                        Accessible.name: backend.currentBook
                                            ? backend.currentBook.chapterTitle(index) : ""
                                        onClicked: {
                                            backend.player.goToChapter(index)
                                            backend.player.play()
                                        }
                                        contentItem: RowLayout {
                                            spacing: theme.spaceSM
                                            Label {
                                                text: String(index + 1).padStart(2, "0")
                                                color: index === backend.player.currentChapter
                                                    ? theme.accent : theme.muted
                                                font.pixelSize: theme.textSmall
                                                Layout.preferredWidth: 24
                                            }
                                            Label {
                                                Layout.fillWidth: true
                                                text: {
                                                    if (!backend.currentBook)
                                                        return ""
                                                    return backend.currentBook.usesPartNumbering
                                                        ? qsTr("Part %1").arg(index + 1)
                                                        : backend.currentBook.chapterTitle(index)
                                                }
                                                color: theme.foreground
                                                font.pixelSize: theme.textSmall
                                                font.weight: index === backend.player.currentChapter
                                                    ? Font.DemiBold : Font.Normal
                                                elide: Text.ElideRight
                                            }
                                            Rectangle {
                                                Layout.preferredWidth: 6
                                                Layout.preferredHeight: 6
                                                radius: width / 2
                                                color: theme.accent
                                                visible: index === backend.player.currentChapter
                                            }
                                        }
                                        background: Rectangle {
                                            color: parent.down ? theme.border
                                                : parent.hovered ? theme.background
                                                : index === backend.player.currentChapter
                                                    ? Qt.rgba(theme.accent.r, theme.accent.g,
                                                        theme.accent.b, 0.1)
                                                    : "transparent"
                                            border.color: parent.activeFocus ? theme.accent : "transparent"
                                            border.width: parent.activeFocus ? 2 : 0
                                            radius: theme.smallRadius
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        ColumnLayout {
            id: chaptersView
            objectName: "chaptersView"
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(parent.width - 2 * pageMargin, theme.contentMaxWidth)
            spacing: theme.spaceMD
            visible: backend.view === "chapters" && backend.currentBook

            RowLayout {
                objectName: "chaptersHeader"
                Layout.fillWidth: true
                QuietButton {
                    objectName: "chaptersBackButton"
                    buttonVariant: "toolbar"
                    iconType: "back"
                    text: qsTr("Player")
                    Accessible.name: qsTr("Back to Player")
                    onClicked: backend.setView("player")
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: theme.spaceXS
                    Label {
                        text: backend.currentBook && backend.currentBook.usesPartNumbering
                              ? qsTr("Parts") : qsTr("Chapters")
                        font.family: theme.displayFontFamily
                        font.pixelSize: theme.textTitle
                        font.weight: Font.DemiBold
                        color: theme.foreground
                    }
                    Label {
                        Layout.fillWidth: true
                        text: backend.currentBook ? backend.currentBook.title : ""
                        font.pixelSize: theme.textSmall
                        color: theme.muted
                        elide: Text.ElideRight
                    }
                }
                QuietButton {
                    objectName: "chaptersSettingsButton"
                    buttonVariant: "square"
                    iconType: "settings"
                    Accessible.name: qsTr("Settings")
                    onClicked: win.openSettings()
                }
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: theme.spaceSM
                Label {
                    Layout.fillWidth: true
                    text: qsTr("Choose a chapter to jump straight in.")
                    color: theme.muted
                    font.pixelSize: theme.textSmall
                    wrapMode: Text.WordWrap
                }
                QuietButton {
                    objectName: "previousPartButton"
                    buttonVariant: "square"
                    iconType: "previous"
                    Accessible.name: backend.currentBook && backend.currentBook.usesPartNumbering
                                     ? qsTr("Previous part") : qsTr("Previous chapter")
                    onClicked: backend.player.previousChapter()
                }
                QuietButton {
                    objectName: "nextPartButton"
                    buttonVariant: "square"
                    iconType: "next"
                    Accessible.name: backend.currentBook && backend.currentBook.usesPartNumbering
                                     ? qsTr("Next part") : qsTr("Next chapter")
                    onClicked: backend.player.nextChapter()
                }
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: theme.spaceXS
                Label {
                    text: qsTr("Show times as")
                    color: theme.muted
                    font.pixelSize: theme.textSmall
                    Layout.fillWidth: true
                }
                QuietButton {
                    objectName: "settingsChapterLengthButton"
                    buttonVariant: "text"
                    tabStyle: true
                    text: qsTr("Length")
                    highlighted: win.chapterTimeMode === "length"
                    onClicked: win.saveChapterTimeMode("length")
                }
                QuietButton {
                    objectName: "settingsChapterPositionButton"
                    buttonVariant: "text"
                    tabStyle: true
                    text: qsTr("Position")
                    highlighted: win.chapterTimeMode === "position"
                    onClicked: win.saveChapterTimeMode("position")
                }
            }
            ListView {
                id: chaptersListView
                objectName: "chaptersListView"
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: theme.spaceXS
                model: backend.currentBook ? backend.currentBook.chapterCount : 0
                function scrollToCurrentChapter() {
                    if (count > 0)
                        positionViewAtIndex(Math.max(0, backend.player.currentChapter), ListView.Center)
                }
                onVisibleChanged: if (visible) Qt.callLater(scrollToCurrentChapter)
                Connections {
                    target: backend.player
                    function onCurrentChapterChanged() {
                        if (backend.view === "chapters")
                            Qt.callLater(chaptersListView.scrollToCurrentChapter)
                    }
                }
                delegate: Button {
                    id: chapterRow
                    width: ListView.view.width
                    height: 62
                    readonly property bool isCurrent: index === backend.player.currentChapter
                    required property int index
                    Accessible.name: backend.currentBook
                        ? backend.currentBook.chapterTitle(index) : ""
                    Accessible.description: backend.currentBook
                        ? backend.formatDuration(backend.currentBook.chapterDurationMs(index)) : ""
                    onClicked: {
                        backend.player.goToChapter(index)
                        backend.player.play()
                        backend.setView("player")
                    }
                    contentItem: RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: theme.spaceMD
                        anchors.rightMargin: theme.spaceMD
                        spacing: theme.spaceMD
                        Label {
                            text: String(index + 1).padStart(2, "0")
                            font.pixelSize: theme.textSmall
                            font.weight: Font.DemiBold
                            color: chapterRow.isCurrent ? theme.accent : theme.muted
                            Layout.preferredWidth: 30
                        }
                        Label {
                            objectName: "chapterRowTitle"
                            Layout.fillWidth: true
                            text: {
                                if (!backend.currentBook)
                                    return ""
                                return backend.currentBook.usesPartNumbering
                                    ? qsTr("Part %1").arg(index + 1)
                                    : backend.currentBook.chapterTitle(index)
                            }
                            font.pixelSize: theme.textBody
                            font.weight: chapterRow.isCurrent ? Font.DemiBold : Font.Normal
                            color: theme.foreground
                            elide: Text.ElideRight
                        }
                        Label {
                            objectName: "chapterRowTime"
                            text: backend.currentBook
                                  ? backend.formatDuration(win.chapterTimeMode === "position"
                                      ? backend.currentBook.chapterStartMs(index)
                                      : backend.currentBook.chapterDurationMs(index))
                                  : ""
                            font.pixelSize: theme.textSmall
                            color: theme.muted
                        }
                        PlayerControlIcon {
                            iconType: chapterRow.isCurrent ? "play" : "check"
                            iconColor: theme.accent
                            visible: chapterRow.isCurrent || index < backend.player.currentChapter
                            Layout.preferredWidth: 18
                            Layout.preferredHeight: 18
                        }
                    }
                    background: Rectangle {
                        color: chapterRow.down ? theme.border
                            : chapterRow.hovered ? theme.surface
                            : chapterRow.isCurrent
                                ? Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, 0.1)
                                : "transparent"
                        border.color: chapterRow.activeFocus ? theme.accent : "transparent"
                        border.width: chapterRow.activeFocus ? 2 : 0
                        radius: theme.smallRadius
                    }
                }
            }
        }

        ColumnLayout {
            id: bookmarksView
            objectName: "bookmarksView"
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(parent.width - 2 * pageMargin, theme.contentMaxWidth)
            spacing: theme.spaceLG
            visible: backend.view === "bookmarks" && backend.currentBook

            RowLayout {
                objectName: "bookmarksHeader"
                Layout.fillWidth: true
                QuietButton {
                    objectName: "bookmarksBackButton"
                    buttonVariant: "toolbar"
                    iconType: "back"
                    text: qsTr("Player")
                    Accessible.name: qsTr("Back to Player")
                    onClicked: backend.setView("player")
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: theme.spaceXS
                    Label {
                        text: qsTr("Bookmarks")
                        font.family: theme.displayFontFamily
                        font.pixelSize: theme.textTitle
                        font.weight: Font.DemiBold
                        color: theme.foreground
                    }
                    Label {
                        Layout.fillWidth: true
                        text: backend.currentBook ? backend.currentBook.title : ""
                        color: theme.muted
                        font.pixelSize: theme.textSmall
                        elide: Text.ElideRight
                    }
                }
                QuietButton {
                    objectName: "bookmarksSettingsButton"
                    buttonVariant: "square"
                    iconType: "settings"
                    Accessible.name: qsTr("Settings")
                    onClicked: win.openSettings()
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Label {
                    Layout.fillWidth: true
                    text: backend.bookmarkModel.count === 1
                        ? qsTr("1 saved moment")
                        : qsTr("%1 saved moments").arg(backend.bookmarkModel.count)
                    color: theme.muted
                    font.pixelSize: theme.textSmall
                }
                QuietButton {
                    objectName: "addBookmarkButton"
                    buttonVariant: "primary"
                    iconType: "bookmark"
                    text: qsTr("Add bookmark")
                    onClicked: win.openBookmarkDialog()
                }
            }
            Item {
                objectName: "bookmarksEmptyState"
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: backend.bookmarkModel.count === 0
                ColumnLayout {
                    anchors.centerIn: parent
                    width: Math.min(parent.width, 340)
                    spacing: theme.spaceSM
                    Label {
                        Layout.fillWidth: true
                        text: qsTr("Keep your place")
                        font.family: theme.displayFontFamily
                        font.pixelSize: theme.textTitle
                        font.weight: Font.DemiBold
                        color: theme.foreground
                        horizontalAlignment: Text.AlignHCenter
                    }
                    Label {
                        Layout.fillWidth: true
                        text: qsTr("Your saved moments will appear here.")
                        font.pixelSize: theme.textBody
                        color: theme.muted
                        horizontalAlignment: Text.AlignHCenter
                    }
                }
            }
            ListView {
                id: bookmarksListView
                objectName: "bookmarksListView"
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: theme.spaceSM
                model: backend.bookmarkModel
                visible: backend.bookmarkModel.count > 0
                delegate: Item {
                    id: bookmarkRow
                    width: ListView.view.width
                    visible: index !== win.pendingBookmarkIndex
                    height: visible ? 80 : 0
                    property bool hovered: false
                    activeFocusOnTab: true
                    Accessible.role: Accessible.Button
                    Accessible.name: label || qsTr("Saved listening position")
                    Accessible.description: backend.formatDuration(position)
                    Keys.onReturnPressed: backend.goToBookmark(index)
                    Keys.onEnterPressed: backend.goToBookmark(index)
                    required property int index
                    required property string label
                    required property int chapter
                    required property double position
                    required property double createdAt
                    Rectangle {
                        anchors.fill: parent
                        color: bookmarkRow.hovered ? theme.background : theme.surface
                        border.color: bookmarkRow.activeFocus ? theme.accent : theme.border
                        border.width: bookmarkRow.activeFocus ? 2 : 1
                        radius: theme.smallRadius
                    }
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: theme.spaceMD
                        anchors.rightMargin: theme.spaceSM
                        spacing: theme.spaceMD
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: theme.spaceXS
                            Label {
                                Layout.fillWidth: true
                                text: backend.currentBook
                                    ? qsTr("%1 · %2")
                                      .arg(backend.currentBook.usesPartNumbering
                                           ? qsTr("Part %1").arg(bookmarkRow.chapter + 1)
                                           : qsTr("Chapter %1").arg(bookmarkRow.chapter + 1))
                                      .arg(backend.formatDuration(bookmarkRow.position))
                                    : backend.formatDuration(bookmarkRow.position)
                                font.pixelSize: theme.textSmall
                                font.weight: Font.DemiBold
                                color: theme.foreground
                                elide: Text.ElideRight
                            }
                            Label {
                                Layout.fillWidth: true
                                text: bookmarkRow.label || qsTr("Saved listening position")
                                font.pixelSize: theme.textSmall
                                color: theme.muted
                                elide: Text.ElideRight
                            }
                        }
                        QuietButton {
                            objectName: "removeBookmarkButton"
                            buttonVariant: "square"
                            iconType: "close"
                            Accessible.name: qsTr("Remove bookmark")
                            onClicked: win.requestBookmarkRemoval(bookmarkRow.index)
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        z: 0
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: bookmarkRow.hovered = true
                        onExited: bookmarkRow.hovered = false
                        onClicked: {
                            bookmarkRow.forceActiveFocus()
                            backend.goToBookmark(bookmarkRow.index)
                        }
                    }
                }
            }
        }

        ColumnLayout {
            id: settingsView
            objectName: "settingsView"
            anchors.fill: parent
            anchors.margins: pageMargin
            spacing: theme.spaceLG
            visible: backend.view === "settings"

            RowLayout {
                Layout.fillWidth: true
                QuietButton {
                    objectName: "settingsBackButton"
                    buttonVariant: "toolbar"
                    iconType: "back"
                    Accessible.name: qsTr("Back")
                    onClicked: win.closeSettings()
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: theme.spaceXS
                    Label {
                        text: qsTr("Preferences")
                        font.family: theme.displayFontFamily
                        font.pixelSize: theme.textTitle
                        font.weight: Font.DemiBold
                        color: theme.foreground
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }
                    Label {
                        text: qsTr("Make Earworm feel like yours.")
                        font.pixelSize: theme.textSmall
                        color: theme.muted
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }
                }
            }

            ScrollView {
                id: settingsScroll
                objectName: "settingsScroll"
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: availableWidth
                clip: true
                Item {
                    width: settingsScroll.availableWidth
                    implicitHeight: settingsContent.implicitHeight

                    ColumnLayout {
                        id: settingsContent
                        width: Math.min(parent.width, theme.contentMaxWidth)
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: theme.spaceLG

                        Label {
                            text: qsTr("Appearance")
                            font.pixelSize: theme.textSection
                            font.weight: Font.DemiBold
                            color: theme.foreground
                            Layout.fillWidth: true
                            topPadding: theme.spaceSM
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: themeCard.implicitHeight + theme.spaceLG * 2
                            color: theme.surface
                            border.color: theme.border
                            border.width: 1
                            radius: theme.largeRadius

                            ColumnLayout {
                                id: themeCard
                                anchors.fill: parent
                                anchors.margins: theme.spaceLG
                                spacing: theme.spaceMD

                                Label {
                                    text: qsTr("Theme")
                                    font.pixelSize: theme.textBody
                                    font.weight: Font.DemiBold
                                    color: theme.foreground
                                }
                                Label {
                                    text: qsTr("Choose a look, or follow your system setting.")
                                    font.pixelSize: theme.textSmall
                                    color: theme.muted
                                    wrapMode: Text.WordWrap
                                    Layout.fillWidth: true
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: theme.spaceSM
                                    Repeater {
                                        model: [
                                            { id: "light", label: qsTr("Light") },
                                            { id: "dark", label: qsTr("Dark") },
                                            { id: "system", label: qsTr("System") }
                                        ]
                                        delegate: QuietButton {
                                            required property var modelData
                                            objectName: "themeMode_" + modelData.id
                                            Layout.fillWidth: true
                                            text: modelData.label
                                            highlighted: theme.themeMode === modelData.id
                                            Accessible.role: Accessible.RadioButton
                                            Accessible.name: modelData.label
                                            Accessible.checkable: true
                                            Accessible.checked: highlighted
                                            onClicked: win.saveThemeMode(modelData.id)
                                        }
                                    }
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: accentCard.implicitHeight + theme.spaceLG * 2
                            color: theme.surface
                            border.color: theme.border
                            border.width: 1
                            radius: theme.largeRadius

                            ColumnLayout {
                                id: accentCard
                                anchors.fill: parent
                                anchors.margins: theme.spaceLG
                                spacing: theme.spaceMD

                                Label {
                                    text: qsTr("Accent")
                                    font.pixelSize: theme.textBody
                                    font.weight: Font.DemiBold
                                    color: theme.foreground
                                }
                                Label {
                                    text: qsTr("A small palette chosen to keep controls easy to read.")
                                    font.pixelSize: theme.textSmall
                                    color: theme.muted
                                    wrapMode: Text.WordWrap
                                    Layout.fillWidth: true
                                }
                                GridLayout {
                                    Layout.fillWidth: true
                                    columns: narrowLayout ? 2 : 4
                                    rowSpacing: theme.spaceSM
                                    columnSpacing: theme.spaceSM
                                    Repeater {
                                        model: theme.accentOptions
                                        delegate: Button {
                                            required property var modelData
                                            readonly property string presetLabel:
                                                modelData.id === "terracotta" ? qsTr("Terracotta")
                                                : modelData.id === "ocean" ? qsTr("Ocean")
                                                : modelData.id === "sage" ? qsTr("Sage") : qsTr("Plum")
                                            objectName: "accentPreset_" + modelData.id
                                            Layout.fillWidth: true
                                            implicitHeight: 48
                                            Accessible.role: Accessible.RadioButton
                                            Accessible.name: presetLabel
                                            Accessible.checkable: true
                                            Accessible.checked: theme.accentPreset === modelData.id
                                            onClicked: win.saveAccentPreset(modelData.id)
                                            contentItem: RowLayout {
                                                spacing: theme.spaceSM
                                                Rectangle {
                                                    Layout.preferredWidth: 16
                                                    Layout.preferredHeight: 16
                                                    radius: width / 2
                                                    color: modelData.color
                                                }
                                                Label {
                                                    Layout.fillWidth: true
                                                    text: presetLabel
                                                    color: theme.foreground
                                                    font.pixelSize: theme.textSmall
                                                    elide: Text.ElideRight
                                                }
                                                Label {
                                                    text: theme.accentPreset === modelData.id ? "✓" : ""
                                                    color: theme.foreground
                                                    font.pixelSize: theme.textBody
                                                }
                                            }
                                            background: Rectangle {
                                                color: !parent.enabled ? theme.background
                                                    : parent.down ? theme.border
                                                    : parent.hovered ? theme.background : theme.surface
                                                border.color: parent.activeFocus ? theme.accent
                                                    : theme.accentPreset === modelData.id
                                                        ? modelData.color : theme.border
                                                border.width: theme.accentPreset === modelData.id
                                                    || parent.activeFocus ? 2 : 1
                                                radius: theme.smallRadius
                                            }
                                        }
                                    }
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: theme.spaceLG
                                    visible: theme.omarchyAvailable
                                    Switch {
                                        id: followOmarchyAccent
                                        objectName: "followOmarchyAccent"
                                        text: qsTr("Follow Omarchy accent")
                                        checked: theme.followOmarchyAccent
                                        font.pixelSize: theme.textSmall
                                        Layout.fillWidth: true
                                        onToggled: win.saveFollowOmarchyAccent(checked)
                                    }
                                    Label {
                                        Layout.fillWidth: true
                                        text: qsTr("Uses the accent from your active Omarchy theme.")
                                        font.pixelSize: theme.textSmall
                                        color: theme.muted
                                        wrapMode: Text.WordWrap
                                        visible: !narrowLayout
                                    }
                                }
                            }
                        }

                        Label {
                            text: qsTr("Listening")
                            font.pixelSize: theme.textSection
                            font.weight: Font.DemiBold
                            color: theme.foreground
                            Layout.fillWidth: true
                            topPadding: theme.spaceSM
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: listeningCard.implicitHeight + theme.spaceLG * 2
                            color: theme.surface
                            border.color: theme.border
                            border.width: 1
                            radius: theme.largeRadius

                            ColumnLayout {
                                id: listeningCard
                                anchors.fill: parent
                                anchors.margins: theme.spaceLG
                                spacing: theme.spaceLG

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: theme.spaceSM
                                    Label {
                                        text: qsTr("Cover artwork")
                                        font.pixelSize: theme.textBody
                                        font.weight: Font.DemiBold
                                        color: theme.foreground
                                    }
                                    Label {
                                        text: qsTr("Choose how artwork is framed.")
                                        font.pixelSize: theme.textSmall
                                        color: theme.muted
                                        wrapMode: Text.WordWrap
                                        Layout.fillWidth: true
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: theme.spaceSM
                                        QuietButton {
                                            objectName: "coverArtFillButton"
                                            Layout.fillWidth: true
                                            text: qsTr("Fill and crop")
                                            highlighted: theme.coverArtMode === "fill"
                                            Accessible.role: Accessible.RadioButton
                                            Accessible.checked: highlighted
                                            onClicked: win.saveCoverArtMode("fill")
                                        }
                                        QuietButton {
                                            objectName: "coverArtFitButton"
                                            Layout.fillWidth: true
                                            text: qsTr("Fit whole image")
                                            highlighted: theme.coverArtMode === "fit"
                                            Accessible.role: Accessible.RadioButton
                                            Accessible.checked: highlighted
                                            onClicked: win.saveCoverArtMode("fit")
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 1
                                    color: theme.border
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: theme.spaceSM
                                    Label {
                                        text: qsTr("Chapter times")
                                        font.pixelSize: theme.textBody
                                        font.weight: Font.DemiBold
                                        color: theme.foreground
                                    }
                                    Label {
                                        text: qsTr("Show each chapter’s duration or its start time.")
                                        font.pixelSize: theme.textSmall
                                        color: theme.muted
                                        wrapMode: Text.WordWrap
                                        Layout.fillWidth: true
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: theme.spaceSM
                                        QuietButton {
                                            objectName: "chapterLengthButton"
                                            Layout.fillWidth: true
                                            text: qsTr("Duration")
                                            highlighted: chapterTimeMode === "length"
                                            Accessible.role: Accessible.RadioButton
                                            Accessible.checked: highlighted
                                            onClicked: win.saveChapterTimeMode("length")
                                        }
                                        QuietButton {
                                            objectName: "chapterPositionButton"
                                            Layout.fillWidth: true
                                            text: qsTr("Start time")
                                            highlighted: chapterTimeMode === "position"
                                            Accessible.role: Accessible.RadioButton
                                            Accessible.checked: highlighted
                                            onClicked: win.saveChapterTimeMode("position")
                                        }
                                    }
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: libraryCard.implicitHeight + theme.spaceLG * 2
                            color: theme.surface
                            border.color: theme.border
                            border.width: 1
                            radius: theme.largeRadius

                            ColumnLayout {
                                id: libraryCard
                                anchors.fill: parent
                                anchors.margins: theme.spaceLG
                                spacing: theme.spaceMD
                                Label {
                                    text: qsTr("Library")
                                    font.pixelSize: theme.textBody
                                    font.weight: Font.DemiBold
                                    color: theme.foreground
                                }
                                CheckBox {
                                    id: showHiddenBooks
                                    objectName: "showHiddenBooks"
                                    Layout.fillWidth: true
                                    text: qsTr("Show hidden books in Library")
                                    checked: backend.library.showHidden
                                    font.pixelSize: theme.textSmall
                                    onToggled: backend.library.showHidden = checked
                                }
                                Label {
                                    text: qsTr("Hidden books")
                                    font.pixelSize: theme.textSmall
                                    font.weight: Font.Medium
                                    color: theme.muted
                                }
                                Item {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: Math.min(220, Math.max(54,
                                        hiddenBooksList.contentHeight))
                                    visible: backend.library.hiddenBooks.length > 0
                                    ListView {
                                        id: hiddenBooksList
                                        objectName: "hiddenBooksList"
                                        anchors.fill: parent
                                        clip: true
                                        model: backend.library.hiddenBooks
                                        delegate: RowLayout {
                                            required property var modelData
                                            width: hiddenBooksList.width
                                            height: 44
                                            Label {
                                                Layout.fillWidth: true
                                                text: modelData.title
                                                font.pixelSize: theme.textSmall
                                                color: theme.foreground
                                                elide: Text.ElideRight
                                            }
                                            QuietButton {
                                                text: qsTr("Restore")
                                                buttonVariant: "toolbar"
                                                onClicked: backend.library.restoreBook(modelData.folder)
                                            }
                                        }
                                    }
                                }
                                Label {
                                    text: qsTr("No hidden books")
                                    font.pixelSize: theme.textSmall
                                    color: theme.muted
                                    visible: backend.library.hiddenBooks.length === 0
                                }
                            }
                        }

                        Label {
                            Layout.fillWidth: true
                            text: settingsSaveError ? qsTr("Could not save this preference.") : ""
                            font.pixelSize: theme.textSmall
                            color: theme.accent
                        }
                        Label {
                            Layout.fillWidth: true
                            text: backend.library.error
                            font.pixelSize: theme.textSmall
                            color: theme.accent
                            visible: backend.library.error !== ""
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 16
        width: Math.min(parent.width - 32, 440)
        height: 52
        color: theme.foreground
        radius: theme.largeRadius
        visible: pendingBookmarkIndex >= 0
        z: 300
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 8
            Label {
                Layout.fillWidth: true
                text: qsTr("Bookmark removed")
                color: theme.surface
                font.pixelSize: theme.textSmall
            }
            QuietButton {
                objectName: "bookmarkUndoButton"
                buttonVariant: "toolbar"
                text: qsTr("Undo")
                onClicked: win.undoBookmarkRemoval()
            }
        }
    }

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 16
        width: Math.min(parent.width - 32, 440)
        height: 52
        color: theme.foreground
        radius: theme.largeRadius
        visible: lastHiddenFolder !== ""
        z: 300
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 8
            Label {
                Layout.fillWidth: true
                text: qsTr("%1 removed from library").arg(lastHiddenTitle)
                color: theme.surface
                font.pixelSize: theme.textSmall
                elide: Text.ElideRight
            }
            QuietButton {
                buttonVariant: "toolbar"
                text: qsTr("Undo")
                onClicked: win.undoHideBook()
            }
        }
    }

    Rectangle {
        id: bookmarkOverlay
        anchors.fill: parent
        color: theme.scrim
        visible: bookmarkVisible
        z: 400
        MouseArea { anchors.fill: parent }
        Rectangle {
            id: bookmarkDialog
            objectName: "bookmarkDialog"
            anchors.centerIn: parent
            width: Math.min(parent.width - 32, 420)
            height: bookmarkColumn.implicitHeight + 40
            color: theme.surface
            radius: theme.largeRadius
            ColumnLayout {
                id: bookmarkColumn
                anchors.fill: parent
                anchors.margins: theme.spaceLG + theme.spaceXS
                spacing: theme.spaceSM + theme.spaceXS / 2
                Label {
                    text: qsTr("Save this moment")
                    font.pixelSize: theme.textTitle - 6
                    font.weight: Font.DemiBold
                    color: theme.foreground
                }
                Label {
                    text: qsTr("Chapter %1 · %2").arg(backend.player.currentChapter + 1)
                        .arg(backend.formatDuration(backend.player.position))
                    font.pixelSize: theme.textSmall
                    color: theme.muted
                }
                TextField {
                    id: bookmarkNameField
                    objectName: "bookmarkNameField"
                    Layout.fillWidth: true
                    maximumLength: 100
                    placeholderText: qsTr("Add a note (optional)")
                    selectByMouse: true
                    onAccepted: win.saveBookmark()
                    background: Rectangle {
                        color: theme.background
                        border.color: bookmarkNameField.activeFocus ? theme.accent : theme.border
                        border.width: 1
                        radius: theme.smallRadius
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Item { Layout.fillWidth: true }
                    QuietButton {
                        objectName: "bookmarkCancelButton"
                        text: qsTr("Cancel")
                        onClicked: win.bookmarkVisible = false
                    }
                    QuietButton {
                        objectName: "bookmarkSaveButton"
                        buttonVariant: "primary"
                        text: qsTr("Save bookmark")
                        onClicked: win.saveBookmark()
                    }
                }
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        color: theme.scrim
        visible: helpVisible
        z: 500
        MouseArea { anchors.fill: parent; onClicked: win.helpVisible = false }
        Rectangle {
            anchors.centerIn: parent
            width: Math.min(parent.width - 32, 430)
            height: helpCol.implicitHeight + 40
            color: theme.surface
            radius: theme.largeRadius
            ColumnLayout {
                id: helpCol
                anchors.fill: parent
                anchors.margins: theme.spaceLG + theme.spaceXS
                spacing: theme.spaceSM
                Label {
                    text: qsTr("Keyboard shortcuts")
                    font.pixelSize: theme.textTitle - 6
                    font.weight: Font.DemiBold
                    color: theme.foreground
                }
                Repeater {
                    model: [
                        { key: "Space", desc: qsTr("Play or pause") },
                        { key: "← / →", desc: qsTr("Back 10 / forward 30 seconds") },
                        { key: "P / N", desc: qsTr("Previous / next chapter") },
                        { key: "[ / ]", desc: qsTr("Adjust playback speed") },
                        { key: "B", desc: qsTr("Add a bookmark") },
                        { key: "S", desc: qsTr("Sleep timer") },
                        { key: "C / M", desc: qsTr("Chapters / bookmarks") },
                        { key: "H", desc: qsTr("Toggle chapter sidebar") },
                        { key: "T", desc: qsTr("Listening preferences") },
                        { key: "O", desc: qsTr("Open folder") },
                        { key: "Esc", desc: qsTr("Back or close") },
                        { key: "?", desc: qsTr("Toggle this help") }
                    ]
                    RowLayout {
                        Layout.fillWidth: true
                        visible: modelData.key !== "H" || win.wideChapterSidebar
                        Label {
                            text: modelData.key
                            font.pixelSize: theme.textCaption
                            font.weight: Font.DemiBold
                            color: theme.accent
                            Layout.preferredWidth: 64
                        }
                        Label {
                            text: modelData.desc
                            font.pixelSize: theme.textSmall
                            color: theme.foreground
                            Layout.fillWidth: true
                        }
                    }
                }
                QuietButton {
                    objectName: "helpCloseButton"
                    Layout.alignment: Qt.AlignRight
                    text: qsTr("Close")
                    onClicked: win.helpVisible = false
                }
            }
        }
    }

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 16
        width: Math.min(parent.width - 32, 500)
        height: 48
        color: theme.accent
        radius: theme.smallRadius
        visible: errorVisible && backend.error !== ""
        z: 600
        Label {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            text: backend.error
            color: theme.accentForeground
            font.pixelSize: theme.textSmall
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
    }
}
