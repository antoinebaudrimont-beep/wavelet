pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtCore
import "../theme"

Item {
    id: outputs
    readonly property url directory: StandardPaths.writableLocation(StandardPaths.RuntimeLocation) + "/pocket-dashboard-audio/"
    property var snapshot: ({rows: [], selected: "", losses: 0})
    readonly property var selected: snapshot.rows.find(r => r.key === snapshot.selected) || null
    readonly property string node: selected && !snapshot.blocked && !switching ? selected.node : ""
    property bool switching: false
    readonly property int losses: snapshot.losses
    property color surfaceColor: "#2e3440"
    readonly property bool fault: !!selected && !!selected.fault
    function label(row) {
        const peers = snapshot.rows.filter(r => r.label === row.label)
        if (!row.bluetooth || peers.length < 2) return row.label
        for (let n = 5; n < row.key.length; n += 3)
            if (!peers.some(r => r.key !== row.key && r.key.slice(-n) === row.key.slice(-n)))
                return row.label + " " + row.key.slice(-n)
        return row.label + " " + row.key
    }
    signal changing()
    Settings { id: stateFile; location: outputs.directory + "outputs.ini" }
    Settings { id: commands; location: outputs.directory + "request.ini" }
    property string previous: ""
    property string pending: ""
    function refresh() {
        stateFile.sync()
        const data = stateFile.value("snapshot", "")
        if (previous === data) return
        previous = data
        try {
            snapshot = JSON.parse(data)
            if (snapshot.request === pending) {
                pending = ""
                switching = false
            }
        } catch (e) {
            snapshot = {rows: [], selected: "", losses: 0}
        }
    }
    function send(action, row) {
        if (action !== "refresh" && (action !== "disconnect" || row.key === snapshot.selected)) {
            changing()
            switching = true
        }
        pending = Date.now() + "|" + action + "|" + row.key
        commands.setValue("request", pending)
        commands.sync()
    }
    function describe(row) {
        if (!row) return qsTr("Preferred output unavailable")
        if (row.fault) return qsTr("Internal speaker may be unavailable") + (row.node ? "\n" + systemLevel(row) : "")
        if (row.key === snapshot.busy) return qsTr("Updating...")
        if (row.key === snapshot.selected && snapshot.waiting) return qsTr("Preparing audio...")
        if (!row.node) return row.connected ? qsTr("Connected, audio unavailable") : qsTr("Disconnected")
        return (row.bluetooth ? qsTr("Connected  /  ") : "") + systemLevel(row)
    }
    function systemLevel(row) {
        return (row.muted ? qsTr("System muted (%1%)") : qsTr("System %1%")).arg(row.level)
    }
    Component.onCompleted: refresh()
    Timer {
        running: true
        repeat: true
        interval: picker.opened || outputs.pending ? 300 : 1200
        onTriggered: outputs.refresh()
    }

    component Key: Button {
        id: keyButton
        implicitHeight: 46
        font.pixelSize: 14
        font.bold: true
        background: Rectangle {
            radius: 9
            color: keyButton.down ? "#5e81ac" : "#15ffffff"
            border.color: keyButton.visualFocus ? "#88c0d0" : "transparent"
        }
        palette.buttonText: "#eceff4"
    }

    Key {
        anchors.fill: parent
        objectName: "openOutputs"
        Accessible.name: qsTr("Choose audio output")
        onClicked: picker.open()
        background: Rectangle {
            radius: 16
            color: "#88101630"
            border.color: parent.activeFocus ? "white" : "transparent"
        }
        contentItem: Row {
            spacing: 6
            Glyph {
                anchors.verticalCenter: parent.verticalCenter
                width: 20; height: 20
                shape: outputs.selected && outputs.selected.muted ? "mute" :
                       outputs.selected && outputs.selected.bluetooth ? "bluetooth" : "speaker"
                ink: outputs.selected && outputs.selected.muted ? "#ffc67a" : "#f7f7ff"
            }
            Column {
                width: parent.width - 48
                anchors.verticalCenter: parent.verticalCenter
                Text {
                    width: parent.width
                    text: outputs.selected ? outputs.label(outputs.selected) : qsTr("Choose output")
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    font.pixelSize: 13; font.bold: true; color: "#ffffff"
                }
                Text {
                    width: parent.width
                    text: !outputs.selected ? qsTr("Disconnected") :
                          outputs.fault && outputs.node ? outputs.systemLevel(outputs.selected) :
                          outputs.describe(outputs.selected).replace("Connected  /  ", "")
                    font.pixelSize: 12
                    color: outputs.selected && outputs.node && !outputs.selected.muted && !outputs.selected.fault ? "#dce3f6" : "#ffcf89"
                    elide: Text.ElideRight
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: 15; text: outputs.fault ? "!" : "⌄"
                font.bold: true; color: outputs.fault ? "#ffcf89" : "white"
            }
        }
    }
    Popup {
        id: picker
        objectName: "picker"
        parent: Overlay.overlay
        width: Math.min(430, parent.width - 16)
        height: Math.min(header.height + notice.implicitHeight + devices.contentHeight + 34, parent.height - 16)
        anchors.centerIn: parent
        modal: true
        focus: true
        padding: 12
        background: Rectangle {
            radius: 20
            color: Qt.alpha(Qt.tint(outputs.surfaceColor, "#99101623"), 0.94)
        }
        contentItem: ColumnLayout {
            RowLayout {
                id: header
                Label {
                    Layout.fillWidth: true
                    text: qsTr("Audio output")
                    color: "white"; font.bold: true; font.pixelSize: 17
                    fontSizeMode: Text.HorizontalFit; minimumPixelSize: 12
                }
                Key {
                    text: qsTr("Refresh")
                    enabled: !outputs.pending
                    onClicked: outputs.send("refresh", {key:""})
                }
                IconKey { symbol: "close"; Accessible.name: qsTr("Close"); onClicked: picker.close() }
            }
            Label {
                id: notice
                Layout.fillWidth: true
                visible: !!text
                color: "#ffda99"; wrapMode: Text.Wrap; font.pixelSize: 13
                textFormat: Text.PlainText
                text: [
                    outputs.snapshot.error || "",
                    !outputs.snapshot.powered ? qsTr("Turn on Bluetooth to use a wireless speaker.") :
                    !outputs.snapshot.rows.some(r => r.bluetooth) ? qsTr("Pair a speaker in Bluetooth settings.") : ""
                ].filter(Boolean).join("\n")
            }
            ListView {
                id: devices
                objectName: "deviceList"
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                ScrollBar.vertical: ScrollBar {}
                model: outputs.snapshot.rows
                delegate: RowLayout {
                    id: row
                    required property var modelData
                    readonly property bool chosen: modelData.key === outputs.snapshot.selected
                    width: ListView.view.width
                    height: 68
                    enabled: !outputs.pending && !outputs.snapshot.busy
                    AbstractButton {
                        id: select
                        objectName: "pick-" + row.modelData.key
                        Layout.fillWidth: true; Layout.minimumWidth: 80
                        Layout.fillHeight: true
                        Accessible.name: outputs.label(row.modelData) + " " + outputs.describe(row.modelData)
                        Accessible.checked: row.chosen
                        onClicked: if (!row.chosen) outputs.send("select", row.modelData)
                        background: Rectangle {
                            color: select.down || select.visualFocus ? "#22ffffff" : "transparent"
                            Rectangle { width: row.width; height: 1; color: "#26ffffff" }
                        }
                        contentItem: RowLayout {
                            Glyph {
                                Layout.preferredWidth: 20; Layout.preferredHeight: 20
                                shape: row.modelData.bluetooth ? "bluetooth" : "speaker"
                                ink: row.modelData.fault ? "#ffcf89" : "white"
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Label {
                                    Layout.fillWidth: true
                                    text: outputs.label(row.modelData)
                                    textFormat: Text.PlainText; elide: Text.ElideRight
                                    font.bold: true; font.pixelSize: 15; color: "white"
                                }
                                Label {
                                    Layout.fillWidth: true
                                    text: outputs.describe(row.modelData)
                                    wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
                                    color: row.modelData.fault ? "#ffcf89" : "#d8dee9"; font.pixelSize: 12
                                }
                            }
                            Glyph {
                                visible: row.chosen
                                Layout.preferredWidth: 18; Layout.preferredHeight: 18
                                shape: "check"; ink: select.palette.highlight
                            }
                        }
                    }
                    Key {
                        visible: row.modelData.bluetooth
                        enabled: !!outputs.snapshot.powered
                        readonly property bool disconnecting: !!row.modelData.node && !(row.chosen && outputs.snapshot.blocked)
                        text: disconnecting ? qsTr("Disconnect") : qsTr("Connect")
                        onClicked: outputs.send(disconnecting ? "disconnect" : "connect", row.modelData)
                    }
                }
            }
        }
    }
}
