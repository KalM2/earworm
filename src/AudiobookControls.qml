import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: root
    objectName: "playerControlsStack"

    property bool compactLayout: false
    readonly property bool sleepTimerOpen: sleepTimerPopover.opened
    readonly property bool speedPopoverOpen: speedPopover.opened
    signal bookmarkRequested()

    spacing: theme.spaceLG

    function toggleSleepTimer() {
        speedPopover.close()
        sleepTimerPopover.opened ? sleepTimerPopover.close() : sleepTimerPopover.open()
    }

    function closePopovers() {
        speedPopover.close()
        sleepTimerPopover.close()
    }

    function speedLabel(speed) {
        const oneDecimal = Math.round(speed * 10) / 10
        return Math.abs(speed - oneDecimal) < 0.001
                ? backend.formatSpeed(speed) : speed.toFixed(2) + "x"
    }

    function adjustSpeed(delta) {
        backend.player.speed = Math.round(Math.max(0.25, Math.min(4,
            backend.player.speed + delta)) * 100) / 100
    }

    Connections {
        target: backend
        function onViewChanged() {
            if (backend.view !== "player")
                root.closePopovers()
        }
    }

    ColumnLayout {
        objectName: "playerSeekArea"
        Layout.fillWidth: true
        spacing: theme.spaceXS

        Slider {
            id: seekSlider
            objectName: "seekSlider"
            Layout.fillWidth: true
            Layout.preferredHeight: 36
            Accessible.name: qsTr("Playback position")
            from: 0
            to: backend.player.duration > 0 ? backend.player.duration : 1
            value: backend.player.position
            ToolTip.visible: pressed
            ToolTip.delay: 0
            ToolTip.text: backend.formatDuration(value)
            background: Rectangle {
                x: seekSlider.leftPadding
                y: seekSlider.topPadding + (seekSlider.availableHeight - height) / 2
                width: seekSlider.availableWidth
                height: 5
                color: theme.border
                radius: height / 2
                Rectangle {
                    width: seekSlider.visualPosition * parent.width
                    height: parent.height
                    color: theme.accent
                    radius: parent.radius
                }
            }
            handle: Rectangle {
                x: seekSlider.leftPadding + seekSlider.visualPosition * (seekSlider.availableWidth - width)
                y: seekSlider.topPadding + (seekSlider.availableHeight - height) / 2
                width: 16
                height: 16
                color: theme.surface
                border.color: theme.accent
                border.width: seekSlider.activeFocus || seekSlider.pressed ? 3 : 2
                radius: width / 2
            }
            onMoved: backend.player.seekTo(value)
        }

        RowLayout {
            Layout.fillWidth: true
            Label {
                text: backend.formatDuration(backend.player.position)
                font.family: theme.monoFontFamily
                font.pixelSize: theme.textSmall
                color: theme.muted
            }
            Item { Layout.fillWidth: true }
            Label {
                text: qsTr("%1 remaining").arg(backend.formatDuration(root.remainingAtSpeed(
                    backend.player.duration, backend.player.position, backend.player.speed)))
                font.family: theme.monoFontFamily
                font.pixelSize: theme.textSmall
                color: theme.muted
            }
        }
    }

    RowLayout {
        objectName: "playerControls"
        Layout.alignment: Qt.AlignHCenter
        spacing: root.compactLayout ? theme.spaceSM : theme.spaceMD

        QuietButton {
            objectName: "rewindButton"
            buttonVariant: "square"
            iconType: "rewind30"
            Accessible.name: qsTr("Back 30 seconds")
            onClicked: backend.player.skipBackward(30)
        }
        QuietButton {
            objectName: "rewind10Button"
            buttonVariant: "square"
            iconType: "rewind10"
            Accessible.name: qsTr("Back 10 seconds")
            onClicked: backend.player.skipBackward(10)
        }
        QuietButton {
            id: playbackButton
            objectName: "playbackButton"
            buttonVariant: "primary"
            iconType: backend.player.playing ? "pause" : "play"
            iconSize: 27
            implicitWidth: 62
            implicitHeight: 54
            Accessible.name: backend.player.playing ? qsTr("Pause") : qsTr("Play")
            onClicked: backend.player.togglePlayPause()
        }
        QuietButton {
            objectName: "forward10Button"
            buttonVariant: "square"
            iconType: "forward10"
            Accessible.name: qsTr("Forward 10 seconds")
            onClicked: backend.player.skipForward(10)
        }
        QuietButton {
            objectName: "forwardButton"
            buttonVariant: "square"
            iconType: "forward30"
            Accessible.name: qsTr("Forward 30 seconds")
            onClicked: backend.player.skipForward(30)
        }
    }

    Flow {
        objectName: "playerActionBar"
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignHCenter
        spacing: theme.spaceXS

        QuietButton {
            id: speedButton
            objectName: "speedButton"
            buttonVariant: "toolbar"
            iconType: "speed"
            text: root.speedLabel(backend.player.speed)
            Accessible.name: qsTr("Playback speed %1").arg(text)
            onClicked: {
                sleepTimerPopover.close()
                speedPopover.open()
            }
        }
        QuietButton {
            id: sleepTimerButton
            objectName: "sleepTimerActionButton"
            buttonVariant: "toolbar"
            iconType: "sleep"
            text: backend.sleepTimer.active
                  ? qsTr("Sleep · %1").arg(backend.formatDuration(backend.sleepTimer.remainingSeconds * 1000))
                  : qsTr("Sleep timer")
            Accessible.name: qsTr("Sleep Timer")
            onClicked: root.toggleSleepTimer()
        }
        QuietButton {
            objectName: "bookmarkActionButton"
            buttonVariant: "toolbar"
            iconType: "bookmark"
            text: qsTr("Bookmark")
            Accessible.name: qsTr("Add bookmark")
            onClicked: root.bookmarkRequested()
        }
        QuietButton {
            objectName: "chaptersActionButton"
            buttonVariant: "toolbar"
            iconType: "chapters"
            text: backend.currentBook && backend.currentBook.usesPartNumbering
                  ? qsTr("Parts") : qsTr("Chapters")
            visible: backend.currentBook
                     && (backend.currentBook.usesPartNumbering
                         || backend.currentBook.hasNamedChapters)
            Accessible.name: text
            onClicked: backend.setView("chapters")
        }
    }

    Popup {
        id: speedPopover
        objectName: "speedPopover"
        parent: Overlay.overlay
        width: parent ? Math.min(300, parent.width - 24) : 300
        height: speedLayout.implicitHeight + theme.space2XL
        padding: theme.spaceLG
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        x: parent ? Math.max(theme.spaceMD, Math.min(parent.width - width - theme.spaceMD,
            speedButton.mapToItem(parent, 0, speedButton.height).x)) : 12
        y: parent ? Math.max(theme.spaceMD, Math.min(parent.height - height - theme.spaceMD,
            speedButton.mapToItem(parent, 0, speedButton.height + theme.spaceSM).y)) : 12
        background: Rectangle {
            color: theme.surface
            border.color: theme.border
            border.width: 1
            radius: theme.largeRadius
        }

        ColumnLayout {
            id: speedLayout
            width: parent.availableWidth
            spacing: theme.spaceMD
            RowLayout {
                Layout.fillWidth: true
                Label {
                    text: qsTr("Playback speed")
                    color: theme.foreground
                    font.pixelSize: theme.textSection
                    font.weight: Font.DemiBold
                }
                Item { Layout.fillWidth: true }
                Label {
                    text: root.speedLabel(backend.player.speed)
                    color: theme.accent
                    font.pixelSize: theme.textBody
                    font.weight: Font.DemiBold
                }
            }
            GridLayout {
                Layout.fillWidth: true
                columns: 3
                rowSpacing: theme.spaceXS
                columnSpacing: theme.spaceXS
                Repeater {
                    model: [0.75, 1.0, 1.25, 1.5, 1.75, 2.0]
                    QuietButton {
                        objectName: "speedPreset_" + String(modelData).replace(".", "_")
                        text: backend.formatSpeed(modelData)
                        highlighted: Math.abs(backend.player.speed - modelData) < 0.001
                        Layout.fillWidth: true
                        onClicked: {
                            backend.player.speed = modelData
                            speedPopover.close()
                        }
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Label {
                    text: qsTr("Fine adjust")
                    color: theme.muted
                    font.pixelSize: theme.textSmall
                    Layout.fillWidth: true
                }
                QuietButton {
                    objectName: "speedDownFineButton"
                    buttonVariant: "toolbar"
                    iconType: "minus"
                    text: "0.05"
                    Accessible.name: qsTr("Decrease speed by 0.05")
                    onClicked: root.adjustSpeed(-0.05)
                }
                QuietButton {
                    objectName: "speedUpFineButton"
                    buttonVariant: "toolbar"
                    iconType: "plus"
                    text: "0.05"
                    Accessible.name: qsTr("Increase speed by 0.05")
                    onClicked: root.adjustSpeed(0.05)
                }
            }
        }
    }

    Popup {
        id: sleepTimerPopover
        objectName: "sleepTimerPopover"
        parent: Overlay.overlay
        width: parent ? Math.min(320, parent.width - 24) : 320
        height: sleepLayout.implicitHeight + theme.space2XL
        padding: theme.spaceLG
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        x: parent ? Math.max(theme.spaceMD, Math.min(parent.width - width - theme.spaceMD,
            sleepTimerButton.mapToItem(parent, 0, sleepTimerButton.height).x)) : 12
        y: parent ? Math.max(theme.spaceMD, Math.min(parent.height - height - theme.spaceMD,
            sleepTimerButton.mapToItem(parent, 0, sleepTimerButton.height + theme.spaceSM).y)) : 12
        background: Rectangle {
            color: theme.surface
            border.color: theme.border
            border.width: 1
            radius: theme.largeRadius
        }

        ColumnLayout {
            id: sleepLayout
            width: parent.availableWidth
            spacing: theme.spaceMD
            Label {
                text: qsTr("Sleep timer")
                color: theme.foreground
                font.pixelSize: theme.textSection
                font.weight: Font.DemiBold
            }
            Label {
                text: backend.sleepTimer.active
                      ? qsTr("Time remaining: %1").arg(
                            backend.formatDuration(backend.sleepTimer.remainingSeconds * 1000))
                      : qsTr("Pause playback after a little while.")
                color: theme.muted
                font.pixelSize: theme.textSmall
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
            }
            GridLayout {
                Layout.fillWidth: true
                columns: 2
                rowSpacing: theme.spaceXS
                columnSpacing: theme.spaceXS
                Repeater {
                    model: [5, 10, 15, 30, 45, 60]
                    QuietButton {
                        objectName: "sleepTimerPreset_" + modelData
                        text: qsTr("%1 min").arg(modelData)
                        Layout.fillWidth: true
                        onClicked: {
                            backend.sleepTimer.start(modelData)
                            sleepTimerPopover.close()
                        }
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                visible: backend.sleepTimer.active
                QuietButton {
                    buttonVariant: "toolbar"
                    iconType: "plus"
                    text: qsTr("5 min")
                    Accessible.name: qsTr("Add five minutes")
                    onClicked: backend.sleepTimer.addMinutes(5)
                }
                Item { Layout.fillWidth: true }
                QuietButton {
                    text: qsTr("Cancel timer")
                    onClicked: {
                        backend.sleepTimer.stop()
                        sleepTimerPopover.close()
                    }
                }
            }
        }
    }

    function remainingAtSpeed(totalMs, positionMs, speed) {
        return Math.ceil(Math.max(0, totalMs - positionMs) / Math.max(0.01, speed))
    }
}
