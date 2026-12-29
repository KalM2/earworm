import QtQuick

Item {
    id: root
    objectName: "playerControlIcon"

    property string iconType: ""
    property color iconColor: "black"
    property real iconSize: 24

    implicitWidth: 24
    implicitHeight: 24

    function iconSource() {
        const name = iconType === "rewind" ? "rewind30"
                   : iconType === "forward" ? "forward30" : iconType
        return name.length > 0
            ? "image://earworm-icons/" + name + "?color="
                + encodeURIComponent(String(iconColor))
            : ""
    }

    Image {
        objectName: "playerControlIconImage"
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: root.iconType === "play" ? root.iconSize * 0.08 : 0
        width: root.iconSize
        height: root.iconSize
        source: root.iconSource()
        sourceSize.width: 24
        sourceSize.height: 24
        fillMode: Image.PreserveAspectFit
        smooth: true
        Accessible.ignored: true
    }
}
