import QtQuick
import ".."

Rectangle {
    id: root

    required property string label
    property color tint: Theme.blue
    property bool filled: false
    signal clicked()

    implicitWidth: lbl.implicitWidth + 20
    implicitHeight: 28
    radius: 8
    color: filled
        ? (mouse.containsMouse ? Theme.purple : tint)
        : (mouse.containsMouse ? Theme.surfaceHi : Theme.bgAlt)
    border.color: filled ? "transparent" : Theme.border
    border.width: 1

    Behavior on color { ColorAnimation { duration: 120 } }

    Text {
        id: lbl
        anchors.centerIn: parent
        text: root.label
        font.family: Theme.fontFamily
        font.pixelSize: 11
        font.bold: root.filled
        color: root.filled ? Theme.bgDark : root.tint
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
