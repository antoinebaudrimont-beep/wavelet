pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtCore
import "../theme"
import "Library.js" as Library

Item {
    id: page
    property var desktop: null
    readonly property color frost: desktop ? desktop.accent : "#88c0d0"
    readonly property color warm: desktop ? desktop.warm : "#ebcb8b"
    property string view: "library"
    readonly property bool clockMode: view === "clock"
    readonly property bool nowPlaying: view !== "library"
    property bool loaded: false
    onCountryChanged: if (loaded) store.setValue("country", country)
    onFavoritesChanged: if (loaded) store.setValue("favorites", favorites)
    onSelectedChanged: if (loaded) store.setValue("selected", selected)
    property bool searching: false
    property bool managing: false
    property string country: ""
    readonly property bool compact: wide ? height < 300 : height < 460
    readonly property var playable: shown.filter(i => stations[i].url)
    function switchView() {
        setView(nowPlaying ? "library" : "player")
    }
    function setView(mode) {
        view = mode
        store.setValue("view", view)
        store.sync()
    }
    function step(direction) {
        if (!playable.length) return
        const currentIndex = playable.indexOf(selected)
        choose(currentIndex < 0 ? (direction > 0 ? playable[0] : playable[playable.length-1]) :
            playable[(currentIndex + direction + playable.length) % playable.length])
    }
    function rank(index) {
        return stations[index].rank ?? index
    }
    function moveFavorite(index, delta) {
        const dest = shown[shown.indexOf(index) + delta]
        if (dest === undefined) return
        const rows = stations.slice()
        rows[index] = Object.assign({}, rows[index], {rank: rank(dest)})
        rows[dest] = Object.assign({}, rows[dest], {rank: rank(index)})
        save(rows)
        list.positionViewAtIndex(shown.indexOf(index), ListView.Contain)
    }
    function star(index) {
        const rows = stations.slice()
        rows[index] = Object.assign({}, rows[index], {favorite: !rows[index].favorite})
        save(rows)
    }
    readonly property color snow: "#eceff4"
    readonly property color panel: "#3b4252"
    readonly property color dim: "#d8dee9"
    readonly property bool wide: width >= 550 && width > height
    property int selected: -1
    property bool favorites: false
    property bool damaged: false
    property var stations: []
    readonly property var current: stations[selected] || null
    readonly property var filtered: stations.map((item, index) => index)
        .filter(i => (managing || stations[i].url) && (favorites || !country || country === stations[i].country) &&
            Library.matches(stations[i], search.text, favorites))

    readonly property var shown: favorites ? filtered.slice().sort((a,b) => rank(a)-rank(b)) : filtered
    Settings {
        id: store
        location: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation) + "/pocket-dashboard.ini"
    }
    Component.onCompleted: {
        try {
            stations = Library.decode(store.value("library", "[]"))
            view = store.value("view", "library")
            country = store.value("country", "")
            if (!Library.countries.includes(country)) country = ""
            favorites = String(store.value("favorites", false)) === "true"
            const gain = Number(store.value("volume", 15))
            audio.volume = Number.isFinite(gain) ? Math.min(35, Math.max(0, gain)) : 15
            const version = Number(store.value("starterVersion", 0))
            if (version < 2) {
                const merged = Library.addStarters(stations, version)
                store.setValue("starterVersion", 2)
                save(merged)
            }
            const last = Number(store.value("selected", -1))
            selected = stations[last] && stations[last].url ? last : stations.findIndex(s => !!s.url)
            loaded = true
        } catch (e) { damaged = true }
    }
    property var routing: null
    Playback {
        id: audio; objectName: "playback"; routing: page.routing
        onVolumeChanged: if (page.loaded) store.setValue("volume", volume)
    }
    function pauseForOutput() { audio.pauseForOutput() }
    function shutdown() { audio.stop(); store.sync() }
    function save(rows) {
        stations = rows
        store.setValue("library", JSON.stringify(rows))
        store.sync()
    }
    function choose(index) {
        if (index === selected || index < 0 || index >= stations.length) return
        const playing = audio.active
        selected = index
        if (playing && current.url) audio.start(current.url)
        else audio.stop()
    }
    function toggle() {
        if (audio.active) audio.stop()
        else if (current && current.url) audio.start(current.url)
    }
    function edit(index) {
        editor.index = index
        region.currentIndex = index < 0 ? 3 : Library.countries.indexOf(stations[index].country)
        nameField.text = index < 0 ? "" : stations[index].name
        urlField.text = index < 0 ? "" : Library.editorUrl(stations[index])
        editor.removing = false
        editor.open()
        nameField.forceActiveFocus()
    }
    function commitEdit() {
        const rows = stations.slice()
        const i = editor.index
        if (editor.removing) {
            if (selected === i) audio.stop()
            const removed = rank(i)
            rows.splice(i, 1)
            rows.forEach((s,j) => {
                const old = s.rank ?? (j >= i ? j+1 : j)
                const next = old > removed ? old-1 : old
                if (next !== j || s.rank !== undefined) rows[j] = Object.assign({}, s, {rank:next})
            })
            if (selected > i) selected--
            else if (selected === i) selected = Math.min(i, rows.length - 1)
        } else if (i < 0) {
            rows.push(editor.entry)
            if (!audio.active) { selected = rows.length - 1; audio.stop() }
            search.clear()
            favorites = false
            country = ""
        } else {
            if (i === selected && rows[i].url !== editor.entry.url) audio.stop()
            rows[i] = Object.assign({}, editor.entry, {rank: rank(i)})
        }
        save(rows)
        if (!current || !current.url) selected = rows.findIndex(s => !!s.url)
        editor.close()
    }

    component ActionKey: Button {
        id: key
        property color tint: "#434c5e"
        property color ink: page.snow
        implicitHeight: 46
        implicitWidth: Math.max(46, caption.implicitWidth + 18)
        font.pixelSize: 14
        font.bold: true
        opacity: enabled ? 1 : 0.55
        background: Rectangle {
            radius: 10
            color: key.down ? Qt.darker(key.tint, 1.22) : key.tint
            border.color: key.visualFocus ? page.snow : "transparent"
            border.width: 2
        }
        contentItem: Text {
            id: caption
            text: key.text
            textFormat: Text.PlainText
            color: key.ink
            font: key.font
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
        }
    }
    component Field: TextField {
        implicitHeight: 46
        font.pixelSize: 15
        color: page.snow
        placeholderTextColor: "#c5cedd"
        leftPadding: 12
        selectByMouse: true
        background: Rectangle {
            color: "#343b49"
            radius: 9
            border.color: parent.activeFocus ? page.frost : "#4c566a"
        }
    }
    component Line: Label {
        color: page.dim
        font.pixelSize: 13
        textFormat: Text.PlainText
        elide: Text.ElideRight
        Layout.fillWidth: true
    }

    readonly property int split: Math.round(width * 0.49)
    readonly property int deckHeight: wide || nowPlaying ? height : Math.max(168, Math.min(305, Math.round(height * 0.49)))
    readonly property bool widePlayer: wide && nowPlaying
    readonly property int controlHeight: compact ? 110 : nowPlaying ? 166 : 130

    // Only gestures starting on the free player surface can change stations.
    MouseArea {
        objectName: "swipe"
        visible: page.nowPlaying
        width: page.wide && !page.clockMode ? page.split : page.width
        height: page.wide && !page.clockMode ? page.height : controls.y
        property point start
        onPressed: mouse => start = Qt.point(mouse.x, mouse.y)
        onReleased: mouse => {
            const dx = mouse.x - start.x
            if (Math.abs(dx) >= 55 && Math.abs(dx) > 2 * Math.abs(mouse.y - start.y))
                page.step(dx < 0 ? 1 : -1)
        }
    }
    Column {
        id: headline
        x: 12
        width: (page.wide && !page.clockMode ? page.split : page.width) - 24
        y: Math.max(0, (page.deckHeight - (page.clockMode ? 74 : page.widePlayer ? 0 : page.controlHeight) - height) / 2)
        spacing: page.compact ? 1 : page.nowPlaying ? 10 : 4
        Text {
            id: clock
            visible: page.nowPlaying
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            color: "white"
            font.pixelSize: page.clockMode ? Math.min(width * 0.33, (page.height-110)*0.68) : Math.min(width * 0.26, page.height * 0.17, 116)
            font.weight: Font.Light
            font.letterSpacing: -2
            style: Text.Raised; styleColor: "#990a1121"
            text: Qt.formatTime(new Date(), "HH:mm")
            onVisibleChanged: if (visible) text = Qt.formatTime(new Date(), "HH:mm")
            Timer {
                interval: 60000 - Date.now() % 60000
                running: clock.visible
                onTriggered: {
                    clock.text = Qt.formatTime(new Date(), "HH:mm")
                    interval = 60000 - Date.now() % 60000
                    restart()
                }
            }
        }
        Row {
            visible: !page.clockMode
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 7
            Rectangle {
                width: 7; height: 7; radius: 4
                anchors.verticalCenter: parent.verticalCenter
                color: audio.live ? "#adf2be" : audio.active ? "#ffcc8a" : "#c8cfed"
            }
            Text {
                objectName: "playbackStatus"
                text: audio.status.toUpperCase()
                font.letterSpacing: 1.4; font.pixelSize: 11; font.bold: true
                color: "#ffffff"; style: Text.Raised; styleColor: "#a0000000"
            }
        }
        Text {
            width: parent.width
            text: page.current ? page.current.name : qsTr("Add a station")
            textFormat: Text.PlainText
            horizontalAlignment: Text.AlignHCenter
            font.bold: true; color: "white"
            font.pixelSize: page.clockMode ? 17 : page.nowPlaying ? 44 : page.compact ? 26 : 34
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 17
            elide: Text.ElideRight
            style: Text.Raised; styleColor: "#a0141025"
        }
        Text {
            width: parent.width
            visible: !page.clockMode && !!text && (page.height > 375 || page.wide || page.nowPlaying)
            text: audio.detail || audio.metadata || (page.current ? page.current.country || "" : "")
            fontSizeMode: Text.Fit
            minimumPixelSize: 13
            textFormat: Text.PlainText
            horizontalAlignment: Text.AlignHCenter
            color: "#ffffff"; font.pixelSize: page.nowPlaying ? 17 : 14
            elide: Text.ElideRight
            maximumLineCount: page.nowPlaying && !page.compact ? 2 : 1
            wrapMode: Text.Wrap
            style: Text.Raised; styleColor: "#a0141025"
        }
    }

    Column {
        id: controls
        width: page.clockMode ? 208 : Math.min(400, (page.wide ? (page.widePlayer ? page.width-page.split : page.split) : page.width) - 16)
        x: page.clockMode ? (page.width-width)/2 : (page.widePlayer ? page.split : 0) + ((page.wide ? (page.widePlayer ? page.width-page.split : page.split) : page.width) - width) / 2
        y: page.clockMode ? page.height-height-10 : page.widePlayer ? (page.height-height)/2 :
           page.deckHeight - height - (page.nowPlaying && !page.compact ? 24 : 5)
        spacing: page.nowPlaying && !page.compact ? 18 : 4
        RowLayout {
            width: parent.width
            spacing: page.clockMode ? 6 : Math.max(0, Math.min(7, (width - 280) / 4))
            IconKey {
                visible: !page.clockMode
                symbol: page.current && page.current.favorite ? "loved" : "heart"
                enabled: !!page.current
                ink: page.current && page.current.favorite ? "#ff93b9" : "white"
                tint: "#ad111729"
                Accessible.name: qsTr("Favorite station")
                onClicked: page.star(page.selected)
            }
            IconKey {
                Layout.fillWidth: true
                tint: "#ad111729"
                symbol: "previous"; size: 25
                enabled: page.playable.length > 1
                Accessible.name: qsTr("Previous station")
                onClicked: page.step(-1)
            }
            IconKey {
                objectName: "play"
                implicitWidth: page.clockMode ? 54 : Math.min(parent.width - 184, page.compact ? 58 : page.nowPlaying ? 96 : 72)
                implicitHeight: implicitWidth
                size: Math.round(width * 0.49)
                tint: "#f9f5ff"; ink: "#181530"
                symbol: audio.active ? "stop" : page.current ? "play" : "add"
                Accessible.name: audio.active ? qsTr("Stop") : page.current ? qsTr("Play") : qsTr("Add station")
                enabled: !page.damaged && (audio.active || !page.current || (!!page.current.url && (!page.routing || !!page.routing.node)))
                onClicked: page.current ? page.toggle() : page.edit(-1)
            }
            IconKey {
                Layout.fillWidth: true
                tint: "#ad111729"
                symbol: "next"; size: 25
                enabled: page.playable.length > 1
                Accessible.name: qsTr("Next station")
                onClicked: page.step(1)
            }
            IconKey {
                visible: !page.clockMode
                objectName: "mute"
                symbol: audio.muted ? "mute" : "speaker"
                ink: audio.muted ? "#ffce88" : "white"
                tint: audio.muted ? "#aa17152d" : "#ad111729"
                Accessible.name: audio.muted ? qsTr("Unmute radio") : qsTr("Mute radio")
                onClicked: audio.muted = !audio.muted
            }
        }
        Rectangle {
            visible: !page.clockMode
            width: parent.width - 12
            anchors.horizontalCenter: parent.horizontalCenter
            color: "#9913172c"; height: 46; radius: 23
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 15; anchors.rightMargin: 13
                Text { text: qsTr("Radio"); font.pixelSize: 13; color: "white" }
                Slider {
                    id: level
                    objectName: "volume"
                    Accessible.name: qsTr("Radio volume")
                    Layout.fillWidth: true; Layout.minimumWidth: 40
                    Layout.preferredHeight: 46
                    from: 0; to: 100; stepSize: 1
                    value: audio.volume
                    onMoved: audio.volume = Math.round(value)
                    background: Rectangle {
                        x: level.leftPadding
                        y: (level.height - height) / 2
                        width: level.availableWidth; height: 5; radius: 3
                        color: "#55eef0ff"
                        Rectangle {
                            width: parent.width * level.visualPosition
                            height: 5; radius: 3; color: page.frost
                        }
                    }
                    handle: Rectangle {
                        x: level.leftPadding + level.visualPosition * (level.availableWidth - width)
                        y: (level.height - height) / 2
                        width: 21; height: 21; radius: 11
                        color: level.visualFocus ? page.frost : "white"
                    }
                }
                Text {
                    text: audio.muted ? qsTr("Muted") : audio.volume + "%"
                    color: audio.muted ? "#ffce88" : "white"
                    font.pixelSize: 13; font.bold: true
                    horizontalAlignment: Text.AlignRight
                    Layout.preferredWidth: 45
                }
            }
        }
    }

    Rectangle {
        id: tray
        visible: !page.nowPlaying
        x: page.wide ? page.split : 8
        y: page.wide ? 2 : page.deckHeight
        width: page.width - x - 8
        height: page.height - y - 8
        radius: 20
        color: "#cf11142a"
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 7
            spacing: 2
            RowLayout {
                Layout.fillWidth: true
                spacing: 0
                AbstractButton {
                    id: group
                    visible: !page.searching
                    Layout.fillWidth: true
                    Layout.minimumWidth: 60
                    implicitHeight: 46
                    leftPadding: 8
                    contentItem: RowLayout {
                        spacing: 2
                        Text {
                            text: page.managing ? qsTr("Manage") : page.favorites ? qsTr("Favorites") : page.country || qsTr("All stations")
                            font.pixelSize: 16; font.bold: true; color: "white"
                            elide: Text.ElideRight
                            Layout.maximumWidth: group.width - 30
                        }
                        Glyph { Layout.preferredWidth: 17; Layout.preferredHeight: 17; shape: "down"; ink: page.frost }
                        Item { Layout.fillWidth: true }
                    }
                    onClicked: groups.open()
                }
                Field {
                    id: search
                    objectName: "search"
                    visible: page.searching
                    Layout.minimumWidth: 52; Layout.fillWidth: true
                    placeholderText: qsTr("Search stations")
                    onAccepted: focus = false
                }
                IconKey {
                    visible: !page.searching
                    symbol: page.favorites ? "loved" : "heart"
                    ink: page.favorites ? "#ff93b9" : page.dim
                    Accessible.name: qsTr("Global favorites")
                    onClicked: { page.managing = false; page.favorites = !page.favorites }
                }
                IconKey {
                    symbol: page.searching ? "close" : "search"
                    Accessible.name: qsTr("Search")
                    onClicked: {
                        page.searching = !page.searching
                        if (page.searching) search.forceActiveFocus()
                        else search.clear()
                    }
                }
                IconKey {
                    symbol: "add"; enabled: !page.damaged
                    Accessible.name: qsTr("Add station")
                    onClicked: page.edit(-1)
                }
            }
            ListView {
                id: list
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                model: page.shown
                ScrollBar.vertical: ScrollBar {}
                delegate: RowLayout {
                    id: row
                    required property int modelData
                    readonly property var station: page.stations[modelData]
                    readonly property bool picked: page.selected === modelData
                    width: list.width
                    height: Math.max(46, Math.ceil(list.height / Math.max(1, Math.floor(list.height/46))))
                    spacing: 0
                    AbstractButton {
                        id: select
                        Layout.fillWidth: true; Layout.minimumWidth: 50
                        Layout.fillHeight: true
                        leftPadding: 8
                        Accessible.name: row.station.name
                        onClicked: row.station.url && !page.managing ? page.choose(row.modelData) : page.edit(row.modelData)
                        onPressAndHold: page.edit(row.modelData)
                        background: Rectangle {
                            color: select.down || select.visualFocus ? "#22ffffff" : "transparent"; radius: 12
                        }
                        contentItem: RowLayout {
                            spacing: 10
                            Image {
                                id: logo
                                Layout.preferredWidth: 26; Layout.preferredHeight: 26
                                visible: status === Image.Ready
                                readonly property var file: page.routing?.snapshot?.logos?.[row.station.name]
                                source: typeof file === "string" ? file : ""
                                sourceSize: Qt.size(52,52)
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                            }
                            Glyph {
                                visible: !logo.visible
                                Layout.preferredWidth: 26; Layout.preferredHeight: 21
                                shape: "signal"; ink: row.picked ? page.frost : "#a8b2ca"
                            }
                            Text {
                                wrapMode: Text.Wrap
                                maximumLineCount: 2
                                text: row.station.name + (!row.station.url ? qsTr(" (unavailable)") : "")
                                textFormat: Text.PlainText; font.pixelSize: 15
                                font.bold: row.picked
                                Layout.fillWidth: true; elide: Text.ElideRight
                                color: !row.station.url ? page.warm : row.picked ? page.frost : page.snow
                            }
                        }
                    }
                    IconKey {
                        symbol: row.station.favorite ? "loved" : "heart"
                        size: 19; ink: row.station.favorite ? "#ff93b9" : "#c0c6de"
                        Accessible.name: qsTr("Favorite %1").arg(row.station.name)
                        onClicked: page.star(row.modelData)
                    }
                    IconKey {
                        visible: page.favorites
                        symbol: "up"
                        enabled: page.shown.indexOf(row.modelData) > 0
                        Accessible.name: qsTr("Move favorite up")
                        onClicked: page.moveFavorite(row.modelData,-1)
                    }
                    IconKey {
                        visible: page.favorites
                        symbol: "down"
                        enabled: page.shown.indexOf(row.modelData) < page.shown.length-1
                        Accessible.name: qsTr("Move favorite down")
                        onClicked: page.moveFavorite(row.modelData,1)
                    }
                    IconKey {
                        visible: !page.favorites
                        symbol: "more"; ink: "#c0c6de"
                        Accessible.name: qsTr("Edit %1").arg(row.station.name)
                        onClicked: page.edit(row.modelData)
                    }
                }
                Label {
                    anchors.fill: parent
                    visible: !list.count
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    wrapMode: Text.Wrap
                    text: page.damaged ? qsTr("Invalid station file. Check pocket-dashboard.ini.") :
                          page.favorites ? qsTr("Tap a heart to add a favorite") : qsTr("No matching stations")
                }
            }
        }
    }
    Exchange { id: exchange; page: page }
    readonly property alias transfer: exchange
    Popup {
        id: groups
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(320, parent.width-20)
        height: Math.min(398, parent.height-12)
        modal: true
        background: Rectangle { radius: 18; color: "#f51a1c34" }
        contentItem: ListView {
            clip: true
            model: [qsTr("All stations"), ...Library.countries, qsTr("Manage stations"), qsTr("Import stations"), qsTr("Export stations")]
            delegate: ActionKey {
                required property int index
                required property string modelData
                text: modelData
                width: ListView.view.width
                tint: "transparent"
                enabled: index < 6 || !page.damaged
                onClicked: {
                    if (index >= 6) {
                        groups.close()
                        exchange.begin(index === 6 ? "import" : "export")
                        return
                    }
                    page.favorites = false
                    page.managing = index === 5
                    page.country = Library.countries[index-1] || ""
                    groups.close()
                }
            }
        }
    }
    Popup {
        id: editor
        objectName: "editor"
        property int index: -1
        property bool removing: false
        readonly property var entry: Library.station(nameField.text, urlField.text,
            index >= 0 && page.stations[index] ? page.stations[index].favorite : false, region.currentText)
        parent: Overlay.overlay
        width: Math.min(390, parent.width - 16)
        x: (parent.width - width) / 2
        y: Math.max(0, Math.min(26, (parent.height - height) / 2))
        modal: true
        focus: true
        padding: 12
        background: Rectangle { radius: 14; color: page.panel; border.color: page.frost }
        contentItem: ColumnLayout {
            spacing: 5
            Line {
                text: editor.removing ? qsTr("Remove station?") : editor.index < 0 ? qsTr("New station") : qsTr("Edit station")
                font.pixelSize: 18; font.bold: true
            }
            Field {
                id: nameField
                objectName: "nameField"
                Layout.fillWidth: true
                placeholderText: qsTr("Station name")
                maximumLength: 80
                readOnly: editor.removing
                onAccepted: urlField.forceActiveFocus()
            }
            Field {
                id: urlField
                objectName: "urlField"
                visible: !editor.removing
                Layout.fillWidth: true
                placeholderText: qsTr("https://example.org/live.mp3")
                inputMethodHints: Qt.ImhUrlCharactersOnly | Qt.ImhNoPredictiveText
                maximumLength: 2048
                onAccepted: if (editor.entry) page.commitEdit()
            }
            ComboBox {
                id: region
                Layout.fillWidth: true
                implicitHeight: 44
                visible: !editor.removing
                model: Library.countries
                palette.button: page.panel
                palette.buttonText: page.snow
                palette.base: page.panel
                Accessible.name: qsTr("Station country")
            }
            Line {
                visible: !editor.removing
                text: urlField.text && !editor.entry ? qsTr("Enter a name and valid HTTP(S) URL") :
                      editor.index >= 0 && page.stations[editor.index] && page.stations[editor.index].unavailable ?
                      qsTr("Verify URL before enabling with Save") : qsTr("Direct audio link, no login details")
            }
            RowLayout {
                ActionKey {
                    visible: editor.index >= 0 && !editor.removing
                    text: qsTr("Delete")
                    ink: "#ebcb8b"
                    onClicked: editor.removing = true
                }
                Item { Layout.fillWidth: true }
                ActionKey { text: qsTr("Cancel"); onClicked: editor.close() }
                ActionKey {
                    objectName: "save"
                    text: editor.removing ? qsTr("Remove") : qsTr("Save")
                    enabled: editor.removing || !!editor.entry
                    tint: editor.removing ? "#d08770" : page.frost
                    ink: "#2e3440"
                    onClicked: page.commitEdit()
                }
            }
        }
    }
}
