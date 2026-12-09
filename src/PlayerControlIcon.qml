import QtQuick

Item {
    id: root
    objectName: "playerControlIcon"

    property string iconType: ""
    property color iconColor: "black"
    property real iconSize: 24

    implicitWidth: 24
    implicitHeight: 24

    function paths() {
        switch (iconType) {
        case "previous":
            return '<path d="M6 5v14M18 5l-8 7 8 7"/>'
        case "next":
            return '<path d="M18 5v14M6 5l8 7-8 7"/>'
        case "rewind":
        case "rewind10":
        case "rewind30":
            return '<path d="M9 6 4 10l5 4M4 10h8a6 6 0 1 1-5.8 7"/>'
                + (iconType === "rewind10"
                   ? '<text x="12" y="21" fill="' + iconColor + '" stroke="none" font-size="6" font-family="sans-serif" font-weight="700">10</text>'
                   : iconType === "rewind30"
                     ? '<text x="12" y="21" fill="' + iconColor + '" stroke="none" font-size="6" font-family="sans-serif" font-weight="700">30</text>'
                     : "")
        case "forward":
        case "forward10":
        case "forward30":
            return '<path d="m15 6 5 4-5 4m5-4h-8a6 6 0 1 0 5.8 7"/>'
                + (iconType === "forward10"
                   ? '<text x="12" y="21" fill="' + iconColor + '" stroke="none" font-size="6" font-family="sans-serif" font-weight="700">10</text>'
                   : iconType === "forward30"
                     ? '<text x="12" y="21" fill="' + iconColor + '" stroke="none" font-size="6" font-family="sans-serif" font-weight="700">30</text>'
                     : "")
        case "play":
            return '<path d="m8 5 11 7-11 7z"/>'
        case "pause":
            return '<path d="M9 6v12M15 6v12"/>'
        case "minus":
            return '<path d="M6 12h12"/>'
        case "plus":
            return '<path d="M6 12h12M12 6v12"/>'
        case "library":
            return '<path d="M10 6 4 12l6 6M4 12h11a5 5 0 0 1 5 5"/>'
        case "back":
            return '<path d="m15 18-6-6 6-6M9 12h11"/>'
        case "check":
            return '<path d="m5 12 4 4L19 6"/>'
        case "settings":
            return '<circle cx="12" cy="12" r="3"/><path d="M19.4 15a1.7 1.7 0 0 0 .3 1.9l.1.1-1.8 1.8-.1-.1a1.7 1.7 0 0 0-1.9-.3 1.7 1.7 0 0 0-1 1.5v.1h-2.6v-.1a1.7 1.7 0 0 0-1-1.5 1.7 1.7 0 0 0-1.9.3l-.1.1-1.8-1.8.1-.1A1.7 1.7 0 0 0 8 15a1.7 1.7 0 0 0-1.5-1H6.4v-2.6h.1a1.7 1.7 0 0 0 1.5-1 1.7 1.7 0 0 0-.3-1.9l-.1-.1 1.8-1.8.1.1a1.7 1.7 0 0 0 1.9.3 1.7 1.7 0 0 0 1-1.5v-.1H15v.1a1.7 1.7 0 0 0 1 1.5 1.7 1.7 0 0 0 1.9-.3l.1-.1 1.8 1.8-.1.1a1.7 1.7 0 0 0-.3 1.9 1.7 1.7 0 0 0 1.5 1h.1V14h-.1a1.7 1.7 0 0 0-1.5 1z"/>'
        case "bookmark":
            return '<path d="M6 4h12v17l-6-4-6 4z"/>'
        case "bookmarks":
            return '<path d="M4 6h10v15l-5-3-5 3zM10 3h10v15"/>'
        case "chapters":
            return '<path d="M9 6h10M9 12h10M9 18h10"/><circle cx="5" cy="6" r=".7" fill="' + iconColor + '"/><circle cx="5" cy="12" r=".7" fill="' + iconColor + '"/><circle cx="5" cy="18" r=".7" fill="' + iconColor + '"/>'
        case "sleep":
            return '<circle cx="12" cy="13" r="8"/><path d="M12 9v4l3 2M10 2h4"/>'
        case "speed":
            return '<path d="M4 17a9 9 0 1 1 16 0M12 13l4-5"/><circle cx="12" cy="13" r="1"/>'
        case "close":
            return '<path d="m6 6 12 12M18 6 6 18"/>'
        case "more":
            return '<circle cx="5" cy="12" r="1" fill="' + iconColor + '"/><circle cx="12" cy="12" r="1" fill="' + iconColor + '"/><circle cx="19" cy="12" r="1" fill="' + iconColor + '"/>'
        case "chevronDown":
            return '<path d="m6 9 6 6 6-6"/>'
        default:
            return ""
        }
    }

    function svgSource() {
        const svg = '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="'
                + iconColor + '" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">'
                + paths() + '</svg>'
        return "data:image/svg+xml," + encodeURIComponent(svg)
    }

    Image {
        objectName: "playerControlIconImage"
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: root.iconType === "play" ? root.iconSize * 0.08 : 0
        width: root.iconSize
        height: root.iconSize
        source: root.svgSource()
        sourceSize.width: 24
        sourceSize.height: 24
        fillMode: Image.PreserveAspectFit
        smooth: true
        Accessible.ignored: true
    }
}
