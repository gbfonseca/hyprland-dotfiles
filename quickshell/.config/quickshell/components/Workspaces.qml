import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland
import ".."

Item {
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

    implicitWidth: wsRow.implicitWidth
    implicitHeight: wsRow.implicitHeight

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

    RowLayout {
        id: wsRow
        spacing: 5

        Repeater {
            model: root.monitorWorkspaces

            delegate: Rectangle {
                id: pill
                required property var modelData

                readonly property bool isActive: modelData.active
                readonly property bool isHovered: hoverArea.containsMouse

                implicitWidth: isActive ? 28 : 22
                implicitHeight: 22
                radius: Theme.pillRadius
                color: isActive
                    ? Theme.blue
                    : (isHovered ? Theme.border : Theme.surface)

                Behavior on implicitWidth {
                    NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
                }

                Behavior on color {
                    ColorAnimation { duration: 120 }
                }

                Text {
                    anchors.centerIn: parent
                    text: pill.modelData.id
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize - 1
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
