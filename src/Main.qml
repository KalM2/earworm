import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 960
    height: 680
    minimumWidth: 360
    minimumHeight: 360
    visible: true
    title: qsTr("Earworm")
    color: tokens.bg

    readonly property bool compactLayout: width < 760 || height < 600
    readonly property bool narrowLayout: width < 600
    readonly property bool stackedLayout: width < 900
    readonly property bool reducedMotion:
        Qt.styleHints.accessibility.motionPreference === Qt.ReducedMotion
    readonly property int contentMargin: narrowLayout ? tokens.space16 : tokens.space24
    readonly property int coverSize: width >= 900 ? 360
        : width < 600
            ? Math.max(96, Math.min(256, (width - 2 * contentMargin) * 0.7,
                                   Math.max(96, (height - 240) * 0.55)))
            : Math.min(288, width * 0.4)
    readonly property string chapterTimeMode: theme.chapterTimeMode

    Material.theme: theme.light ? Material.Light : Material.Dark
    Material.primary: theme.accent
    Material.background: tokens.surface
    Material.foreground: tokens.text
    Material.accent: theme.accent
    Material.roundedScale: theme.radius

    QtObject {
        id: tokens
        readonly property color bg: theme.bg
        readonly property color surface: theme.surface
        readonly property color text: theme.text
        readonly property color textMuted: theme.textMuted
        readonly property color border: theme.border
        readonly property color accent: theme.accent
        readonly property color interactionBackground: theme.interactionBackground
        readonly property color interactionForeground: theme.interactionForeground
        readonly property string uiFont: theme.uiFontFamily
        readonly property string displayFont: theme.displayFontFamily
        readonly property string monoFont: theme.monoFontFamily
        readonly property bool brutalist: theme.brutalist
        readonly property bool uppercaseLabels: theme.uppercaseLabels
        readonly property real labelLetterSpacing: theme.labelLetterSpacing
        readonly property int borderWidth: theme.borderWidth
        readonly property int thinBorderWidth: theme.thinBorderWidth
        readonly property int shadowOffset: theme.shadowOffset
        readonly property int radiusSmall: theme.smallRadius
        readonly property int radiusLarge: theme.largeRadius
        readonly property int space4: theme.space4
        readonly property int space8: theme.space8
        readonly property int space16: theme.space16
        readonly property int space24: theme.space24
        readonly property int space32: theme.space32
        readonly property int space48: theme.space48
    }

    QtObject {
        id: neoPalette
        readonly property color ink: tokens.text
        readonly property color paper: tokens.bg
        readonly property color surface: tokens.surface
        readonly property color muted: tokens.textMuted
        readonly property color accent: tokens.accent
        readonly property color success: tokens.accent
        readonly property color danger: tokens.accent
    }

    property bool helpVisible: false
    property bool bookmarkVisible: false
    property bool themePickerVisible: false
    property bool themeSaveError: false
    property bool preferenceSaveError: false
    property bool buttonGalleryVisible: false
    property bool errorVisible: false
    property string paletteBeforePreview: ""
    property string lastHiddenFolder: ""
    property string lastHiddenTitle: ""
    property int pendingBookmarkIndex: -1
    property var pendingBookmarkBook: null

    function openThemePicker() {
        helpVisible = false
        audiobookControls.closePopovers()
        bookmarkVisible = false
        themeSaveError = false
        preferenceSaveError = false
        paletteBeforePreview = theme.paletteId
        themePickerVisible = true
    }

    function selectPalette(id) {
        themeSaveError = !theme.previewPalette(id)
    }

    function applyThemeChoice() {
        if (theme.setPalette(theme.paletteId)) {
            themePickerVisible = false
            themeSaveError = false
        } else {
            themeSaveError = true
        }
    }

    function cancelThemeChoice() {
        theme.previewPalette(paletteBeforePreview)
        themePickerVisible = false
        themeSaveError = false
    }

    function saveCoverArtMode(mode) {
        preferenceSaveError = !theme.setCoverArtMode(mode)
    }

    function saveChapterTimeMode(mode) {
        preferenceSaveError = !theme.setChapterTimeMode(mode)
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

    function formatShortDuration(milliseconds) {
        const totalMinutes = Math.max(0, Math.round(milliseconds / 60000))
        const hours = Math.floor(totalMinutes / 60)
        const minutes = totalMinutes % 60
        return hours > 0 ? qsTr("%1h %2m").arg(hours).arg(minutes)
                          : qsTr("%1m").arg(minutes)
    }

    function coverVariant(title) {
        let hash = 0
        for (let i = 0; i < title.length; ++i)
            hash = (hash * 31 + title.charCodeAt(i)) | 0
        const choice = Math.abs(hash) % 2
        return choice === 0 ? theme.surface : theme.accent
    }

    function coverVariantText(title) {
        let hash = 0
        for (let i = 0; i < title.length; ++i)
            hash = (hash * 31 + title.charCodeAt(i)) | 0
        return Math.abs(hash) % 2 === 1 ? theme.accentForeground : theme.text
    }

    function buttonGalleryItems() {
        const variants = [
            { variant: "primary", label: qsTr("Play / Pause"), icon: "play" },
            { variant: "square", label: qsTr("Skip"), icon: "forward30" },
            { variant: "toolbar", label: qsTr("Library"), icon: "library" }
        ]
        const states = ["normal", "hover", "pressed", "focus", "disabled"]
        const result = []
        for (const variant of variants) {
            for (const state of states)
                result.push({ variant: variant.variant, label: variant.label,
                              icon: variant.icon, state: state })
        }
        return result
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

    function openBookmarkDialog() {
        if (!backend.currentBook) return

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
        const label = bookmarkNameField.text.trim()
        backend.addBookmark(label)
        bookmarkVisible = false
    }

    function remainingAtSpeed(totalMs, positionMs, speed) {
        return Math.ceil(Math.max(0, totalMs - positionMs) / Math.max(0.01, speed))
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

    // Keyboard shortcuts
    Shortcut { sequence: "?"; context: Qt.ApplicationShortcut; enabled: !win.bookmarkVisible && !win.themePickerVisible; onActivated: win.helpVisible = !win.helpVisible }
    Shortcut { sequence: "Q"; context: Qt.ApplicationShortcut; enabled: !win.bookmarkVisible && !win.themePickerVisible; onActivated: Qt.quit() }
    Shortcut { sequence: "Space"; context: Qt.ApplicationShortcut; enabled: !win.bookmarkVisible && !win.themePickerVisible; onActivated: backend.player.togglePlayPause() }
    Shortcut { sequence: "Right"; context: Qt.ApplicationShortcut; enabled: !win.bookmarkVisible && !win.themePickerVisible; onActivated: backend.player.skipForward(30) }
    Shortcut { sequence: "Left"; context: Qt.ApplicationShortcut; enabled: !win.bookmarkVisible && !win.themePickerVisible; onActivated: backend.player.skipBackward(10) }
    Shortcut { sequence: "N"; context: Qt.ApplicationShortcut; enabled: !win.bookmarkVisible && !win.themePickerVisible; onActivated: backend.player.nextChapter() }
    Shortcut { sequence: "P"; context: Qt.ApplicationShortcut; enabled: !win.bookmarkVisible && !win.themePickerVisible; onActivated: backend.player.previousChapter() }
    Shortcut { sequence: "]"; context: Qt.ApplicationShortcut; enabled: !win.bookmarkVisible && !win.themePickerVisible; onActivated: backend.player.speedUp() }
    Shortcut { sequence: "["; context: Qt.ApplicationShortcut; enabled: !win.bookmarkVisible && !win.themePickerVisible; onActivated: backend.player.speedDown() }
    Shortcut { sequence: "B"; context: Qt.ApplicationShortcut; enabled: !win.bookmarkVisible && !win.themePickerVisible; onActivated: win.openBookmarkDialog() }
    Shortcut { sequence: "S"; context: Qt.ApplicationShortcut; enabled: !win.bookmarkVisible && !win.themePickerVisible; onActivated: audiobookControls.toggleSleepTimer() }
    Shortcut { sequence: "T"; context: Qt.ApplicationShortcut; enabled: !win.bookmarkVisible; onActivated: {
        if (win.themePickerVisible) win.cancelThemeChoice()
        else win.openThemePicker()
    }}
    Shortcut { sequence: "Ctrl+Shift+F12"; context: Qt.ApplicationShortcut; onActivated: {
        win.buttonGalleryVisible = !win.buttonGalleryVisible
        win.helpVisible = false
        win.bookmarkVisible = false
        if (win.themePickerVisible) win.cancelThemeChoice()
    }}
    Shortcut { sequence: "Escape"; context: Qt.ApplicationShortcut; onActivated: {
        if (win.themePickerVisible) win.cancelThemeChoice()
        else if (win.bookmarkVisible) win.bookmarkVisible = false
        else if (win.buttonGalleryVisible) win.buttonGalleryVisible = false
        else if (win.helpVisible) win.helpVisible = false
        else if (audiobookControls.sleepTimerOpen || audiobookControls.speedPopoverOpen) audiobookControls.closePopovers()
        else if (backend.view !== "library") backend.backToLibrary()
    }}
    Shortcut { sequence: "O"; context: Qt.ApplicationShortcut; enabled: !win.bookmarkVisible && !win.themePickerVisible; onActivated: backend.chooseFolder() }
    Shortcut { sequence: "C"; context: Qt.ApplicationShortcut; enabled: !win.bookmarkVisible && !win.themePickerVisible; onActivated: {
        if (backend.view === "player") backend.setView("chapters")
        else if (backend.view === "chapters") backend.setView("player")
    }}
    Shortcut { sequence: "M"; context: Qt.ApplicationShortcut; enabled: !win.bookmarkVisible && !win.themePickerVisible; onActivated: {
        if (backend.view === "player") backend.setView("bookmarks")
        else if (backend.view === "bookmarks") backend.setView("player")
    }}

    // Right-to-left languages mirror the window; the Translator sets the
    // application's layout direction.
    Item {
        anchors.fill: parent
        LayoutMirroring.enabled: Qt.application.layoutDirection === Qt.RightToLeft
        LayoutMirroring.childrenInherit: true

        // Library view
        ColumnLayout {
            id: libraryView
            objectName: "libraryView"
            anchors.fill: parent
            anchors.margins: win.contentMargin
            spacing: theme.space16
            visible: backend.view === "library"

            RowLayout {
                objectName: "libraryHeader"
                Layout.fillWidth: true
                spacing: theme.space16

                Label {
                    text: qsTr("EARWORM")
                    font.family: theme.displayFontFamily
                    font.pixelSize: win.narrowLayout ? 22 : 28
                    font.weight: Font.ExtraBold
                    color: theme.text
                }

                TextField {
                    id: librarySearch
                    objectName: "librarySearch"
                    Layout.fillWidth: true
                    Layout.minimumWidth: 80
                    Accessible.name: qsTr("Search audiobooks")
                    placeholderText: qsTr("Search books or authors")
                    visible: !win.narrowLayout
                    text: backend.library.search
                    font.family: theme.uiFontFamily
                    font.pixelSize: 14
                    color: theme.text
                    onTextEdited: backend.library.search = text
                    background: Rectangle {
                        color: theme.surface
                        border.color: librarySearch.activeFocus ? theme.accent : theme.border
                        border.width: librarySearch.activeFocus ? theme.borderWidth : theme.thinBorderWidth
                        radius: theme.radius
                    }
                }

                NeoButton {
                    objectName: "openFolderButton"
                    text: win.narrowLayout ? qsTr("Open") : qsTr("Open Folder")
                    buttonVariant: "primary"
                    implicitHeight: 48
                    font.family: theme.uiFontFamily
                    font.pixelSize: 13
                    onClicked: backend.chooseFolder()
                }

                NeoButton {
                    objectName: "librarySettingsButton"
                    buttonVariant: "square"
                    iconType: "settings"
                    Accessible.name: qsTr("Settings")
                    onClicked: win.openThemePicker()
                }
            }

            TextField {
                id: compactLibrarySearch
                objectName: "compactLibrarySearch"
                Layout.fillWidth: true
                visible: win.narrowLayout
                Accessible.name: qsTr("Search audiobooks")
                placeholderText: qsTr("Search books or authors")
                text: backend.library.search
                font.family: theme.uiFontFamily
                font.pixelSize: 14
                color: theme.text
                onTextEdited: backend.library.search = text
                background: Rectangle {
                    color: theme.surface
                    border.color: compactLibrarySearch.activeFocus ? theme.accent : theme.border
                    border.width: compactLibrarySearch.activeFocus ? theme.borderWidth : theme.thinBorderWidth
                    radius: theme.radius
                }
            }

            RowLayout {
                objectName: "libraryFilters"
                Layout.fillWidth: true
                visible: backend.library.totalBookCount > 0

                Flow {
                    objectName: "libraryFilterTabs"
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: theme.space8

                    Repeater {
                        model: [
                            { label: qsTr("All"), value: "all" },
                            { label: qsTr("New"), value: "new" },
                            { label: qsTr("Started"), value: "started" },
                            { label: qsTr("Finished"), value: "finished" }
                        ]

                        delegate: NeoButton {
                            id: filterButton
                            objectName: "libraryFilter_" + modelData.value
                            required property var modelData
                            buttonVariant: "text"
                            tabStyle: true
                            tertiary: true
                            textObjectName: "libraryFilterLabel_" + modelData.value
                            text: modelData.label + " " + backend.library.countForFilter(modelData.value)
                            implicitHeight: 44
                            highlighted: backend.library.filter === modelData.value
                            Accessible.name: modelData.label + " "
                                              + backend.library.countForFilter(modelData.value)
                            onClicked: backend.library.setFilter(modelData.value)
                        }
                    }
                }

                ThemedComboBox {
                    id: librarySort
                    objectName: "librarySort"
                    implicitWidth: 184
                    implicitHeight: 44
                    Accessible.name: qsTr("Sort audiobooks")
                    model: [qsTr("Recently played"), qsTr("Title"), qsTr("Author"), qsTr("Length")]
                    currentIndex: ["recently-played", "title", "author", "length"].indexOf(backend.library.sortOrder)
                    font.family: theme.uiFontFamily
                    font.pixelSize: 12
                    font.capitalization: theme.uppercaseLabels ? Font.AllUppercase : Font.MixedCase
                    visible: !win.narrowLayout
                    Layout.alignment: Qt.AlignRight
                    onActivated: backend.library.sortOrder = ["recently-played", "title", "author", "length"][currentIndex]
                }
            }

            ThemedComboBox {
                id: compactLibrarySort
                objectName: "compactLibrarySort"
                Layout.fillWidth: true
                implicitHeight: 44
                Accessible.name: qsTr("Sort audiobooks")
                model: [qsTr("Recently played"), qsTr("Title"), qsTr("Author"), qsTr("Length")]
                currentIndex: ["recently-played", "title", "author", "length"].indexOf(backend.library.sortOrder)
                font.family: theme.uiFontFamily
                font.pixelSize: 12
                font.capitalization: theme.uppercaseLabels ? Font.AllUppercase : Font.MixedCase
                visible: win.narrowLayout && backend.library.totalBookCount > 0
                onActivated: backend.library.sortOrder = ["recently-played", "title", "author", "length"][currentIndex]
            }

            Item {
                id: continueListening
                objectName: "continueListening"
                Layout.fillWidth: true
                Layout.preferredHeight: 144
                visible: backend.library.recentBook !== null && backend.library.count > 0

                Rectangle {
                    anchors.fill: parent
                    color: theme.surface
                    border.color: theme.border
                    border.width: theme.thinBorderWidth
                    radius: theme.radius
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: theme.space16
                    spacing: theme.space16

                    Item {
                        Layout.preferredWidth: 104
                        Layout.preferredHeight: 104

                    Rectangle {
                        anchors.fill: parent
                        color: theme.surface
                    }

                        Image {
                            anchors.fill: parent
                            source: backend.library.recentBook && backend.library.recentBook.coverPath
                                    ? "file://" + backend.library.recentBook.coverPath : ""
                        fillMode: theme.coverArtMode === "fit"
                                  ? Image.PreserveAspectFit : Image.PreserveAspectCrop
                            visible: backend.library.recentBook && backend.library.recentBook.coverPath !== ""
                        }

                        Rectangle {
                            anchors.fill: parent
                            visible: !backend.library.recentBook || backend.library.recentBook.coverPath === ""
                            color: win.coverVariant(backend.library.recentBook ? backend.library.recentBook.title : "")

                            Label {
                                anchors.fill: parent
                                anchors.margins: theme.space8
                                text: backend.library.recentBook ? backend.library.recentBook.title : ""
                                color: win.coverVariantText(backend.library.recentBook ? backend.library.recentBook.title : "")
                                font.family: theme.displayFontFamily
                                font.pixelSize: 15
                                font.weight: Font.Bold
                                wrapMode: Text.WordWrap
                                maximumLineCount: 4
                                elide: Text.ElideRight
                                verticalAlignment: Text.AlignVCenter
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        spacing: theme.space8

                        Label {
                            text: qsTr("Continue listening")
                            color: theme.textMuted
                            font.family: theme.uiFontFamily
                            font.pixelSize: 11
                            font.capitalization: Font.AllUppercase
                            font.letterSpacing: theme.labelLetterSpacing
                        }

                        Label {
                            Layout.fillWidth: true
                            text: backend.library.recentBook ? backend.library.recentBook.title : ""
                            color: theme.text
                            font.family: theme.displayFontFamily
                            font.pixelSize: 18
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                        }

                        Label {
                            text: backend.library.recentBook
                                  ? qsTr("Part %1 · %2 left").arg(backend.library.recentBook.currentChapter + 1)
                                        .arg(win.formatShortDuration(Math.max(0,
                                            backend.library.recentBook.chapterDurationMs(backend.library.recentBook.currentChapter)
                                            - backend.library.recentBook.currentPositionMs)))
                                  : ""
                            color: theme.textMuted
                            font.family: theme.monoFontFamily
                            font.pixelSize: 12
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 4
                            color: theme.background
                            Rectangle {
                                width: parent.width * Math.min(1, backend.library.recentBook
                                                                 ? backend.library.recentBook.progressPercent / 100 : 0)
                                height: parent.height
                                color: theme.accent
                            }
                        }
                    }

                    NeoButton {
                        text: qsTr("Resume")
                        buttonVariant: "toolbar"
                        implicitHeight: 48
                        font.family: theme.uiFontFamily
                        font.pixelSize: 13
                        onClicked: {
                            if (backend.library.recentBook)
                                backend.openBookFolder(backend.library.recentBook.folder)
                        }
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: backend.library.count === 0

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: theme.space16

                    Label {
                        text: !backend.library.rootFolder
                              ? qsTr("Open a folder to add audiobooks")
                              : backend.library.totalBookCount === 0
                                ? qsTr("No audiobooks found")
                                : qsTr("No audiobooks match these filters")
                        font.family: theme.displayFontFamily
                        font.pixelSize: 20
                        font.weight: Font.Bold
                        color: theme.text
                        horizontalAlignment: Text.AlignHCenter
                        Layout.alignment: Qt.AlignHCenter
                    }

                    Label {
                        text: !backend.library.rootFolder
                              ? qsTr("Choose a folder containing audiobook files.")
                              : qsTr("Change your search or show hidden books in Settings.")
                        font.family: theme.uiFontFamily
                        font.pixelSize: 13
                        color: theme.textMuted
                        horizontalAlignment: Text.AlignHCenter
                        Layout.alignment: Qt.AlignHCenter
                    }

                    NeoButton {
                        objectName: "emptyLibraryAction"
                        text: !backend.library.rootFolder ? qsTr("Open Folder") : qsTr("Show All Books")
                        buttonVariant: !backend.library.rootFolder ? "primary" : "text"
                        implicitHeight: 48
                        font.family: theme.uiFontFamily
                        font.pixelSize: 13
                        Layout.alignment: Qt.AlignHCenter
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
                readonly property int columns: Math.max(1, Math.floor((width + theme.space24) / 224))
                cellWidth: Math.floor((width - (columns - 1) * theme.space24) / columns)
                cellHeight: cellWidth + 120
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

                    Rectangle {
                        id: cardSurface
                        anchors.fill: parent
                        anchors.margins: theme.space8
                        color: cardMouse.containsMouse
                               ? Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, 0.18)
                               : "transparent"
                        border.color: theme.border
                        border.width: cardMouse.containsMouse ? theme.borderWidth : 0
                        radius: theme.radius
                    }

                    ColumnLayout {
                        id: cardColumn
                        anchors.fill: parent
                        anchors.margins: theme.space16
                        spacing: theme.space8

                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: cardColumn.width

                            Rectangle {
                                anchors.fill: parent
                                color: theme.surface
                            }

                            Image {
                                anchors.fill: parent
                                source: coverPath ? "file://" + coverPath : ""
                                fillMode: theme.coverArtMode === "fit"
                                          ? Image.PreserveAspectFit : Image.PreserveAspectCrop
                                visible: coverPath !== ""
                                clip: true
                            }

                            Rectangle {
                                anchors.fill: parent
                                visible: !coverPath || coverPath === ""
                                color: win.coverVariant(title)

                                Label {
                                    anchors.fill: parent
                                    anchors.margins: theme.space16
                                    text: title
                                    color: win.coverVariantText(title)
                                    font.family: theme.displayFontFamily
                                    font.pixelSize: Math.min(24, Math.max(16, parent.width / 8))
                                    font.weight: Font.Bold
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 5
                                    elide: Text.ElideRight
                                    verticalAlignment: Text.AlignVCenter
                                }
                            }

                            Label {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.margins: theme.space8
                                text: qsTr("NEW")
                                visible: status === "new"
                                color: theme.text
                                font.family: theme.monoFontFamily
                                font.pixelSize: 10
                                font.bold: true
                                leftPadding: 6
                                rightPadding: 6
                                topPadding: 4
                                bottomPadding: 4
                                background: Rectangle { color: theme.surface }
                            }

                            Label {
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: theme.space8
                                text: "✓"
                                visible: status === "finished"
                                color: theme.accentForeground
                                font.pixelSize: 18
                                font.bold: true
                                width: 28
                                height: 28
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                background: Rectangle { color: theme.accent }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 2
                            color: theme.background
                            visible: status === "started"
                            Rectangle {
                                width: parent.width * Math.max(0, Math.min(1, progress / 100))
                                height: parent.height
                                color: theme.accent
                            }
                        }

                        Label {
                            Layout.fillWidth: true
                            text: title
                            font.family: theme.displayFontFamily
                            font.pixelSize: 14
                            font.weight: Font.Bold
                            color: theme.text
                            elide: Text.ElideRight
                            maximumLineCount: 2
                            wrapMode: Text.WordWrap
                        }

                        Label {
                            Layout.fillWidth: true
                            text: author || qsTr("Unknown author")
                            font.family: theme.monoFontFamily
                            font.pixelSize: 11
                            color: theme.textMuted
                            elide: Text.ElideRight
                        }

                        Label {
                            text: win.formatShortDuration(totalDuration)
                            font.family: theme.monoFontFamily
                            font.pixelSize: 11
                            color: theme.textMuted
                            visible: totalDuration > 0
                        }
                    }

                    NeoButton {
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: theme.space8
                        objectName: "bookActionsButton"
                        buttonVariant: "square"
                        iconType: "more"
                        implicitWidth: 48
                        implicitHeight: 48
                        tertiary: true
                        Accessible.name: qsTr("Book actions")
                        z: 2
                        onClicked: bookMenu.open()
                    }

                    Menu {
                        id: bookMenu
                        MenuItem {
                            text: qsTr("Mark finished")
                            font.capitalization: theme.uppercaseLabels ? Font.AllUppercase : Font.MixedCase
                            visible: status !== "finished"
                            onTriggered: backend.library.markBookFinished(folder)
                        }
                        MenuItem {
                            text: qsTr("Mark unplayed")
                            font.capitalization: theme.uppercaseLabels ? Font.AllUppercase : Font.MixedCase
                            visible: status !== "new"
                            onTriggered: backend.library.markBookNew(folder)
                        }
                        MenuItem {
                            text: qsTr("Remove from library")
                            font.capitalization: theme.uppercaseLabels ? Font.AllUppercase : Font.MixedCase
                            onTriggered: win.hideLibraryBook(folder, title)
                        }
                    }

                    MouseArea {
                        id: cardMouse
                        anchors.fill: parent
                        z: 1
                        hoverEnabled: true
                        preventStealing: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: mouse.button === Qt.RightButton
                                   ? bookMenu.open() : backend.openBook(index)
                    }
                }
            }

            Label {
                Layout.fillWidth: true
                text: backend.library.error
                color: theme.text
                visible: backend.library.error !== ""
                font.family: theme.uiFontFamily
                font.pixelSize: 12
            }
        }

        // Player view
        ColumnLayout {
            objectName: "playerView"
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(parent.width - 2 * win.contentMargin, 1100)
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
                    spacing: 0

                // Top bar
                Flow {
                    objectName: "playerHeader"
                    Layout.fillWidth: true
                    spacing: win.narrowLayout ? theme.space4 : theme.space8

                    NeoButton {
                        objectName: "libraryBackButton"
                        iconType: "library"
                        text: qsTr("Library")
                        buttonVariant: "toolbar"
                        implicitHeight: 44
                        Accessible.name: qsTr("Back to Library")
                        onClicked: backend.backToLibrary()
                    }

                    NeoButton {
                        objectName: "bookmarksListButton"
                        iconType: "bookmarks"
                        text: qsTr("Bookmarks")
                        buttonVariant: "toolbar"
                        implicitHeight: 44
                        Accessible.name: qsTr("Open bookmarks")
                        onClicked: backend.setView("bookmarks")
                    }

                    NeoButton {
                        objectName: "settingsButton"
                        iconType: "settings"
                        text: qsTr("Settings")
                        buttonVariant: "toolbar"
                        implicitHeight: 44
                        onClicked: win.openThemePicker()
                    }
                }

                Item {
                    Layout.fillHeight: true
                }

                // Cover and info
                GridLayout {
                    id: playerMediaFlow
                    objectName: "playerCoverInfo"
                    Layout.fillWidth: true
                    columns: win.stackedLayout ? 1 : 2
                    columnSpacing: win.stackedLayout ? theme.space16 : theme.space24
                    rowSpacing: theme.space16

                    Item {
                        objectName: "playerCoverSlot"
                        Layout.column: 0
                        Layout.row: 0
                        Layout.fillWidth: win.stackedLayout
                        Layout.preferredWidth: win.stackedLayout
                            ? playerMediaFlow.width
                            : win.coverSize + theme.shadowOffset
                        Layout.preferredHeight: win.coverSize + theme.shadowOffset
                        Layout.alignment: Qt.AlignVCenter

                        Rectangle {
                            x: win.stackedLayout
                               ? (parent.width - width) / 2 + theme.shadowOffset
                               : theme.shadowOffset
                            y: theme.shadowOffset
                            width: win.coverSize
                            height: win.coverSize
                            color: theme.border
                            radius: theme.smallRadius
                        }

                        Rectangle {
                            width: win.coverSize
                            height: win.coverSize
                            x: win.stackedLayout ? (parent.width - width) / 2 : 0
                            color: theme.surface
                            radius: theme.smallRadius
                            border.color: theme.border
                            border.width: theme.borderWidth
                            clip: true

                            Image {
                                anchors.fill: parent
                                source: backend.currentBook && backend.currentBook.coverPath
                                        ? "file://" + backend.currentBook.coverPath : ""
                                fillMode: Image.PreserveAspectCrop
                                visible: backend.currentBook && backend.currentBook.coverPath !== ""
                            }

                            Label {
                                anchors.centerIn: parent
                                text: backend.currentBook ? backend.currentBook.title.charAt(0).toUpperCase() : ""
                                font.family: theme.displayFontFamily
                                font.pixelSize: win.compactLayout ? 48 : 72
                                font.weight: Font.ExtraBold
                                color: neoPalette.ink
                                visible: !backend.currentBook || !backend.currentBook.coverPath || backend.currentBook.coverPath === ""
                            }
                        }
                    }

                    // Book info
                    ColumnLayout {
                        objectName: "playerBookInfo"
                        Layout.column: win.stackedLayout ? 0 : 1
                        Layout.row: win.stackedLayout ? 1 : 0
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.alignment: Qt.AlignVCenter
                        spacing: win.compactLayout ? theme.space8 : theme.space16

                        Label {
                            text: backend.currentBook ? backend.currentBook.title : ""
                            font.family: theme.displayFontFamily
                            font.pixelSize: win.compactLayout ? 18 : 24
                            font.weight: Font.Bold
                            color: theme.text
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }

                        Label {
                            text: backend.currentBook ? backend.currentBook.author : ""
                            font.pixelSize: win.compactLayout ? 12 : 16
                            color: theme.textMuted
                            visible: backend.currentBook && backend.currentBook.author !== ""
                        }

                        Item { height: theme.space8 }

                        Label {
                            objectName: "currentChapterTitle"
                            text: backend.player.currentChapterTitle
                            font.family: theme.displayFontFamily
                            font.pixelSize: 14
                            font.weight: Font.Bold
                            color: theme.text
                            visible: backend.currentBook
                                     && !backend.currentBook.usesPartNumbering
                                     && backend.player.currentChapterTitle.trim() !== ""
                                     && backend.player.currentChapterTitle.trim().toLowerCase()
                                        !== backend.currentBook.title.trim().toLowerCase()
                        }

                        Label {
                            objectName: "chapterPositionLabel"
                            text: {
                                if (!backend.currentBook)
                                    return ""
                                const label = backend.currentBook.usesPartNumbering
                                    ? qsTr("Part %1 of %2")
                                    : qsTr("Chapter %1 of %2")
                                return label.arg(backend.player.currentChapter + 1)
                                            .arg(backend.currentBook.chapterCount)
                            }
                            font.pixelSize: 12
                            color: theme.textMuted
                        }

                        ColumnLayout {
                            objectName: "bookProgressSummary"
                            Layout.fillWidth: true
                            spacing: theme.space8

                            Label {
                                text: backend.currentBook
                                      ? qsTr("%1% of book · %2 left at %3")
                                        .arg(Math.round(100 * backend.player.bookPosition
                                              / Math.max(1, backend.currentBook.totalDurationMs)))
                                        .arg(backend.formatDuration(win.remainingAtSpeed(
                                            backend.currentBook.totalDurationMs,
                                            backend.player.bookPosition,
                                            backend.player.speed)))
                                        .arg(backend.formatSpeed(backend.player.speed))
                                      : ""
                                font.pixelSize: 12
                                color: theme.textMuted
                                Layout.fillWidth: true
                                wrapMode: Text.WordWrap
                            }

                            Rectangle {
                                objectName: "bookProgressLine"
                                Layout.fillWidth: true
                                height: theme.thinBorderWidth
                                color: theme.surface
                                visible: backend.currentBook && backend.currentBook.totalDurationMs > 0

                                Rectangle {
                                    width: parent.width * Math.max(0, Math.min(1,
                                        backend.currentBook && backend.currentBook.totalDurationMs > 0
                                            ? backend.player.bookPosition / backend.currentBook.totalDurationMs : 0))
                                    height: parent.height
                                    color: theme.accent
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
                }

                Item {
                    Layout.fillHeight: true
                }

                }
            }

        }

        // Chapters and parts share this list, but hour-split books are
        // explicitly presented as parts rather than named chapters.
        ColumnLayout {
            id: chaptersView
            objectName: "chaptersView"
            anchors.fill: parent
            anchors.margins: win.contentMargin
            spacing: theme.space16
            visible: backend.view === "chapters" && backend.currentBook

            RowLayout {
                objectName: "chaptersHeader"
                Layout.fillWidth: true
                spacing: theme.space8

                NeoButton {
                    objectName: "chaptersBackButton"
                    buttonVariant: "toolbar"
                    iconType: "back"
                    text: qsTr("Player")
                    Accessible.name: qsTr("Back to Player")
                    onClicked: backend.setView("player")
                }

                Item { Layout.fillWidth: true }

                Label {
                    text: qsTr("Chapters")
                    font.family: theme.displayFontFamily
                    font.pixelSize: 20
                    font.bold: true
                    color: theme.text
                }

                Item { Layout.fillWidth: true }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignHCenter
                spacing: theme.space16

                NeoButton {
                    objectName: "previousPartButton"
                    buttonVariant: "square"
                    iconType: "previous"
                    Accessible.name: backend.currentBook && backend.currentBook.usesPartNumbering
                                     ? qsTr("Previous part") : qsTr("Previous chapter")
                    ToolTip.visible: hovered || activeFocus
                    ToolTip.text: Accessible.name
                    onClicked: backend.player.previousChapter()
                }

                NeoButton {
                    objectName: "nextPartButton"
                    buttonVariant: "square"
                    iconType: "next"
                    Accessible.name: backend.currentBook && backend.currentBook.usesPartNumbering
                                     ? qsTr("Next part") : qsTr("Next chapter")
                    ToolTip.visible: hovered || activeFocus
                    ToolTip.text: Accessible.name
                    onClicked: backend.player.nextChapter()
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: theme.space8

                Item { Layout.fillWidth: true }

                NeoButton {
                    objectName: "chapterLengthButton"
                    buttonVariant: "text"
                    tabStyle: true
                    text: qsTr("Length")
                    highlighted: win.chapterTimeMode === "length"
                    onClicked: win.saveChapterTimeMode("length")
                }

                NeoButton {
                    objectName: "chapterPositionButton"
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
                spacing: theme.space8
                model: backend.currentBook ? backend.currentBook.chapterCount : 0

                function scrollToCurrentChapter() {
                    if (count > 0)
                        positionViewAtIndex(Math.max(0, backend.player.currentChapter), ListView.Center)
                }

                onVisibleChanged: {
                    if (visible)
                        Qt.callLater(scrollToCurrentChapter)
                }

                Connections {
                    target: backend.player
                    function onCurrentChapterChanged() {
                        if (backend.view === "chapters")
                            Qt.callLater(chaptersListView.scrollToCurrentChapter)
                    }
                }

                delegate: Item {
                    id: chapterRow
                    width: ListView.view.width
                    height: 56
                    readonly property bool isCurrent: index === backend.player.currentChapter
                    readonly property bool wasPlayed: index < backend.player.currentChapter
                    readonly property color rowTextColor: isCurrent ? theme.accentForeground
                                                                  : wasPlayed ? theme.textMuted : theme.text

                    Rectangle {
                        anchors.fill: parent
                        color: chapterRow.isCurrent ? theme.accent : theme.surface
                        border.color: chapterRow.isCurrent ? theme.accent : theme.border
                        border.width: theme.thinBorderWidth
                        radius: theme.smallRadius

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: theme.space16
                            anchors.rightMargin: theme.space16
                            spacing: theme.space8

                            Label {
                                text: (index + 1) + "."
                                font.family: theme.monoFontFamily
                                font.pixelSize: 12
                                color: chapterRow.rowTextColor
                                Layout.preferredWidth: 32
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }

                            Label {
                                objectName: "chapterRowTitle"
                                text: {
                                    if (!backend.currentBook)
                                        return ""
                                    return backend.currentBook.usesPartNumbering
                                        ? qsTr("Part %1").arg(index + 1)
                                        : backend.currentBook.chapterTitle(index)
                                }
                                font.family: theme.uiFontFamily
                                font.pixelSize: 13
                                color: chapterRow.rowTextColor
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                verticalAlignment: Text.AlignVCenter
                            }

                            Label {
                                objectName: "chapterRowTime"
                                text: backend.currentBook
                                      ? backend.formatDuration(win.chapterTimeMode === "position"
                                          ? backend.currentBook.chapterStartMs(index)
                                          : backend.currentBook.chapterDurationMs(index))
                                      : ""
                                font.family: theme.monoFontFamily
                                font.pixelSize: 11
                                color: chapterRow.rowTextColor
                                verticalAlignment: Text.AlignVCenter
                            }

                            PlayerControlIcon {
                                iconType: chapterRow.wasPlayed ? "check" : "play"
                                iconColor: chapterRow.rowTextColor
                                visible: chapterRow.wasPlayed
                                         || (chapterRow.isCurrent && backend.player.playing)
                                Layout.preferredWidth: 20
                                Layout.preferredHeight: 20
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            z: 1
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                backend.player.goToChapter(index)
                                backend.player.play()
                                backend.setView("player")
                            }
                        }
                    }
                }
            }
        }

        // Bookmarks
        ColumnLayout {
            id: bookmarksView
            objectName: "bookmarksView"
            anchors.fill: parent
            anchors.margins: win.contentMargin
            spacing: theme.space16
            visible: backend.view === "bookmarks" && backend.currentBook

            RowLayout {
                objectName: "bookmarksHeader"
                Layout.fillWidth: true
                spacing: theme.space8

                NeoButton {
                    objectName: "bookmarksBackButton"
                    buttonVariant: "toolbar"
                    iconType: "back"
                    text: qsTr("Player")
                    Accessible.name: qsTr("Back to Player")
                    onClicked: backend.setView("player")
                }

                Item { Layout.fillWidth: true }

                Label {
                    text: qsTr("Bookmarks")
                    font.family: theme.displayFontFamily
                    font.pixelSize: 20
                    font.bold: true
                    color: theme.text
                }

                Item { Layout.fillWidth: true }
            }

            RowLayout {
                Layout.fillWidth: true
                Item { Layout.fillWidth: true }
                NeoButton {
                    objectName: "addBookmarkButton"
                    buttonVariant: "primary"
                    text: qsTr("Add bookmark")
                    Accessible.name: qsTr("Add bookmark")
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
                    width: Math.min(parent.width, 360)
                    spacing: theme.space8

                    Label {
                        Layout.fillWidth: true
                        text: qsTr("No bookmarks yet")
                        font.family: theme.displayFontFamily
                        font.pixelSize: 20
                        font.bold: true
                        color: theme.text
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }

                    Label {
                        Layout.fillWidth: true
                        text: qsTr("Press B to add one at the current time.")
                        font.family: theme.uiFontFamily
                        font.pixelSize: 13
                        color: theme.textMuted
                        wrapMode: Text.WordWrap
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }

            ListView {
                id: bookmarksListView
                objectName: "bookmarksListView"
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: theme.space8
                model: backend.bookmarkModel
                visible: backend.bookmarkModel.count > 0

                delegate: Item {
                    id: bookmarkRow
                    width: ListView.view.width
                    visible: index !== win.pendingBookmarkIndex
                    height: visible ? 84 : 0
                    required property int index
                    required property string label
                    required property int chapter
                    required property double position
                    required property double createdAt

                    Rectangle {
                        anchors.fill: parent
                        color: theme.surface
                        border.color: theme.border
                        border.width: theme.thinBorderWidth
                        radius: theme.smallRadius
                    }

                    RowLayout {
                        z: 1
                        anchors.fill: parent
                        anchors.leftMargin: theme.space16
                        anchors.rightMargin: theme.space8
                        spacing: theme.space8

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: theme.space4

                            Label {
                                text: backend.currentBook
                                      ? qsTr("%1 · %2")
                                        .arg(backend.currentBook.usesPartNumbering
                                             ? qsTr("Part %1").arg(bookmarkRow.chapter + 1)
                                             : qsTr("Chapter %1").arg(bookmarkRow.chapter + 1))
                                        .arg(backend.formatDuration(bookmarkRow.position))
                                      : backend.formatDuration(bookmarkRow.position)
                                font.family: theme.monoFontFamily
                                font.pixelSize: 11
                                font.bold: true
                                color: theme.text
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                verticalAlignment: Text.AlignVCenter
                            }

                            Label {
                                text: bookmarkRow.label
                                visible: bookmarkRow.label.trim() !== ""
                                font.family: theme.uiFontFamily
                                font.pixelSize: 12
                                color: theme.text
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                verticalAlignment: Text.AlignVCenter
                            }

                            Label {
                                objectName: "bookmarkDateLabel"
                                text: bookmarkRow.createdAt > 0
                                      ? new Date(bookmarkRow.createdAt).toLocaleDateString(Qt.locale())
                                      : ""
                                font.family: theme.monoFontFamily
                                font.pixelSize: 10
                                color: theme.textMuted
                                verticalAlignment: Text.AlignVCenter
                            }
                        }

                        NeoButton {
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
                        cursorShape: Qt.PointingHandCursor
                        onClicked: backend.goToBookmark(bookmarkRow.index)
                    }
                }
            }
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: theme.space16
            width: Math.min(parent.width - theme.space32, 420)
            height: 56
            color: theme.surface
            border.color: theme.border
            border.width: theme.borderWidth
            radius: theme.radius
            visible: win.pendingBookmarkIndex >= 0
            z: 310

            RowLayout {
                anchors.fill: parent
                anchors.margins: theme.space8
                spacing: theme.space8

                Label {
                    Layout.fillWidth: true
                    text: qsTr("Bookmark removed")
                    color: theme.text
                    font.family: theme.uiFontFamily
                    font.pixelSize: 12
                    elide: Text.ElideRight
                }

                NeoButton {
                    objectName: "bookmarkUndoButton"
                    buttonVariant: "text"
                    text: qsTr("Undo")
                    onClicked: win.undoBookmarkRemoval()
                }
            }
        }

        // Bookmark naming popup
        Rectangle {
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: theme.shadowOffset
            anchors.verticalCenterOffset: theme.shadowOffset
            width: bookmarkDialog.width
            height: bookmarkDialog.height
            color: neoPalette.ink
            radius: theme.radius
            visible: win.bookmarkVisible
            z: 99
            opacity: theme.shadowOffset > 0 ? 1 : 0
        }

        Rectangle {
            id: bookmarkDialog
            objectName: "bookmarkDialog"
            anchors.centerIn: parent
            width: Math.min(parent.width - 40, 440)
            height: bookmarkColumn.implicitHeight + 40
            color: neoPalette.surface
            radius: theme.radius
            border.color: neoPalette.ink
            border.width: theme.borderWidth
            visible: win.bookmarkVisible
            z: 100

            ColumnLayout {
                id: bookmarkColumn
                anchors.fill: parent
                anchors.margins: 20
                spacing: 12

                Label {
                    text: qsTr("New Bookmark")
                    font.pixelSize: 18
                    font.bold: true
                    color: neoPalette.ink
                }

                Label {
                    text: qsTr("Chapter %1 at %2")
                            .arg(backend.player.currentChapter + 1)
                            .arg(backend.formatDuration(backend.player.position))
                    font.pixelSize: 13
                    color: neoPalette.muted
                }

                TextField {
                    id: bookmarkNameField
                    objectName: "bookmarkNameField"
                    Layout.fillWidth: true
                    maximumLength: 100
                    placeholderText: qsTr("Optional note")
                    selectByMouse: true
                    font.pixelSize: 14
                    color: neoPalette.ink
                    Material.roundedScale: theme.smallRadius
                    background: Rectangle {
                        color: neoPalette.surface
                        radius: theme.smallRadius
                        border.color: neoPalette.ink
                        border.width: theme.borderWidth
                    }
                    onAccepted: win.saveBookmark()
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Item { Layout.fillWidth: true }

                    NeoButton {
                        objectName: "bookmarkCancelButton"
                        text: qsTr("Cancel")
                        flat: true
                        implicitHeight: 44
                        font.pixelSize: 12
                        Material.roundedScale: theme.smallRadius
                        onClicked: win.bookmarkVisible = false
                    }

                    NeoButton {
                        objectName: "bookmarkSaveButton"
                        text: qsTr("Save")
                        flat: true
                        implicitHeight: 44
                        highlighted: true
                        font.pixelSize: 12
                        Material.roundedScale: theme.smallRadius
                        onClicked: win.saveBookmark()
                    }
                }
            }
        }

        // App-local theme picker
        Rectangle {
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: theme.shadowOffset
            anchors.verticalCenterOffset: theme.shadowOffset
            width: themePicker.width
            height: themePicker.height
            color: neoPalette.ink
            radius: theme.radius
            visible: win.themePickerVisible
            z: 109
            opacity: theme.shadowOffset > 0 ? 1 : 0
        }

        Rectangle {
            id: themePicker
            objectName: "themePicker"
            anchors.centerIn: parent
            width: Math.min(parent.width - 32, 600)
            height: Math.min(parent.height - 32, 640)
            color: neoPalette.surface
            radius: theme.radius
            border.color: neoPalette.ink
            border.width: theme.borderWidth
            visible: win.themePickerVisible
            z: 110

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: theme.space16
                spacing: theme.space8

                RowLayout {
                    Layout.fillWidth: true

                    Label {
                        text: qsTr("Settings")
                        font.family: theme.displayFontFamily
                        font.pixelSize: 18
                        font.bold: true
                        font.capitalization: theme.uppercaseLabels ? Font.AllUppercase : Font.MixedCase
                        color: theme.text
                    }

                    Item { Layout.fillWidth: true }

                    Label {
                        text: theme.paletteName
                        font.family: theme.uiFontFamily
                        font.pixelSize: 12
                        font.capitalization: theme.uppercaseLabels ? Font.AllUppercase : Font.MixedCase
                        color: theme.textMuted
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 56
                    color: theme.background
                    radius: theme.radius
                    border.color: neoPalette.ink
                    border.width: theme.thinBorderWidth

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: theme.space8
                        spacing: theme.space8

                        Rectangle {
                            Layout.preferredWidth: 40
                            Layout.fillHeight: true
                            color: theme.accent
                            radius: theme.radius
                            border.color: theme.foreground
                            border.width: theme.thinBorderWidth
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: theme.space4

                            Label {
                                text: theme.paletteName
                                font.family: theme.displayFontFamily
                                font.pixelSize: 13
                                font.bold: true
                                color: theme.foreground
                            }

                            Label {
                                text: qsTr("Preview of the selected palette")
                                font.family: theme.uiFontFamily
                                font.pixelSize: 10
                                color: theme.muted
                            }
                        }
                    }
                }

                GridView {
                    id: themeGrid
                    objectName: "themeGrid"
                    Layout.fillWidth: true
                    Layout.preferredHeight: 176
                    cellWidth: Math.max(1, width / 3)
                    cellHeight: 84
                    model: theme.palettes
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    delegate: NeoButton {
                        id: paletteButton
                        objectName: "themePaletteButton_" + modelData.id
                        property var paletteEntry: modelData
                        buttonVariant: "text"
                        width: themeGrid.cellWidth - 8
                        height: themeGrid.cellHeight - theme.space8
                        padding: theme.space8
                        focusPolicy: Qt.StrongFocus
                        Accessible.name: paletteEntry.name
                        font.family: theme.uiFontFamily

                        background: Rectangle {
                            color: paletteButton.down || paletteButton.hovered
                                  ? theme.interactionBackground : paletteEntry.surface
                            radius: theme.radius
                            border.color: paletteButton.visualFocus || paletteEntry.id === theme.paletteId
                                          ? paletteEntry.accent : paletteEntry.foreground
                            border.width: paletteButton.visualFocus ? theme.strongBorderWidth
                                          : paletteEntry.id === theme.paletteId
                                            ? theme.borderWidth : theme.thinBorderWidth
                        }

                        contentItem: Item {
                            objectName: "themePaletteContent"
                            implicitWidth: paletteContentColumn.implicitWidth
                            implicitHeight: paletteContentColumn.implicitHeight

                            Column {
                                id: paletteContentColumn
                                objectName: "themePaletteContentColumn"
                                anchors.centerIn: parent
                                width: parent.width
                                spacing: theme.space4

                                Row {
                                    objectName: "themePaletteSwatches"
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    spacing: theme.space4

                                    Repeater {
                                        model: [paletteButton.paletteEntry.background,
                                                paletteButton.paletteEntry.accent,
                                                paletteButton.paletteEntry.foreground]

                                        Rectangle {
                                            width: 18
                                            height: 9
                                            radius: theme.radius
                                            color: modelData
                                            border.color: paletteButton.paletteEntry.foreground
                                            border.width: theme.thinBorderWidth
                                        }
                                    }
                                }

                                Label {
                                    objectName: "themePaletteName"
                                    width: parent.width
                                    text: paletteButton.paletteEntry.name
                                    font.family: theme.uiFontFamily
                                    font.pixelSize: 10
                                    font.capitalization: theme.uppercaseLabels ? Font.AllUppercase : Font.MixedCase
                                    color: paletteButton.down || paletteButton.hovered
                                           ? theme.interactionForeground : paletteButton.paletteEntry.foreground
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        onClicked: win.selectPalette(paletteEntry.id)
                    }

                    ScrollBar.vertical: ScrollBar {
                        policy: ScrollBar.AsNeeded
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: theme.space4

                    Label {
                        text: qsTr("Cover art")
                        font.family: theme.uiFontFamily
                        font.pixelSize: 11
                        font.capitalization: theme.uppercaseLabels ? Font.AllUppercase : Font.MixedCase
                        color: theme.textMuted
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: theme.space8

                        NeoButton {
                            objectName: "coverArtFillButton"
                            buttonVariant: "text"
                            tabStyle: true
                            text: qsTr("Fill (crop)")
                            highlighted: theme.coverArtMode === "fill"
                            Layout.fillWidth: true
                            onClicked: win.saveCoverArtMode("fill")
                        }

                        NeoButton {
                            objectName: "coverArtFitButton"
                            buttonVariant: "text"
                            tabStyle: true
                            text: qsTr("Fit (show whole)")
                            highlighted: theme.coverArtMode === "fit"
                            Layout.fillWidth: true
                            onClicked: win.saveCoverArtMode("fit")
                        }
                    }
                }

                Label {
                    Layout.fillWidth: true
                    text: qsTr("Could not save setting")
                    font.family: theme.uiFontFamily
                    font.pixelSize: 11
                    color: neoPalette.danger
                    visible: win.preferenceSaveError
                }

                Label {
                    Layout.fillWidth: true
                    text: qsTr("Could not save theme choice")
                    font.family: theme.uiFontFamily
                    font.pixelSize: 11
                    color: neoPalette.danger
                    visible: win.themeSaveError
                }

                Label {
                    Layout.fillWidth: true
                    text: backend.library.error
                    font.family: theme.uiFontFamily
                    font.pixelSize: 11
                    color: neoPalette.danger
                    visible: backend.library.error !== ""
                }

                CheckBox {
                    id: showHiddenBooks
                    objectName: "showHiddenBooks"
                    Layout.fillWidth: true
                    text: qsTr("Show hidden books in Library")
                    checked: backend.library.showHidden
                    font.family: theme.uiFontFamily
                    font.pixelSize: 12
                    font.capitalization: theme.uppercaseLabels ? Font.AllUppercase : Font.MixedCase
                    onToggled: backend.library.showHidden = checked
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 96
                    spacing: theme.space8

                    Label {
                        text: qsTr("Hidden books")
                        font.family: theme.uiFontFamily
                        font.pixelSize: 11
                        font.capitalization: theme.uppercaseLabels ? Font.AllUppercase : Font.MixedCase
                        color: theme.textMuted
                    }

                    ListView {
                        id: hiddenBooksList
                        objectName: "hiddenBooksList"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        model: backend.library.hiddenBooks
                        delegate: RowLayout {
                            required property var modelData
                            width: hiddenBooksList.width
                            height: 40
                            Label {
                                Layout.fillWidth: true
                                text: modelData.title
                                font.family: theme.uiFontFamily
                                font.pixelSize: 12
                                color: theme.text
                                elide: Text.ElideRight
                            }
                            NeoButton {
                                text: qsTr("Restore")
                                implicitHeight: 44
                                font.pixelSize: 11
                                buttonVariant: "text"
                                onClicked: backend.library.restoreBook(modelData.folder)
                            }
                        }
                    }
                }

                Label {
                    Layout.fillWidth: true
                    text: backend.library.hiddenBooks.length === 0 ? qsTr("No hidden books") : ""
                    font.family: theme.uiFontFamily
                    font.pixelSize: 11
                    color: theme.textMuted
                    visible: backend.library.hiddenBooks.length === 0
                }

                RowLayout {
                    Layout.fillWidth: true
                    Item { Layout.fillWidth: true }
                    NeoButton {
                        objectName: "themeCancelButton"
                        text: qsTr("Cancel")
                        implicitHeight: 44
                        font.pixelSize: 12
                        onClicked: win.cancelThemeChoice()
                    }
                    NeoButton {
                        objectName: "themeApplyButton"
                        text: qsTr("Apply")
                        buttonVariant: "primary"
                        implicitHeight: 44
                        font.pixelSize: 12
                        onClicked: win.applyThemeChoice()
                    }
                }
            }
        }

        Rectangle {
            objectName: "buttonGalleryPage"
            anchors.fill: parent
            anchors.margins: win.contentMargin
            color: theme.surface
            border.color: theme.border
            border.width: theme.borderWidth
            visible: win.buttonGalleryVisible
            z: 400

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: theme.space16
                spacing: theme.space8

                RowLayout {
                    Layout.fillWidth: true

                    Label {
                        text: qsTr("Button Gallery")
                        font.family: theme.displayFontFamily
                        font.pixelSize: 20
                        font.bold: true
                        color: theme.text
                    }

                    Item { Layout.fillWidth: true }

                    NeoButton {
                        objectName: "buttonGalleryCloseButton"
                        buttonVariant: "toolbar"
                        iconType: "close"
                        text: qsTr("Close")
                        onClicked: win.buttonGalleryVisible = false
                    }
                }

                Label {
                    Layout.fillWidth: true
                    text: qsTr("Variants and interaction states · Ctrl+Shift+F12 to toggle")
                    font.family: theme.uiFontFamily
                    font.pixelSize: 12
                    color: theme.textMuted
                    wrapMode: Text.WordWrap
                }

                GridView {
                    objectName: "buttonGalleryGrid"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    readonly property int columns: width < 600 ? 2 : width < 900 ? 3 : 5
                    cellWidth: Math.floor(width / columns)
                    cellHeight: 112
                    model: win.buttonGalleryItems()

                    delegate: Item {
                        required property var modelData
                        width: GridView.view.cellWidth
                        height: GridView.view.cellHeight

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: theme.space8
                            spacing: theme.space4

                            Label {
                                Layout.fillWidth: true
                                text: modelData.variant + " · " + modelData.state
                                font.family: theme.monoFontFamily
                                font.pixelSize: 10
                                color: theme.textMuted
                                elide: Text.ElideRight
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }

                            NeoButton {
                                Layout.alignment: Qt.AlignHCenter
                                buttonVariant: modelData.variant
                                iconType: modelData.icon
                                text: modelData.variant === "toolbar" ? modelData.label : ""
                                Accessible.name: modelData.label + " " + modelData.state
                                demoState: modelData.state
                                enabled: modelData.state !== "disabled"
                            }
                        }
                    }
                }
            }
        }

        // Help overlay
        Rectangle {
            anchors.centerIn: parent
            width: 400
            height: helpCol.implicitHeight + 40
            color: neoPalette.surface
            radius: theme.largeRadius
            border.color: neoPalette.ink
            border.width: theme.borderWidth
            visible: win.helpVisible
            z: 200

            ColumnLayout {
                id: helpCol
                anchors.fill: parent
                anchors.margins: 20
                spacing: 6

                Label {
                    text: qsTr("Keyboard Shortcuts")
                    font.pixelSize: 18
                    font.bold: true
                    color: neoPalette.ink
                }

                Item { height: 8 }

                Repeater {
                    model: [
                        { key: "Space", desc: qsTr("Play / Pause") },
                        { key: "←", desc: qsTr("Back 10 seconds") },
                        { key: "→", desc: qsTr("Forward 30 seconds") },
                        { key: "P", desc: qsTr("Previous chapter") },
                        { key: "N", desc: qsTr("Next chapter") },
                        { key: "[", desc: qsTr("Slow down") },
                        { key: "]", desc: qsTr("Speed up") },
                        { key: "B", desc: qsTr("Add bookmark") },
                        { key: "S", desc: qsTr("Sleep timer") },
                        { key: "C", desc: qsTr("Chapters") },
                        { key: "M", desc: qsTr("Bookmarks") },
                        { key: "T", desc: qsTr("Settings") },
                        { key: "O", desc: qsTr("Open folder") },
                        { key: "Esc", desc: qsTr("Back / Close") },
                        { key: "?", desc: qsTr("Toggle this help") },
                        { key: "Q", desc: qsTr("Quit") }
                    ]

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        Label {
                            text: modelData.key
                            font.pixelSize: 13
                            font.bold: true
                            color: neoPalette.ink
                            Layout.preferredWidth: 60
                            horizontalAlignment: Text.AlignRight
                        }

                        Label {
                            text: modelData.desc
                            font.pixelSize: 13
                            color: neoPalette.ink
                        }
                    }
                }

                Item { height: 8 }

                NeoButton {
                    objectName: "helpCloseButton"
                    text: qsTr("Close")
                    flat: true
                    font.pixelSize: 12
                    Material.roundedScale: theme.smallRadius
                    Layout.alignment: Qt.AlignRight
                    onClicked: win.helpVisible = false
                }
            }
        }

        // Dim overlay behind popups
        Rectangle {
            anchors.fill: parent
            color: theme.overlayColor
            visible: win.helpVisible || win.bookmarkVisible || win.themePickerVisible
            z: 50

            MouseArea {
                anchors.fill: parent
                onClicked: {
                    win.helpVisible = false
                    audiobookControls.closePopovers()
                    win.bookmarkVisible = false
                    if (win.themePickerVisible)
                        win.cancelThemeChoice()
                }
            }
        }

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 16
            height: errorLabel.implicitHeight + 20
            color: neoPalette.danger
            radius: theme.largeRadius
            visible: win.errorVisible
            z: 300

            Label {
                id: errorLabel
                anchors.fill: parent
                anchors.margins: 10
                text: backend.error
                color: neoPalette.ink
                wrapMode: Text.Wrap
            }
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: theme.space16
            width: Math.min(parent.width - theme.space32, 420)
            height: 56
            color: theme.surface
            border.color: theme.border
            border.width: theme.borderWidth
            radius: theme.radius
            visible: win.lastHiddenFolder !== ""
            z: 310

            RowLayout {
                anchors.fill: parent
                anchors.margins: theme.space8
                spacing: theme.space8
                Label {
                    Layout.fillWidth: true
                    text: qsTr("Removed %1 from Library").arg(win.lastHiddenTitle)
                    color: theme.text
                    font.family: theme.uiFontFamily
                    font.pixelSize: 12
                    elide: Text.ElideRight
                }
                NeoButton {
                    text: qsTr("Undo")
                    implicitHeight: 40
                    font.pixelSize: 12
                    onClicked: win.undoHideBook()
                }
            }
        }
    }
}
