import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material

ComboBox {
    id: control

    leftPadding: 24
    rightPadding: 24
    font.family: theme.uiFontFamily
    font.capitalization: theme.uppercaseLabels ? Font.AllUppercase : Font.MixedCase
    Material.foreground: theme.text

    contentItem: Label {
        objectName: "comboText"
        text: control.displayText
        font: control.font
        color: control.Material.foreground
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }

    indicator: Item {
        objectName: "comboIndicator"
        x: control.width - width
        y: (control.height - height) / 2
        width: 24
        height: 24

        PlayerControlIcon {
            iconType: "chevronDown"
            iconColor: control.Material.foreground
            iconSize: 16
        }
    }

    delegate: NeoButton {
        objectName: "sortOptionDelegate_" + index
        required property int index
        required property var modelData
        width: control.width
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
