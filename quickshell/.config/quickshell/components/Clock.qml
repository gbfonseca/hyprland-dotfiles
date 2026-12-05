import QtQuick
import Quickshell
import ".."

Rectangle {
    id: root

    property var rightSidebarController: null

    SystemClock {
        id: clock
        precision: Config.clockShowSeconds ? SystemClock.Seconds : SystemClock.Minutes
    }

    implicitWidth: clockText.implicitWidth + 12
    implicitHeight: 24
    radius: 8
    color: (mouseArea.containsMouse || (rightSidebarController && rightSidebarController.isOpen && rightSidebarController.bottomTab === 0))
        ? Theme.surface
        : "transparent"

    Behavior on color { ColorAnimation { duration: 120 } }

    Text {
        id: clockText
        anchors.centerIn: parent
        font.family: Theme.fontFamily
        font.pixelSize: 12
        font.bold: true
        color: Theme.fg
        text: {
            const timeFmt = Config.clockShowSeconds ? "HH:mm:ss" : "HH:mm";
            if (Config.clockShowDate) {
                return Qt.formatDateTime(clock.date, "ddd, dd MMM · " + timeFmt);
            }
            return Qt.formatDateTime(clock.date, timeFmt);
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: (mouse) => {
            if (mouse.button === Qt.RightButton) {
                Config.clockShowSeconds = !Config.clockShowSeconds;
                Config.scheduleSave();
            } else if (root.rightSidebarController) {
                root.rightSidebarController.toggle(0);
            }
        }
    }
}
