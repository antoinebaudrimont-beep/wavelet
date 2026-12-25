import QtQuick
import QtQuick.Controls

AbstractButton {
    id: key
    property string symbol
    property color ink: "#f7f7ff"
    property color tint: "transparent"
    property int size: 22
    implicitWidth: 46
    implicitHeight: 46
    opacity: enabled ? 1 : 0.45
    background: Rectangle {
        color: key.down ? "#55ffffff" : key.tint
        radius: height/2
        border.color: key.visualFocus ? "white" : "transparent"
    }
    contentItem: Item {
        Glyph {
            anchors.centerIn: parent
            width: key.size; height: width
            shape: key.symbol
            ink: key.ink
        }
    }
}
