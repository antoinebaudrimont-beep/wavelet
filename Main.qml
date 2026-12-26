import QtQuick
import QtQuick.Controls
import "audio"
import "theme"

ApplicationWindow {
    id: shell
    flags: Qt.Window | Qt.FramelessWindowHint
    Component.onCompleted: updateWindowState()
    onImmersiveChanged: if (visible) updateWindowState()
    function updateWindowState() {
        if (immersive) {
            showFullScreen()
        } else {
            // On Wayland a direct switch asks to maximize before leaving
            // full screen. labwc ignores that request while still full screen.
            if (visibility === Window.FullScreen) showNormal()
            showMaximized()
        }
    }
    minimumWidth: 300
    minimumHeight: 300
    title: qsTr("Pocket Dashboard")
    color: "#2e3440"
    font.family: "Noto Sans"
    palette.windowText: "#eceff4"
    palette.text: "#eceff4"
    palette.highlight: desktop.accent
    palette.highlightedText: "#15182e"
    background: Desktop { id: desktop; objectName: "desktop" }
    readonly property var activeModule: module.item
    readonly property bool immersive: !!activeModule && activeModule.nowPlaying
    header: Row {
        height: 58
        leftPadding: 10
        topPadding: 5
        Outputs {
            id: outputs
            surfaceColor: desktop.surface
            objectName: "outputs"
            width: shell.width - (shell.immersive ? 158 : 112)
            height: 48
            onChanging: if (shell.activeModule) shell.activeModule.pauseForOutput()
        }
        IconKey {
            visible: shell.immersive
            symbol: shell.activeModule && shell.activeModule.clockMode ? "expand" : "clock"
            Accessible.name: symbol === "clock" ? qsTr("Clock") : qsTr("Now playing")
            onClicked: shell.activeModule.setView(symbol === "clock" ? "clock" : "player")
        }
        IconKey {
            objectName: "switchView"
            symbol: shell.activeModule && shell.activeModule.nowPlaying ? "list" : "expand"
            Accessible.name: symbol === "list" ? qsTr("Station library") : qsTr("Now playing")
            onClicked: if (shell.activeModule) shell.activeModule.switchView()
        }
        IconKey {
            symbol: "close"
            Accessible.name: qsTr("Quit")
            onClicked: shell.close()
        }
    }
    Loader {
        id: module
        objectName: "module"
        anchors.fill: parent
        source: "radio/Radio.qml"
        onLoaded: {
            shell.activeModule.routing = outputs
            shell.activeModule.desktop = desktop
        }
    }
    Label {
        anchors.centerIn: parent
        visible: module.status === Loader.Error
        text: qsTr("Radio unavailable. Check Qt Multimedia.")
    }
    onClosing: if (activeModule) activeModule.shutdown()
    Shortcut { sequences: [StandardKey.Quit]; onActivated: shell.close() }
}
