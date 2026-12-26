import QtQuick
import QtCore
import QtTest
import "../audio"
import "../radio/Watchdog.js" as Watchdog
import "../radio"
import "../radio/Library.js" as Library

Item {
    width: 375; height: 630
    Component { id: view; Radio { width: 375; height: 582 } }
    Component { id: selector; Outputs { width: 300; height: 52 } }
    Settings {
        id: fixture
        location: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation) + "/pocket-dashboard.ini"
    }
    TestCase {
        name: "Radio"
        when: windowShown
        function test_outputs() {
            verify(String(StandardPaths.writableLocation(StandardPaths.RuntimeLocation)).includes("pocket-test-"))
            const ui = createTemporaryObject(selector, parent)
            const a = {key: "a", bluetooth: true, label: "Desk", node: "bt-sink", muted: true, level: 32}
            const b = {key: "b", bluetooth: true, label: "Hall", node: "", connected: false}
            ui.snapshot = {selected: "a", rows: [a, b], powered: true, losses: 0}
            compare(ui.node, a.node)
            verify(ui.describe(a).includes("System muted (32%)"))
            compare(ui.describe(b), "Disconnected")
            mouseClick(findChild(ui, "openOutputs"))
            verify(findChild(ui, "picker").visible)
            compare(ui.label(a), "Desk")
            ui.send("refresh", {key:""})
            compare(ui.node, a.node)
            ui.send("connect", b)
            compare(ui.node, "")
            verify(ui.pending.endsWith("|connect|b"))
            findChild(ui, "picker").close()
        }
        function test_validation() {
            for (let url of ["file:///etc/passwd", "ftp://example.org", "https://a:b@host",
                             "http://host:99999", "http://host with spaces", ""]) {
                verify(!Library.station("Name", url, false))
            }
            compare(Library.station(" FM ", " https://example.org/a?q=1 ", true).name, "FM")
            verify(!Library.station(" ", "https://example.org"))
            let invalid = false
            try { Library.decode("[{}]") } catch (e) { invalid = true }
            verify(invalid)
        }
        function test_starters() {
            const original = [Library.station("fip", "https://example.org/fip", true),
                              Library.station("Personal", "https://example.org/local", true)]
            const merged = Library.addStarters(original)
            compare(merged.length, 23)
            compare(merged.slice(0, 2), original)
            compare(Library.addStarters(merged).length, 23)
            const starters = Library.decode(JSON.stringify(Library.addStarters([])))
            compare(starters.length, 22)
            compare(starters.filter(s => s.url).length, 20)
            compare(starters[9].name, "BBC World Service")
            verify(starters[9].unavailable)
        }
        function test_watchdog() {
            compare([0,1,2,3,4,5,9].map(Watchdog.delay), [0,30,60,120,240,300,300])
            compare(Watchdog.reason(10, 0, 0, 40, false), "")
            compare(Watchdog.reason(40, 0, 0, 0, false), "startup")
            compare(Watchdog.reason(33, 25, 25, 0, true), "buffer")
            compare(Watchdog.reason(30, 0, 0, 25, true), "ipc")
            compare(Watchdog.reason(74, 30, 0, 1, true), "stall")
        }
        function test_polish() {
            const page = createTemporaryObject(view, parent)
            page.save(["One","Two","Three"].map((n,i) => Library.station(n,"https://example.org/"+i,true,i===1?"France":"Other")))
            page.country = "Other"
            page.favorites = true
            page.choose(2)
            page.moveFavorite(2,-1)
            compare(page.shown,[0,2,1])
            findChild(page,"playback").volume = 72
            page.setView("clock")
            const again = createTemporaryObject(view, parent)
            verify(again.clockMode && again.favorites)
            compare(again.shown,[0,2,1])
            compare(again.selected,2)
            compare(again.country,"Other")
            compare(findChild(again,"playback").volume,35)
            verify(!findChild(again,"playback").active)
            again.favorites = false
            again.setView("player")
            const area = findChild(again,"swipe")
            mouseDrag(area,180,50,-100,4)
            compare(again.selected,0)
            mouseDrag(area,180,50,5,90)
            compare(again.selected,0)
            const rows = Library.portable(again.stations)
            const plan = Library.preview([rows[0]], rows.concat([rows[1]]))
            compare(plan.additions.length,2)
            compare(plan.additions[1].rank,1)
            compare(again.stations.length,3)
            again.transfer.preview = Library.preview(again.stations,
                [rows[0], {name:"New",url:"https://example.org/new",country:"Other",favorite:true,rank:1}])
            again.transfer.open()
            mouseClick(findChild(again.transfer.contentItem,"applyImport"))
            compare(again.stations.length,4)
            compare(again.stations[3].name,"New")
            verify(again.stations[3].favorite)
            compare(again.current.name,"One")
            again.choose(0)
            again.shutdown()
        }
        function test_migration() {
            const custom = Library.station("Ελληνικά Über été", "https://example.org/station", true, "Greece")
            const greek = Library.addStarters([], 1)
            compare(greek.filter(s => s.url && s.country === "Greece").length, 11)
            verify(greek.find(s => s.name === "Athens Voice 102.5").unavailable)
            const upgraded = Library.addStarters([custom], 1)
            compare(upgraded.length, 13)
            verify(!upgraded.some(s => s.name === "France Inter"))
            compare(Library.decode(JSON.stringify(upgraded))[0], custom)
            compare(Library.addStarters([custom], 2), [custom])
        }
        function test_upgrade() {
            verify(String(StandardPaths.writableLocation(StandardPaths.GenericConfigLocation)).includes("pocket-test-"))
            const custom = Library.station("Personal", "https://example.org/private", true)
            fixture.setValue("starterVersion", 0)
            fixture.setValue("library", JSON.stringify([custom]))
            fixture.sync()
            const page = createTemporaryObject(view, parent)
            compare(page.stations.length, 23)
            compare(page.current, custom)
            compare(page.stations[10].unavailable, true)
            page.edit(1)
            findChild(page, "editor").removing = true
            page.commitEdit()
            const reopened = createTemporaryObject(view, parent)
            compare(reopened.stations.length, 22)
            compare(reopened.current, custom)
            compare(reopened.stations[1].name, "France Culture")
            verify(!findChild(reopened, "playback").active)
        }
        function test_library() {
            verify(String(StandardPaths.writableLocation(StandardPaths.GenericConfigLocation)).includes("pocket-test-"))
            const page = createTemporaryObject(view, parent)
            compare(page.stations.length, 22)
            compare(page.shown.length, 20)
            page.country = "Greece"
            compare(page.shown.length, 11)
            page.managing = true
            compare(page.shown.length, 12)
            page.managing = false
            page.country = ""
            compare(page.current.name, "France Inter")
            page.choose(9)
            verify(!findChild(page, "play").enabled)
            page.toggle()
            verify(!findChild(page, "playback").active)
            page.edit(9)
            findChild(page, "urlField").text = "https://example.org/verified"
            page.commitEdit()
            verify(findChild(page, "play").enabled)
            page.save([])
            page.selected = -1
            const player = findChild(page, "playback")
            verify(!player.active)
            compare(player.volume, 15)
            mouseClick(findChild(page, "mute"))
            verify(player.muted)
            const volume = findChild(page, "volume")
            mouseClick(volume, volume.width * 0.6, volume.height / 2)
            verify(player.volume > 40 && player.volume < 80)
            const play = findChild(page, "play")
            verify(play.width >= 44)
            mouseClick(play)
            const name = findChild(page, "nameField")
            const url = findChild(page, "urlField")
            const save = findChild(page, "save")
            name.text = "North"
            url.text = "file:///test"
            verify(!save.enabled)
            url.text = "https://example.org/live"
            verify(save.enabled)
            mouseClick(save)
            compare(page.current.name, "North")
            page.edit(0)
            name.text = "South"
            page.commitEdit()
            compare(page.current.name, "South")
            page.save([Library.station("South", url.text, true), Library.station("East", "http://example.org", false)])
            const search = findChild(page, "search")
            search.text = "eAs"
            compare(page.shown, [1])
            search.clear()
            page.favorites = true
            compare(page.shown, [0])
            verify(Library.matches(page.current, "OUT", true))
            page.switchView()
            const restored = createTemporaryObject(view, parent)
            verify(restored.nowPlaying)
            compare(restored.stations.length, 2)
            verify(restored.current.favorite)
            restored.choose(1)
            compare(restored.current.name, "East")
            restored.edit(1)
            restored.commitEdit()
            restored.edit(1)
            findChild(restored, "editor").removing = true
            restored.commitEdit()
            compare(restored.stations.length, 1)
            compare(restored.current.name, "South")
            restored.shutdown()
        }
    }
}
