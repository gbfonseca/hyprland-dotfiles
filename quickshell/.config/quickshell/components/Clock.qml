import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."

Rectangle {
    id: root

    property bool showDate: false

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    implicitWidth: Theme.innerWidth
    implicitHeight: col.implicitHeight + 12
    radius: Theme.pillRadius
    color: mouseArea.containsMouse ? Theme.surfaceHi : Theme.bgAlt

    Behavior on color {
        ColorAnimation { duration: 140 }
    }

    ColumnLayout {
        id: col
        anchors.centerIn: parent
        spacing: 1

        Text {
            Layout.alignment: Qt.AlignHCenter
            font.family: Theme.fontFamily
            font.pixelSize: 13
            font.bold: true
            color: Theme.blue
            text: root.showDate
                ? Qt.formatDateTime(clock.date, "dd")
                : Qt.formatDateTime(clock.date, "HH")
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            font.family: Theme.fontFamily
            font.pixelSize: 12
            font.bold: true
            color: Theme.fg
            text: root.showDate
                ? Qt.formatDateTime(clock.date, "MM")
                : Qt.formatDateTime(clock.date, "mm")
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.showDate = !root.showDate
    }
}
