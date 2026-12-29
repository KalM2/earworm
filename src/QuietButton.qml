import QtQuick
import QtQuick.Controls

Button {
    id: control

    property string buttonVariant: "text"
    property string iconType: ""
    property string textObjectName: "buttonText"
    property real iconSize: 19
    property bool tabStyle: false
    property bool tertiary: buttonVariant === "toolbar"
    property bool strongBorder: false
    property bool hardShadow: false
    property bool compactHardShadow: false
    property bool reducedMotion: true
    property string demoState: ""
    readonly property bool iconOnly: buttonVariant === "square"
    readonly property color labelColor: !enabled ? theme.muted
        : buttonVariant === "primary" ? theme.accentForeground
        : tabStyle && highlighted ? theme.accent
        : theme.foreground

    leftPadding: iconOnly ? 0 : theme.spaceMD
    rightPadding: iconOnly ? 0 : theme.spaceMD
    topPadding: 0
    bottomPadding: 0
    implicitWidth: iconOnly ? 44 : contentItem.implicitWidth + leftPadding + rightPadding
    implicitHeight: 44
    font.family: theme.uiFontFamily
    font.pixelSize: theme.textSmall
    font.weight: Font.Medium
    Accessible.role: Accessible.Button

    contentItem: Item {
        objectName: "buttonContent"
        implicitWidth: control.iconOnly ? 24
                       : control.iconType !== "" ? actionRow.implicitWidth
                       : buttonLabel.implicitWidth
        implicitHeight: 22

        PlayerControlIcon {
            anchors.centerIn: parent
            iconType: control.iconType
            iconColor: control.labelColor
            iconSize: control.iconSize
            visible: control.iconOnly
        }

        Row {
            id: actionRow
            objectName: "actionButtonContentRow"
            anchors.centerIn: parent
            spacing: 8
            visible: !control.iconOnly && control.iconType !== ""

            PlayerControlIcon {
                objectName: "actionButtonIcon"
                width: 20
                height: 20
                iconType: control.iconType
                iconColor: control.labelColor
                iconSize: 19
                visible: control.iconType !== ""
            }

            Label {
                objectName: "actionButtonText"
                text: control.text
                color: control.labelColor
                font: control.font
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
                horizontalAlignment: Text.AlignHCenter
            }
        }

        Label {
            id: buttonLabel
            objectName: control.textObjectName
            anchors.centerIn: parent
            text: control.text
            color: control.labelColor
            font: control.font
            elide: Text.ElideRight
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
            visible: control.iconType === "" && !control.iconOnly
        }
    }

    background: Rectangle {
        color: !control.enabled ? theme.background
            : control.buttonVariant === "primary" && control.down ? Qt.darker(theme.accent, 1.12)
            : control.buttonVariant === "primary" ? theme.accent
            : control.down ? theme.border
            : control.highlighted ? Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, 0.1)
            : control.hovered ? Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.045)
            : "transparent"
        border.color: control.activeFocus ? theme.accent
                      : control.buttonVariant === "primary" || control.tertiary || control.tabStyle
                        ? "transparent" : theme.border
        border.width: control.activeFocus ? 2
                      : control.buttonVariant === "primary" || control.tertiary || control.tabStyle ? 0 : 1
        radius: control.buttonVariant === "primary" ? theme.smallRadius : theme.smallRadius
    }
}
