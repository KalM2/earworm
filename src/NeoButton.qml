import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material

Button {
    id: control

    property string buttonVariant: "text"
    property string iconType: ""
    property string textObjectName: "buttonText"
    property real iconSize: 20
    property string demoState: ""
    property bool tabStyle: false
    property bool hardShadow: false
    property bool strongBorder: false
    property bool tertiary: buttonVariant === "toolbar"
    property bool compactHardShadow: false
    property bool reducedMotion:
        Qt.styleHints.accessibility.motionPreference === Qt.ReducedMotion
    readonly property string resolvedVariant:
        buttonVariant === "text" && iconOnly ? "square" : buttonVariant
    property bool iconOnly: false
    readonly property bool demoHovered: control.hovered || demoState === "hover"
    readonly property bool demoPressed: control.down || demoState === "pressed"
    readonly property bool demoFocused: control.visualFocus || demoState === "focus"
    readonly property bool demoDisabled: !control.enabled || demoState === "disabled"
    readonly property bool interactionVisible: demoHovered || demoPressed || demoFocused
    readonly property int neoShadowOffset: !control.hardShadow || demoDisabled || demoPressed ? 0
                                             : control.compactHardShadow
                                               ? (demoHovered ? theme.primaryHoverShadowOffset
                                                              : theme.primaryShadowOffset)
                                             : demoHovered ? theme.hoverShadowOffset
                                                           : theme.shadowOffset

    leftPadding: resolvedVariant === "square" ? 0 : 16
    rightPadding: resolvedVariant === "square" ? 0 : 16
    topPadding: 0
    bottomPadding: 0
    implicitWidth: resolvedVariant === "square" ? 48
                   : resolvedVariant === "primary" && iconType !== "" ? 76
                   : contentItem.implicitWidth + leftPadding + rightPadding
    implicitHeight: resolvedVariant === "square" ? 48
                    : resolvedVariant === "primary" && iconType !== "" ? 76 : 44

    transform: Translate {
        objectName: "pressTranslation"
        x: control.demoPressed && !control.reducedMotion ? 2 : 0
        y: control.demoPressed && !control.reducedMotion ? 2 : 0
    }

    Material.roundedScale: theme.smallRadius
    font.family: theme.uiFontFamily
    font.capitalization: theme.uppercaseLabels ? Font.AllUppercase : Font.MixedCase
    Material.foreground: control.demoDisabled ? theme.textMuted
                         : theme.brutalist && (control.demoHovered || control.demoPressed)
                           ? theme.interactionForeground
                         : control.tabStyle && control.highlighted
                           ? theme.brutalist ? theme.interactionForeground : theme.accentForeground
                         : control.resolvedVariant === "primary" || control.highlighted
                           ? theme.accentForeground
                         : theme.foreground

    contentItem: Item {
        objectName: "buttonContent"
        implicitWidth: control.resolvedVariant === "square"
                       ? control.iconSize
                       : control.resolvedVariant === "toolbar"
                         ? actionRow.implicitWidth : buttonLabel.implicitWidth
        implicitHeight: control.resolvedVariant === "square"
                        ? control.iconSize : buttonLabel.implicitHeight

        PlayerControlIcon {
            anchors.centerIn: parent
            iconType: control.iconType
            iconColor: control.Material.foreground
            iconSize: control.iconSize
            visible: control.resolvedVariant === "square"
                     || (control.resolvedVariant === "primary" && control.iconType !== "")
        }

        Row {
            id: actionRow
            objectName: "actionButtonContentRow"
            anchors.centerIn: parent
            spacing: theme.space8
            visible: control.resolvedVariant === "toolbar"

            PlayerControlIcon {
                objectName: "actionButtonIcon"
                iconType: control.iconType
                iconColor: control.Material.foreground
                iconSize: 20
                width: 20
                height: 20
                visible: control.iconType !== ""
            }

            Label {
                objectName: "actionButtonText"
                text: control.text
                color: control.Material.foreground
                font: control.font
                elide: Text.ElideRight
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }

        Label {
            id: buttonLabel
            objectName: control.textObjectName
            anchors.centerIn: parent
            text: control.text
            font: control.font
            color: control.Material.foreground
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            visible: control.resolvedVariant !== "toolbar"
                     && !(control.resolvedVariant === "primary" && control.iconType !== "")
        }
    }

    background: Item {
        clip: false

        Rectangle {
            visible: control.neoShadowOffset > 0
            x: control.neoShadowOffset
            y: control.neoShadowOffset
            width: control.width
            height: control.height
            color: theme.border
            radius: theme.smallRadius
        }

        Rectangle {
            anchors.fill: parent
            color: control.demoDisabled ? theme.surface
                  : theme.brutalist && (control.demoPressed || control.demoHovered)
                    ? theme.interactionBackground
                  : control.tabStyle && control.highlighted
                    ? theme.brutalist ? theme.interactionBackground : theme.accent
                  : control.resolvedVariant === "primary" || control.highlighted
                    ? theme.accent
                  : control.tertiary && !control.interactionVisible ? "transparent"
                  : control.demoHovered || control.demoPressed
                    ? theme.interactionBackground : theme.surface
            border.color: control.demoFocused ? theme.accent : theme.border
            border.width: control.demoFocused ? theme.strongBorderWidth
                          : control.tertiary && !control.interactionVisible ? 0
                          : control.strongBorder ? theme.strongBorderWidth : theme.buttonBorderWidth
            radius: theme.smallRadius
        }
    }
}
