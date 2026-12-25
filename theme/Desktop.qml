import QtQuick
import QtCore

Rectangle {
    id: root
    property var theme: ({})
    readonly property color accent: theme.accent || "#88c0d0"
    readonly property color warm: theme.orange || "#ebcb8b"
    readonly property color surface: theme.background || "#2e3440"
    property string previous: ""
    color: surface
    Settings {
        id: settings
        location: StandardPaths.writableLocation(StandardPaths.RuntimeLocation) + "/pocket-dashboard-audio/desktop.ini"
    }
    function refresh() {
        settings.sync()
        const raw = settings.value("theme", "{}")
        if (previous === raw) return
        previous = raw
        try { theme = JSON.parse(raw) } catch (e) { theme = {} }
    }
    Component.onCompleted: refresh()
    Timer { interval: 3000; repeat: true; running: root.Window.active; onTriggered: root.refresh() }
    onVisibleChanged: if (visible) refresh()
    Image {
        anchors.fill: parent
        source: root.theme.image ? root.theme.image + "?v=" + root.theme.version : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        sourceSize.width: 1240
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: "#83090b21" }
            GradientStop { position: 0.4; color: "#400b0d27" }
            GradientStop { position: 1; color: "#99060a21" }
        }
    }
}
