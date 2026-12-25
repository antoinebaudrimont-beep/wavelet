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
        if (action !== "disconnect" || row.key === snapshot.selected) {
            changing()
            switching = true
        }
        pending = Date.now() + "|" + action + "|" + row.key
        commands.setValue("request", pending)
        commands.sync()
    }
    function describe(row) {
        if (!row) return qsTr("Preferred output unavailable")
        if (row.key === snapshot.busy) return qsTr("Connecting or disconnecting...")
        if (row.key === snapshot.selected && snapshot.waiting) return qsTr("Waiting for A2DP...")
        if (!row.node) return row.connected ? qsTr("Connected - no A2DP output") : qsTr("Disconnected")
        const level = (row.muted ? qsTr("System muted (%1%)") : qsTr("System %1%")).arg(row.level)
        return row.bluetooth ? qsTr("A2DP connected  /  ") + level : level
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
            color: keyButton.down ? "#5e81ac" : "#434c5e"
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
                    text: outputs.selected ? outputs.selected.label : qsTr("Choose output")
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    font.pixelSize: 13; font.bold: true; color: "#ffffff"
                }
                Text {
                    width: parent.width
                    text: !outputs.selected ? qsTr("Disconnected") :
                          outputs.selected.fault ? outputs.describe(outputs.selected) + qsTr(" / Amp error") :
                          outputs.describe(outputs.selected).replace("A2DP connected  /  ", "")
                    font.pixelSize: 12
                    color: outputs.selected && outputs.node && !outputs.selected.muted && !outputs.selected.fault ? "#dce3f6" : "#ffcf89"
                    elide: Text.ElideRight
                }
            }
            Glyph { anchors.verticalCenter: parent.verticalCenter; width: 15; height: 15; shape: "down" }
        }
    }
    Popup {
        id: picker
        objectName: "picker"
        parent: Overlay.overlay
        width: Math.min(430, parent.width - 16)
        height: Math.min(510, parent.height - 16)
        anchors.centerIn: parent
        modal: true
        focus: true
        padding: 12
        background: Rectangle { radius: 14; color: "#2e3440"; border.color: "#88c0d0" }
        contentItem: ColumnLayout {
            RowLayout {
                Label {
                    Layout.fillWidth: true
                    text: qsTr("Audio output")
                    color: "#eceff4"; font.bold: true; font.pixelSize: 18
                }
                Key { text: qsTr("Done"); onClicked: picker.close() }
            }
            Label {
                Layout.fillWidth: true
                color: "#d8dee9"; wrapMode: Text.Wrap
                text: outputs.snapshot.powered ? qsTr("Pair speakers in Omarchy Bluetooth. Select an output, then press Play.") :
                                                qsTr("Turn on Bluetooth in Omarchy to connect speakers.")
            }
            Label {
                visible: !!text
                color: "#ebcb8b"
                text: outputs.snapshot.error || ""
            }
            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 8
                model: outputs.snapshot.rows
                delegate: Rectangle {
                    id: row
                    required property var modelData
                    readonly property bool chosen: modelData.key === outputs.snapshot.selected
                    width: ListView.view.width
                    height: 110
                    radius: 10
                    color: "#3b4252"
                    border.color: chosen ? "#88c0d0" : "transparent"
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 3
                        Label {
                            Layout.fillWidth: true
                            color: "#eceff4"; font.bold: true
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            text: row.modelData.label + (row.modelData.bluetooth ? "  " + row.modelData.key.slice(-5) : "")
                        }
                        Label {
                            Layout.fillWidth: true
                            color: "#ebcb8b"
                            text: outputs.describe(row.modelData)
                            elide: Text.ElideRight
                        }
                        RowLayout {
                            enabled: !outputs.pending && !outputs.snapshot.busy
                            Key {
                                Layout.fillWidth: true
                                enabled: !row.chosen
                                text: row.chosen ? qsTr("Selected") : qsTr("Select")
                                onClicked: outputs.send("select", row.modelData)
                            }
                            Key {
                                Layout.fillWidth: true
                                visible: row.modelData.bluetooth
                                enabled: outputs.snapshot.powered
                                readonly property bool disconnecting: !!row.modelData.node && !(row.chosen && outputs.snapshot.blocked)
                                text: disconnecting ? qsTr("Disconnect") : qsTr("Connect")
                                onClicked: outputs.send(disconnecting ? "disconnect" : "connect", row.modelData)
                            }
                        }
                    }
                }
            }
        }
    }
}
