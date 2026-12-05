import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import ".."

Rectangle {
    id: root

    property var parentWindow: null
    property var systemMonitorController: null

    property int cpuPct: 0
    property int gpuPct: -1
    property int ramPct: 0
    property real prevIdle: 0
    property real prevTotal: 0

    implicitWidth: contentRow.implicitWidth + 12
    implicitHeight: 24
    radius: 8
    color: (mouseArea.containsMouse || (systemMonitorController && systemMonitorController.isOpen))
        ? Theme.surface
        : "transparent"

    Behavior on color { ColorAnimation { duration: 120 } }

    Process {
        id: statProc
        command: [
            "sh", "-c",
            "head -n 1 /proc/stat; awk '/MemTotal|MemAvailable/ {print $2}' /proc/meminfo; cat /sys/class/drm/card*/device/gpu_busy_percent 2>/dev/null | head -n 1 || echo -1"
        ]
        running: true

        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                if (lines.length >= 1) {
                    const cols = lines[0].trim().split(/\s+/);
                    if (cols.length >= 5) {
                        const user = Number(cols[1]) || 0;
                        const nice = Number(cols[2]) || 0;
                        const sys = Number(cols[3]) || 0;
                        const idle = Number(cols[4]) || 0;
                        const iowait = Number(cols[5]) || 0;
                        const irq = Number(cols[6]) || 0;
                        const softirq = Number(cols[7]) || 0;
                        const total = user + nice + sys + idle + iowait + irq + softirq;
                        const idleAll = idle + iowait;

                        if (root.prevTotal > 0 && total > root.prevTotal) {
                            const dTotal = total - root.prevTotal;
                            const dIdle = idleAll - root.prevIdle;
                            root.cpuPct = Math.max(0, Math.min(100, Math.round(((dTotal - dIdle) / dTotal) * 100)));
                        }
                        root.prevTotal = total;
                        root.prevIdle = idleAll;
                    }
                }
                if (lines.length >= 3) {
                    const memTotal = Number(lines[1]) || 1;
                    const memAvail = Number(lines[2]) || 0;
                    root.ramPct = Math.max(0, Math.min(100, Math.round(((memTotal - memAvail) / memTotal) * 100)));
                }
                if (lines.length >= 4) {
                    const g = parseInt(lines[3].trim(), 10);
                    root.gpuPct = isNaN(g) ? -1 : g;
                }
            }
        }
    }

    Timer {
        interval: 2500
        running: root.visible
        repeat: true
        onTriggered: {
            if (!statProc.running) statProc.running = true;
        }
    }

    RowLayout {
        id: contentRow
        anchors.centerIn: parent
        spacing: 8

        // CPU
        RowLayout {
            spacing: 4

            Text {
                text: "󰻠"
                font.family: Theme.fontFamily
                font.pixelSize: 13
                color: root.cpuPct > 80 ? Theme.red : Theme.purple
            }

            Text {
                text: root.cpuPct + "%"
                font.family: Theme.fontFamily
                font.pixelSize: 11
                color: Theme.fgMuted
            }
        }

        // GPU
        RowLayout {
            visible: root.gpuPct >= 0
            spacing: 4

            Text {
                text: "󰢮"
                font.family: Theme.fontFamily
                font.pixelSize: 13
                color: root.gpuPct > 85 ? Theme.red : Theme.blue
            }

            Text {
                text: root.gpuPct + "%"
                font.family: Theme.fontFamily
                font.pixelSize: 11
                color: Theme.fgMuted
            }
        }

        // RAM
        RowLayout {
            spacing: 4

            Text {
                text: "󰍛"
                font.family: Theme.fontFamily
                font.pixelSize: 13
                color: root.ramPct > 85 ? Theme.red : Theme.cyan
            }

            Text {
                text: root.ramPct + "%"
                font.family: Theme.fontFamily
                font.pixelSize: 11
                color: Theme.fgMuted
            }
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (!root.systemMonitorController) return;
            const pos = root.mapToItem(null, root.width / 2, root.height);
            const leftOff = (root.parentWindow && root.parentWindow.margins) ? root.parentWindow.margins.left : 0;
            root.systemMonitorController.toggleAt(
                root.parentWindow ? root.parentWindow.screen : null,
                pos.x + leftOff
            );
        }
    }
}
