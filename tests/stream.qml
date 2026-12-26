import QtQuick
import ".."

Main {
    id: shell
    property int phase: 0
    property double switchedAt: 0
    readonly property string base: Qt.application.arguments[Qt.application.arguments.length - 1]
    readonly property var page: contentItem.children.find(x => x.objectName === "module").item
    readonly property var radio: page.children.find(x => x.objectName === "playback")

    Component.onCompleted: {
        if (!/^http:\/\/127\.0\.0\.1:[0-9]+$/.test(base)) { Qt.exit(1); return }
        radio.muted = true
        radio.volume = 0
        radio.retryUnit = 10
        radio.failureLimit = 3
        page.stations = ["/recover", "/switch", "/fail", "/cancel", "/close"].map(path =>
            ({ name: path, url: base + path, favorite: false, country:"Other" }))
        page.selected = 0
        Qt.callLater(function() {
            if (!radio.findOutput()) { Qt.exit(2); return }
            page.transfer.begin("import")
        })
    }
    property string generation
    Timer {
        interval: 60
        repeat: true
        running: true
        onTriggered: {
            if (shell.phase === 0 && !radio.active && !radio.retries) {
                if (page.transfer.preview) {
                    if (page.transfer.preview.additions.length !== 1 || page.stations.length !== 5) {
                        Qt.exit(1)
                        return
                    }
                    page.transfer.begin("export")
                } else if (page.transfer.message.startsWith("Saved")) {
                    page.transfer.close()
                    page.toggle()
                } else if (!page.transfer.message.startsWith("Checking")) {
                    console.error(page.transfer.message)
                    Qt.exit(1)
                }
                return
            }
            if (shell.phase === 0 && radio.live && radio.retries > 0) {
                shell.phase++
                page.choose(1)
                shell.switchedAt = Date.now()
            } else if (shell.phase === 1 && Date.now() - shell.switchedAt > 800 && radio.live && radio.metadata.includes("Silent test")) {
                shell.phase++
                shell.generation = radio.serial
                page.setView("player")
                page.setView("clock")
                continuity.start()
            } else if (shell.phase === 2 && !radio.active && radio.retries === 3) {
                shell.phase++
                page.choose(3)
                page.toggle()
            } else if (shell.phase === 3 && radio.retries === 2) {
                page.toggle()
                shell.phase++
                finish.start()
            } else if (shell.phase === 5 && radio.live) {
                shell.close()
            }
        }
    }
    Timer {
        id: continuity
        interval: 300
        onTriggered: {
            page.setView("library")
            if (!radio.live || radio.serial !== shell.generation) Qt.exit(1)
            else page.choose(2)
        }
    }
    Timer {
        id: finish
        interval: 600
        onTriggered: {
            if (radio.active || radio.live) Qt.exit(1)
            else {
                shell.phase++
                page.choose(4)
                page.toggle()
            }
        }
    }
}
