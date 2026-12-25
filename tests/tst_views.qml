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
            routing.snapshot = {rows:[{key:"bt",bluetooth:true,node:"mock",level:20,label:"Bluetooth speaker",muted:false}],selected:"bt",losses:0,powered:true}
            page.country = "Greece"
            page.choose(page.stations.findIndex(s=>s.name === "Kosmos 93.6"))
            if (!page.current.favorite) page.star(page.selected)
            verify(!!desktop)
            if (!desktop.theme.image) compare(String(desktop.accent), "#88c0d0")
            for(const dims of [[375,630],[667,330],[320,520],[667,375],[375,667]]) {
                win.width = dims[0]; win.height = dims[1]
                for(const big of [false,true]) {
                    if (page.nowPlaying !== big) page.switchView()
                    wait(200)
                    verify(play.width >= 44)
                    const pt = play.mapToItem(page,0,0)
                    verify(pt.y >= 0 && pt.y + play.height <= page.height)
                    if (dest.startsWith("/tmp/")) grabImage(win.contentItem.parent).save(dest+"/"+dims.join("x")+(big ? "-player" : "-library")+".png")
                }
            }
            win.close()
        }
    }
}
