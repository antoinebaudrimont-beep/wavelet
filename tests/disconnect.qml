import QtQuick
import ".."

Main {
    id: shell
    readonly property var page: activeModule
    readonly property var radio: page.children.find(x => x.objectName === "playback")
    readonly property var outputs: page.routing
    readonly property string base: Qt.application.arguments[Qt.application.arguments.length - 1]
    property int phase: 0

    Component.onCompleted: {
        if (!/^http:\/\/127\.0\.0\.1:[0-9]+$/.test(base)) { Qt.exit(1); return }
        radio.muted = true
        radio.volume = 0
        radio.retryUnit = 10
        page.stations = ["/recover", "/switch"].map(path => ({name: path, url: base + path}))
        page.selected = 0
        Qt.callLater(function() {
            const row = outputs.snapshot.rows.find(r => r.node === "pocket_test_null")
            if (!row) { Qt.exit(2); return }
            outputs.send("select", row)
        })
    }
    Timer {
        interval: 60
        repeat: true
        running: true
        onTriggered: {
            if (!shell.phase && shell.outputs.node === "pocket_test_null" && !shell.outputs.pending) {
                shell.phase++
                shell.page.toggle()
            } else if (shell.phase === 1 && shell.radio.live && shell.radio.retries) {
                shell.phase++
                shell.page.choose(1)
            } else if (shell.phase === 2 && !shell.radio.active && !shell.outputs.node) {
                shell.phase++
                finish.start()
            }
        }
    }
    Timer {
        id: finish
        interval: 800
        onTriggered: {
            if (shell.radio.active || shell.radio.status !== "Disconnected" ||
                shell.outputs.snapshot.selected !== "pocket_test_null") Qt.exit(3)
            else shell.close()
        }
    }
}
