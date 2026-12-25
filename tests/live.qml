import QtQuick
import ".."

Main {
    id: win
    readonly property var page: activeModule
    readonly property var radio: page.children.find(x => x.objectName === "playback")
    property int switches: 0
    property int playingTicks: 0
    property bool measured: false
    readonly property bool soak: Qt.application.arguments.includes("--soak")
    readonly property bool outage: Qt.application.arguments.includes("--watchdog")
    Component.onCompleted: {
        const base = Qt.application.arguments[Qt.application.arguments.length-1]
        if (!/^http:\/\/127\.0\.0\.1:[0-9]+$/.test(base)) { Qt.exit(2); return }
        radio.muted = true
        radio.volume = 0
        if (outage) switches = 12
        page.stations = ["/one","/two"].map(s => ({name:s, url:base+s}))
        page.selected = 0
        Qt.callLater(() => page.toggle())
    }
    Timer {
        repeat: true; running: true; interval: 180
        onTriggered: {
            if (win.radio.retries > (win.soak || win.outage ? 1 : 0) || !win.radio.active) { Qt.exit(3); return }
            if (win.switches < 12) {
                win.page.choose(1 - win.page.selected)
                win.switches++
                return
            }
            if (win.radio.update.size > 0) win.measured = true
            if (win.radio.live && win.radio.metadata === "Silent fixture") win.playingTicks++
            if (win.soak && win.playingTicks === 1) win.radio.retries = 1
            if (win.playingTicks > (win.soak ? 350 : 35) && win.radio.retries === (win.outage ? 1 : 0) && win.measured) {
                win.page.toggle()
                win.close()
            }
        }
    }
}
