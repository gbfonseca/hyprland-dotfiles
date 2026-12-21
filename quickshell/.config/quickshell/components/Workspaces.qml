import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland
import ".."

Item {
    id: root

    required property var monitor
    property bool vertical: false

    readonly property var monitorWorkspaces: {
        const list = [];
        const all = Hyprland.workspaces.values;
        for (let i = 0; i < all.length; i++) {
            const ws = all[i];
            if (!ws) continue;
            const isNamedGaming = ws.name === "gaming";
            if (ws.id <= 0 && !isNamedGaming) continue;
            if (root.monitor && ws.monitor && ws.monitor.id === root.monitor.id) {
                list.push(ws);
            }
        }
        list.sort((a, b) => {
            const aNamed = a.id <= 0;
            const bNamed = b.id <= 0;
            if (aNamed !== bNamed) return aNamed ? 1 : -1;
            if (aNamed) return (a.name || "").localeCompare(b.name || "");
            return a.id - b.id;
        });
        return list;
    }

    implicitWidth: vertical ? 24 : wsLayout.implicitWidth
    implicitHeight: vertical ? wsLayout.implicitHeight : 22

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

    GridLayout {
        id: wsLayout
        anchors.centerIn: parent
        columns: root.vertical ? 1 : Math.max(1, root.monitorWorkspaces.length)
        columnSpacing: 5
        rowSpacing: 6

        Repeater {
            model: root.monitorWorkspaces

            delegate: Rectangle {
                id: pill
                required property var modelData

                readonly property bool isActive: modelData.active
                readonly property bool isHovered: hoverArea.containsMouse
                readonly property bool isGaming: modelData.name === "gaming"

                Layout.alignment: Qt.AlignCenter
                implicitWidth: root.vertical ? 22 : (isActive ? 30 : 22)
                implicitHeight: root.vertical ? (isActive ? 30 : 20) : 22
                radius: 11
                color: isActive
                    ? Theme.blue
                    : (isHovered ? Theme.surfaceHi : Theme.surface)

                Behavior on implicitWidth {
                    NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.1 }
                }

                Behavior on implicitHeight {
                    NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.1 }
                }

                Behavior on color {
                    ColorAnimation { duration: 140 }
                }

                Text {
                    anchors.centerIn: parent
                    text: pill.isGaming ? "󰊴" : pill.modelData.id
                    font.family: Theme.fontFamily
                    font.pixelSize: pill.isGaming ? 13 : 11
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
