import QtQuick
import QtTest
import QtCore
import ".."

Item {
    width: 375; height: 630
    readonly property string dest: String(StandardPaths.writableLocation(StandardPaths.GenericConfigLocation)).replace("file://", "")
    Loader {
        id: loader
        active: dest.includes("/pocket-test-") && String(StandardPaths.writableLocation(StandardPaths.GenericConfigLocation))
                === String(StandardPaths.writableLocation(StandardPaths.RuntimeLocation))
        sourceComponent: Main {}
    }
    TestCase {
        name: "Views"
        when: windowShown
        function test_views() {
            const win = loader.item
            verify(!!win)
            const page = win.activeModule
            verify(!!page)
            const desktop = findChild(win, "desktop")
            const play = findChild(win, "play")
            const routing = findChild(win, "outputs")
            routing.snapshot = {rows:[{key:"bt",bluetooth:true,node:"mock",level:20,label:"VAPPEBY Portable",muted:false},{key:"local",node:"local",bluetooth:false,label:"Internal speaker",level:25,fault:true}],selected:"bt",losses:0,powered:true}
            const snapshot = routing.snapshot
            verify(!routing.fault)
            verify(!routing.describe(routing.selected).includes("Internal speaker"))
            routing.snapshot = Object.assign({}, snapshot, {selected:"local"})
            verify(routing.fault)
            verify(routing.describe(routing.selected).includes("Internal speaker may be unavailable"))
            routing.snapshot = snapshot
            verify(!routing.fault)

            verify(win.flags & Qt.FramelessWindowHint)
            const audio = findChild(win, "playback")
            audio.address = "fixture"
            audio.update = {received:true, size:1024}
            audio.status = "Playing"
            verify(audio.bufferText.includes("KiB"))
            for (const mode of ["library","player","library","clock","library"]) {
                page.setView(mode)
                wait(60)
                compare(win.visibility, mode === "library" ? Window.Maximized : Window.FullScreen)
                compare(findChild(win,"playbackStatus").text, "PLAYING")
            }
            audio.address = ""
            audio.status = "Stopped"
            page.country = "Greece"
            page.choose(page.stations.findIndex(s=>s.name === "Kosmos 93.6"))
            if (!page.current.favorite) page.star(page.selected)
            verify(!!desktop)
            if (!desktop.theme.image) compare(String(desktop.accent), "#88c0d0")
            for(const dims of [[375,630],[667,330],[320,520],[667,375],[375,667]]) {
                win.width = dims[0]; win.height = dims[1]
                for(const mode of ["library","player","clock"]) {
                    page.setView(mode)
                    win.showNormal() // Size the offscreen window to the target display.
                    wait(40)
                    win.width = dims[0]; win.height = dims[1]
                    wait(100)
                    compare(page.width, dims[0])
                    compare(page.height, dims[1]-58)
                    if (mode === "library" && dims[0] === 375 && dims[1] === 630) {
                        mouseClick(findChild(win,"openOutputs"))
                        const picker = findChild(win,"picker")
                        tryVerify(() => picker.visible && picker.height > 180)
                        verify(picker.height < 330)
                        const devices = findChild(picker.contentItem, "deviceList")
                        tryVerify(() => !!devices.itemAtIndex(1))
                        const local = findChild(devices.itemAtIndex(1), "pick-local")
                        verify(!!local)
                        mouseClick(local)
                        verify(routing.pending.endsWith("|select|local"))
                        picker.close()
                    }
                    verify(play.width >= 44)
                    const pt = play.mapToItem(page,0,0)
                    verify(pt.y >= 0 && pt.y + play.height <= page.height)
                }
            }
            win.close()
        }
    }
}
