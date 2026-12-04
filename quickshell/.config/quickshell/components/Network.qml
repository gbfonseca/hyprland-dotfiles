import QtQuick
import Quickshell.Io
import ".."

Item {
    id: root

    property string connType: "offline"

    Process {
        id: nmProc
        command: ["nmcli", "-t", "-f", "TYPE,STATE", "device"]
        running: true

        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                let foundType = "offline";

                for (let i = 0; i < lines.length; i++) {
                    const parts = lines[i].split(":");
                    if (parts.length < 2) continue;
                    const devType = parts[0];
                    const state = parts[1];

                    if (state === "connected") {
                        if (devType === "ethernet") {
                            foundType = "ethernet";
                            break;
                        } else if (devType === "wifi") {
                            foundType = "wifi";
                        }
                    }
                }

                root.connType = foundType;
            }
        }
    }

    Timer {
        interval: 5000
        running: true
        repeat: true
        onTriggered: {
            if (!nmProc.running) nmProc.running = true;
        }
    }

    implicitWidth: 26
    implicitHeight: 24

    Rectangle {
        anchors.fill: parent
        radius: 8
        color: mouseArea.containsMouse ? Theme.surfaceHi : "transparent"

        Behavior on color {
            ColorAnimation { duration: 120 }
        }
    }

    Text {
        anchors.centerIn: parent
        font.family: Theme.fontFamily
        font.pixelSize: Theme.iconSize
        color: root.connType === "offline" ? Theme.red : Theme.cyan
        text: {
            if (root.connType === "ethernet") return "󰈀";
            if (root.connType === "wifi") return "󰤨";
            return "󰤭";
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (!nmProc.running) nmProc.running = true;
        }
    }
}
