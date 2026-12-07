import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import ".."

Rectangle {
    id: root

    property var settingsController: null
    property string connType: "offline"
    property string connLabel: "Offline"

    Process {
        id: nmProc
        command: ["nmcli", "-t", "-f", "TYPE,STATE,CONNECTION", "device"]
        running: true

        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                let foundType = "offline";
                let foundLabel = "Offline";

                for (let i = 0; i < lines.length; i++) {
                    const parts = lines[i].split(":");
                    if (parts.length < 3) continue;
                    const devType = parts[0];
                    const state = parts[1];
                    const name = parts.slice(2).join(":");

                    if (state === "connected") {
                        if (devType === "ethernet") {
                            foundType = "ethernet";
                            foundLabel = "ETH";
                            break;
                        } else if (devType === "wifi") {
                            foundType = "wifi";
                            foundLabel = name || "Wi-Fi";
                        }
                    }
                }

                root.connType = foundType;
                root.connLabel = foundLabel;
            }
        }
    }

    Timer {
        interval: 5000
        running: root.visible
        repeat: true
        onTriggered: {
            if (!nmProc.running) nmProc.running = true;
        }
    }

    implicitWidth: contentRow.implicitWidth + 14
    implicitHeight: 26
    radius: 8
    color: mouseArea.containsMouse ? Theme.surfaceHi : Theme.bgAlt

    Behavior on color { ColorAnimation { duration: 120 } }

    RowLayout {
        id: contentRow
        anchors.centerIn: parent
        spacing: 5

        Text {
            font.family: Theme.fontFamily
            font.pixelSize: 14
            color: root.connType === "offline" ? Theme.red : Theme.cyan
            text: {
                if (root.connType === "ethernet") return "󰈀";
                if (root.connType === "wifi") return "󰤨";
                return "󰤭";
            }
        }

        Text {
            font.family: Theme.fontFamily
            font.pixelSize: 11
            font.bold: true
            color: root.connType === "offline" ? Theme.fgDim : Theme.fg
            text: root.connLabel
            elide: Text.ElideRight
            Layout.maximumWidth: 96
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (root.settingsController && root.settingsController.hasTab("network")) {
                root.settingsController.open("network");
            } else if (!nmProc.running) {
                nmProc.running = true;
            }
        }
    }
}
