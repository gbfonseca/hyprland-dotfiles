import QtQuick
import Quickshell
import ".."

Rectangle {
    id: root

    property bool showDetails: false

    SystemClock {
        id: clock
        precision: root.showDetails ? SystemClock.Seconds : SystemClock.Minutes
    }

    implicitWidth: clockText.implicitWidth + 16
    implicitHeight: 24
    radius: Theme.pillRadius
    color: mouseArea.containsMouse ? Theme.surface : "transparent"

    Behavior on color {
        ColorAnimation { duration: 120 }
    }

    Text {
        id: clockText
        anchors.centerIn: parent
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
        font.bold: true
        color: Theme.fg
        text: root.showDetails
            ? Qt.formatDateTime(clock.date, "ddd, dd MMM · HH:mm:ss")
            : Qt.formatDateTime(clock.date, "dd MMM · HH:mm")
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.showDetails = !root.showDetails
    }
}
