import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

ColumnLayout {
    id: root
    objectName: "playerControlsStack"

    property bool compactLayout: false
    readonly property bool sleepTimerOpen: sleepTimerPopover.opened
    readonly property bool speedPopoverOpen: speedPopover.opened
    signal bookmarkRequested()

    spacing: theme.space16

    function toggleSleepTimer() {
        if (sleepTimerPopover.opened) {
            sleepTimerPopover.close()
        } else {
            speedPopover.close()
            sleepTimerPopover.open()
        }
    }

    function closePopovers() {
        speedPopover.close()
        sleepTimerPopover.close()
    }

    Connections {
        target: backend
        function onViewChanged() {
            if (backend.view !== "player")
                root.closePopovers()
        }
    }

    function speedLabel(speed) {
        const oneDecimal = Math.round(speed * 10) / 10
        return Math.abs(speed - oneDecimal) < 0.001
                ? backend.formatSpeed(speed)
                : speed.toFixed(2) + "x"
    }

    function adjustSpeed(delta) {
        backend.player.speed = Math.round(
            Math.max(0.25, Math.min(4, backend.player.speed + delta)) * 100) / 100
    }

    ColumnLayout {
        objectName: "playerSeekArea"
        Layout.fillWidth: true
        spacing: theme.space8

        Slider {
            id: seekSlider
            objectName: "seekSlider"
            Layout.fillWidth: true
            Layout.preferredHeight: 48
            Accessible.name: qsTr("Playback position")
            from: 0
            to: backend.player.duration > 0 ? backend.player.duration : 1
            value: backend.player.position
            Material.accent: theme.accent
            ToolTip.visible: pressed
            ToolTip.delay: 0
            ToolTip.text: backend.formatDuration(value)

            background: Rectangle {
                x: seekSlider.leftPadding
                y: seekSlider.topPadding + (seekSlider.availableHeight - height) / 2
                width: seekSlider.availableWidth
                height: 8
                color: theme.surface
                border.color: theme.border
                border.width: theme.thinBorderWidth
                radius: theme.smallRadius

                Rectangle {
                    width: seekSlider.visualPosition * parent.width
                    height: parent.height
                    color: theme.accent
                    radius: theme.smallRadius
                }
            }

            handle: Rectangle {
                x: seekSlider.leftPadding + seekSlider.visualPosition * (seekSlider.availableWidth - width)
                y: seekSlider.topPadding + (seekSlider.availableHeight - height) / 2
                width: 28
                height: 28
                color: theme.accent
                border.color: theme.border
                border.width: theme.borderWidth
                radius: theme.smallRadius
            }

            onMoved: backend.player.seekTo(value)
        }

        RowLayout {
            Layout.fillWidth: true

            Label {
                text: backend.formatDuration(backend.player.position)
                font.family: theme.monoFontFamily
                font.pixelSize: 12
                color: theme.textMuted
            }

            Item { Layout.fillWidth: true }

            Label {
                text: qsTr("%1 remaining").arg(backend.formatDuration(root.remainingAtSpeed(
                    backend.player.duration, backend.player.position, backend.player.speed)))
                font.family: theme.monoFontFamily
                font.pixelSize: 12
                color: theme.textMuted
            }
        }
    }

    RowLayout {
        objectName: "playerControls"
        Layout.alignment: Qt.AlignHCenter
        spacing: root.compactLayout ? theme.space8 : theme.space16

        NeoButton {
            objectName: "rewindButton"
            buttonVariant: "square"
            iconType: "rewind30"
            Accessible.name: qsTr("Back 30 seconds")
            onClicked: backend.player.skipBackward(30)
            ToolTip.visible: hovered || activeFocus
            ToolTip.text: qsTr("Back 30 seconds")
        }

        NeoButton {
            objectName: "rewind10Button"
            buttonVariant: "square"
            iconType: "rewind10"
            Accessible.name: qsTr("Back 10 seconds")
            onClicked: backend.player.skipBackward(10)
            ToolTip.visible: hovered || activeFocus
            ToolTip.text: qsTr("Back 10 seconds")
        }

        NeoButton {
            id: playbackButton
            objectName: "playbackButton"
            text: ""
            buttonVariant: "primary"
            iconType: backend.player.playing ? "pause" : "play"
            iconSize: 32
            hardShadow: true
            compactHardShadow: true
            strongBorder: true
            Accessible.name: backend.player.playing ? qsTr("Pause") : qsTr("Play")
            onClicked: backend.player.togglePlayPause()
            ToolTip.visible: hovered || activeFocus
            ToolTip.text: backend.player.playing ? qsTr("Pause (Space)") : qsTr("Play (Space)")
        }

        NeoButton {
            objectName: "forward10Button"
            buttonVariant: "square"
            iconType: "forward10"
            Accessible.name: qsTr("Forward 10 seconds")
            onClicked: backend.player.skipForward(10)
            ToolTip.visible: hovered || activeFocus
            ToolTip.text: qsTr("Forward 10 seconds")
        }

        NeoButton {
            objectName: "forwardButton"
            buttonVariant: "square"
            iconType: "forward30"
            Accessible.name: qsTr("Forward 30 seconds")
            onClicked: backend.player.skipForward(30)
            ToolTip.visible: hovered || activeFocus
            ToolTip.text: qsTr("Forward 30 seconds")
        }
    }

    Flow {
        objectName: "playerActionBar"
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignHCenter
        spacing: root.compactLayout ? theme.space4 : theme.space8

        NeoButton {
            id: speedButton
            objectName: "speedButton"
            buttonVariant: "toolbar"
            iconType: "speed"
            text: root.speedLabel(backend.player.speed)
            implicitHeight: 44
            Accessible.name: qsTr("Playback speed %1").arg(text)
            ToolTip.visible: hovered || activeFocus
            ToolTip.text: qsTr("Playback speed")
            onClicked: {
                sleepTimerPopover.close()
                speedPopover.open()
            }
        }

        NeoButton {
            id: sleepTimerButton
            objectName: "sleepTimerActionButton"
            buttonVariant: "toolbar"
            iconType: "sleep"
            text: backend.sleepTimer.active
                  ? qsTr("Sleep · %1").arg(backend.formatDuration(backend.sleepTimer.remainingSeconds * 1000))
                  : qsTr("Sleep Timer")
            implicitHeight: 44
            Accessible.name: qsTr("Sleep Timer")
            ToolTip.visible: hovered || activeFocus
            ToolTip.text: qsTr("Sleep timer (S)")
            onClicked: root.toggleSleepTimer()
        }

        NeoButton {
            objectName: "bookmarkActionButton"
            buttonVariant: "toolbar"
            iconType: "bookmark"
            text: qsTr("Bookmark")
            implicitHeight: 44
            Accessible.name: qsTr("Add bookmark")
            ToolTip.visible: hovered || activeFocus
            ToolTip.text: qsTr("Add bookmark (B)")
            onClicked: root.bookmarkRequested()
        }

        NeoButton {
            objectName: "chaptersActionButton"
            buttonVariant: "toolbar"
            iconType: "chapters"
            text: backend.currentBook && backend.currentBook.usesPartNumbering
                  ? qsTr("Parts") : qsTr("Chapters")
            implicitHeight: 44
            Accessible.name: text
            visible: backend.currentBook
                     && (backend.currentBook.usesPartNumbering
                         || backend.currentBook.hasNamedChapters)
            ToolTip.visible: hovered || activeFocus
            ToolTip.text: Accessible.name
            onClicked: backend.setView("chapters")
        }
    }

    Popup {
        id: speedPopover
        objectName: "speedPopover"
        parent: Overlay.overlay
        width: parent ? Math.min(300, parent.width - 16) : 300
        height: speedPopoverLayout.implicitHeight + 32
        padding: 16
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        x: parent ? Math.max(8, Math.min(parent.width - width - 8,
            speedButton.mapToItem(parent, 0, speedButton.height).x)) : 8
        y: parent ? Math.max(8, Math.min(parent.height - height - 8,
            speedButton.mapToItem(parent, 0, speedButton.height + theme.space8).y)) : 8

        background: Item {
            Rectangle {
                visible: theme.shadowOffset > 0
                x: theme.shadowOffset
                y: theme.shadowOffset
                width: parent.width - theme.shadowOffset
                height: parent.height - theme.shadowOffset
                color: theme.border
                radius: theme.smallRadius
            }

            Rectangle {
                anchors.fill: parent
                anchors.rightMargin: theme.shadowOffset
                anchors.bottomMargin: theme.shadowOffset
                color: theme.surface
                border.color: theme.border
                border.width: theme.borderWidth
                radius: theme.smallRadius
            }
        }

        ColumnLayout {
            id: speedPopoverLayout
            width: parent.availableWidth
            spacing: theme.space8

            RowLayout {
                Layout.fillWidth: true

                Label {
                    text: qsTr("Playback speed")
                    color: theme.text
                    font.pixelSize: 16
                    font.bold: true
                }

                Item { Layout.fillWidth: true }

                Label {
                    text: root.speedLabel(backend.player.speed)
                    color: theme.textMuted
                    font.pixelSize: 14
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 3
                rowSpacing: theme.space8
                columnSpacing: theme.space8

                Repeater {
                    model: [0.75, 1.0, 1.25, 1.5, 1.75, 2.0]

                    NeoButton {
                        objectName: "speedPreset_" + String(modelData).replace(".", "_")
                        text: backend.formatSpeed(modelData)
                        highlighted: Math.abs(backend.player.speed - modelData) < 0.001
                        hardShadow: false
                        Layout.fillWidth: true
                        Layout.preferredHeight: 44
                        Accessible.name: qsTr("Set speed to %1").arg(text)
                        onClicked: {
                            backend.player.speed = modelData
                            speedPopover.close()
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: theme.space8

                Label {
                    text: qsTr("Fine adjust")
                    color: theme.textMuted
                    font.pixelSize: 12
                    Layout.fillWidth: true
                }

                NeoButton {
                    objectName: "speedDownFineButton"
                    buttonVariant: "toolbar"
                    iconType: "minus"
                    text: "0.05"
                    implicitHeight: 44
                    Accessible.name: qsTr("Decrease speed by 0.05")
                    onClicked: root.adjustSpeed(-0.05)
                }

                NeoButton {
                    objectName: "speedUpFineButton"
                    buttonVariant: "toolbar"
                    iconType: "plus"
                    text: "0.05"
                    implicitHeight: 44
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
        width: parent ? Math.min(320, parent.width - 16) : 320
        height: sleepTimerPopoverLayout.implicitHeight + 32
        padding: 16
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        x: parent ? Math.max(8, Math.min(parent.width - width - 8,
            sleepTimerButton.mapToItem(parent, 0, sleepTimerButton.height).x)) : 8
        y: parent ? Math.max(8, Math.min(parent.height - height - 8,
            sleepTimerButton.mapToItem(parent, 0, sleepTimerButton.height + theme.space8).y)) : 8

        background: Item {
            Rectangle {
                visible: theme.shadowOffset > 0
                x: theme.shadowOffset
                y: theme.shadowOffset
                width: parent.width - theme.shadowOffset
                height: parent.height - theme.shadowOffset
                color: theme.border
                radius: theme.smallRadius
            }

            Rectangle {
                anchors.fill: parent
                anchors.rightMargin: theme.shadowOffset
                anchors.bottomMargin: theme.shadowOffset
                color: theme.surface
                border.color: theme.border
                border.width: theme.borderWidth
                radius: theme.smallRadius
            }
        }

        ColumnLayout {
            id: sleepTimerPopoverLayout
            width: parent.availableWidth
            spacing: theme.space8

            Label {
                text: qsTr("Sleep Timer")
                color: theme.text
                font.pixelSize: 16
                font.bold: true
            }

            Label {
                text: backend.sleepTimer.active
                      ? qsTr("Time remaining: %1").arg(
                            backend.formatDuration(backend.sleepTimer.remainingSeconds * 1000))
                      : qsTr("Set a timer to pause playback")
                color: theme.textMuted
                font.pixelSize: 12
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                rowSpacing: theme.space8
                columnSpacing: theme.space8

                Repeater {
                    model: [5, 10, 15, 30, 45, 60]

                    NeoButton {
                        objectName: "sleepTimerPreset_" + modelData
                        text: qsTr("%1 min").arg(modelData)
                        hardShadow: false
                        Layout.fillWidth: true
                        Layout.preferredHeight: 44
                        onClicked: {
                            backend.sleepTimer.start(modelData)
                            sleepTimerPopover.close()
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: theme.space8
                visible: backend.sleepTimer.active

                NeoButton {
                    buttonVariant: "toolbar"
                    iconType: "plus"
                    text: qsTr("5 min")
                    implicitHeight: 44
                    Accessible.name: qsTr("Add five minutes")
                    onClicked: backend.sleepTimer.addMinutes(5)
                }

                NeoButton {
                    text: qsTr("Cancel Timer")
                    hardShadow: false
                    implicitHeight: 44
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
