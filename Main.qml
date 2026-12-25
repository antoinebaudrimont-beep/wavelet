import QtQuick
import QtQuick.Controls
import "audio"
import "theme"

ApplicationWindow {
    id: shell
    visible: true
    width: 375
    height: 630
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
    header: Row {
        height: 58
        leftPadding: 10
        topPadding: 5
        Outputs {
            id: outputs
            objectName: "outputs"
            width: shell.width - 112
            height: 48
            onChanging: if (shell.activeModule) shell.activeModule.pauseForOutput()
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
