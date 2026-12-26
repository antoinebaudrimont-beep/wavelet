pragma ComponentBehavior: Bound
import QtQuick
import QtCore
import QtQuick.Controls
import QtQuick.Layouts
import "Library.js" as Library

Popup {
    id: dialog
    required property var page
    readonly property url folder: StandardPaths.writableLocation(StandardPaths.RuntimeLocation) + "/pocket-dashboard-audio/"
    Settings { id: request; location: dialog.folder + "transfer.ini" }
    Settings { id: result; location: dialog.folder + "result.ini" }
    property string tag
    property string message
    property var preview: null
    function begin(action) {
        preview = null
        tag = String(Date.now())
        message = qsTr("Checking library...")
        const rows = action === "export" ? Library.portable(page.stations) : []
        request.setValue("request", encodeURIComponent(JSON.stringify([tag,action,rows])))
        request.sync()
        poll.restart()
        open()
    }
    Timer {
        id: poll
        interval: 200; repeat: true
        onTriggered: {
            if (Date.now() - Number(dialog.tag) > 8000) {
                dialog.message = qsTr("Library request timed out")
                stop()
                return
            }
            result.sync()
            const raw = result.value("result", "")
            if (!raw) return
            try {
                const [id, data] = JSON.parse(decodeURIComponent(raw))
                if (id !== dialog.tag) return
                stop()
                if (data.rows) {
                    dialog.preview = Library.preview(dialog.page.stations, data.rows)
                    const count = dialog.preview.additions.length
                    dialog.message = qsTr("%1 new, %2 conflicts skipped").arg(count).arg(data.rows.length-count)
                } else dialog.message = data.message
            } catch (e) {
                dialog.message = qsTr("Invalid station file")
                stop()
            }
        }
    }
    parent: Overlay.overlay
    anchors.centerIn: parent
    modal: true; focus: true
    padding: 14
    width: Math.min(430, parent.width-20)
    height: Math.min(preview ? 460 : 180, parent.height-20)
    background: Rectangle { radius: 16; color: "#f5222937" }
    contentItem: ColumnLayout {
        Label {
            Layout.fillWidth: true; wrapMode: Text.Wrap
            text: dialog.message; color: "white"; font.bold: true
        }
        ListView {
            Layout.fillWidth: true; Layout.fillHeight: true; clip: true
            model: dialog.preview ? dialog.preview.lines : []
            spacing: 10
            delegate: Label {
                required property string modelData
                width: ListView.view.width
                text: modelData; textFormat: Text.PlainText
                wrapMode: Text.Wrap; color: "#d8dee9"
            }
        }
        RowLayout {
            Button { text: qsTr("Close"); implicitHeight: 46; onClicked: dialog.close() }
            Item { Layout.fillWidth: true }
            Button {
                objectName: "applyImport"
                visible: !!dialog.preview && dialog.preview.additions.length > 0
                text: qsTr("Add stations"); implicitHeight: 46
                onClicked: {
                    dialog.page.save(dialog.page.stations.concat(dialog.preview.additions))
                    dialog.close()
                }
            }
        }
    }
}
