import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material

ComboBox {
    id: control

    leftPadding: 12
    rightPadding: 34
    implicitHeight: 42
    font.family: theme.uiFontFamily
    font.pixelSize: theme.textSmall
    Material.foreground: enabled ? theme.foreground : theme.muted

    contentItem: Label {
        objectName: "comboText"
        text: control.displayText
        font: control.font
        color: control.Material.foreground
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }

    indicator: Item {
        objectName: "comboIndicator"
        x: control.width - width - 8
        y: (control.height - height) / 2
        width: 20
        height: 20
        PlayerControlIcon {
            anchors.centerIn: parent
            iconType: "chevronDown"
            iconColor: control.Material.foreground
            iconSize: 15
        }
    }

    background: Rectangle {
        color: control.enabled ? theme.surface : theme.background
        border.color: control.activeFocus ? theme.accent
            : control.hovered ? theme.muted : theme.border
        border.width: control.activeFocus ? 2 : 1
        radius: theme.smallRadius
    }

    popup.background: Rectangle {
        color: theme.surface
        border.color: theme.border
        border.width: 1
        radius: theme.smallRadius
    }

    delegate: QuietButton {
        objectName: "sortOptionDelegate_" + index
        required property int index
        required property var modelData
        width: control.width - 2
        text: modelData
        highlighted: control.highlightedIndex === index
        buttonVariant: "text"
        textObjectName: "sortOptionText"
        font: control.font
        Accessible.name: String(modelData)
        onClicked: {
            control.currentIndex = index
            control.activated(index)
            control.popup.close()
        }
    }
}
