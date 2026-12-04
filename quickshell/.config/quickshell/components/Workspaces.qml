import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland
import ".."

Rectangle {
    id: root

    required property var monitor

    readonly property var monitorWorkspaces: {
        const list = [];
        const all = Hyprland.workspaces.values;
        for (let i = 0; i < all.length; i++) {
            const ws = all[i];
            if (!ws || ws.id <= 0) continue;
            if (root.monitor && ws.monitor && ws.monitor.id === root.monitor.id) {
                list.push(ws);
            }
        }
        list.sort((a, b) => a.id - b.id);
        return list;
    }

    implicitWidth: Theme.innerWidth
    implicitHeight: wsCol.implicitHeight + 12
    radius: Theme.pillRadius
    color: Theme.bgAlt

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onWheel: (wheel) => {
            if (wheel.angleDelta.y > 0) {
                Hyprland.dispatch("workspace m-1");
            } else if (wheel.angleDelta.y < 0) {
                Hyprland.dispatch("workspace m+1");
            }
        }
    }

    ColumnLayout {
        id: wsCol
        anchors.centerIn: parent
        spacing: 6

        Repeater {
            model: root.monitorWorkspaces

            delegate: Rectangle {
                id: pill
                required property var modelData

                readonly property bool isActive: modelData.active
                readonly property bool isHovered: hoverArea.containsMouse

                Layout.alignment: Qt.AlignHCenter
                implicitWidth: 22
                implicitHeight: isActive ? 32 : 20
                radius: 11
                color: isActive
                    ? Theme.blue
                    : (isHovered ? Theme.surfaceHi : Theme.surface)

                Behavior on implicitHeight {
                    NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.1 }
                }

                Behavior on color {
                    ColorAnimation { duration: 140 }
                }

                Text {
                    anchors.centerIn: parent
                    text: pill.modelData.id
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: pill.isActive
                    color: pill.isActive ? Theme.bgDark : Theme.fgMuted
                }

                MouseArea {
                    id: hoverArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: pill.modelData.activate()
                }
            }
        }
    }
}
