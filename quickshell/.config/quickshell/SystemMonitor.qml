import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io

Scope {
    id: root

    property bool isOpen: false
    property real openProgress: 0.0
    property var targetScreen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    property real anchorX: -1
    property var stats: null

    signal opened()

    readonly property string statsScript: Quickshell.env("HOME") + "/.config/quickshell/scripts/sys-stats.py"

    function resolveFocusedScreen() {
        const focused = Hyprland.focusedMonitor;
        if (focused) {
            for (let i = 0; i < Quickshell.screens.length; i++) {
                if (Quickshell.screens[i].name === focused.name) {
                    return Quickshell.screens[i];
                }
            }
        }
        return Quickshell.screens.length > 0 ? Quickshell.screens[0] : null;
    }

    function refresh() {
        if (!statsProc.running) statsProc.running = true;
    }

    function openAt(screenObj, xPos) {
        targetScreen = screenObj || resolveFocusedScreen();
        anchorX = (typeof xPos === "number" && xPos >= 0) ? xPos : -1;
        opened();
        isOpen = true;
        closeAnim.stop();
        openAnim.restart();
        refresh();
        focusTimer.restart();
    }

    function close() {
        if (!isOpen) return;
        isOpen = false;
        openAnim.stop();
        closeAnim.restart();
    }

    function toggleAt(screenObj, xPos) {
        if (isOpen) close();
        else openAt(screenObj, xPos);
    }

    function tempColor(c) {
        if (c === null || c === undefined) return Theme.fgDim;
        if (c >= 85) return Theme.red;
        if (c >= 72) return Theme.yellow;
        return Theme.green;
    }

    Process {
        id: statsProc
        running: false
        command: ["python3", root.statsScript]

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const parsed = JSON.parse(text.trim());
                    if (parsed && parsed.cpu) root.stats = parsed;
                } catch (e) {
                    // ignore
                }
            }
        }
    }

    Process {
        id: btopProc
        running: false
        command: ["kitty", "-e", "btop"]
    }

    Timer {
        interval: 2000
        running: root.isOpen
        repeat: true
        onTriggered: root.refresh()
    }

    NumberAnimation {
        id: openAnim
        target: root
        property: "openProgress"
        to: 1.0
        duration: 240
        easing.type: Easing.OutExpo
    }

    NumberAnimation {
        id: closeAnim
        target: root
        property: "openProgress"
        to: 0.0
        duration: 160
        easing.type: Easing.InCubic
    }

    Timer {
        id: focusTimer
        interval: 25
        repeat: false
        onTriggered: keyHost.forceActiveFocus()
    }

    PanelWindow {
        id: overlay
        screen: root.targetScreen
        visible: root.isOpen || root.openProgress > 0.001

        WlrLayershell.namespace: "quickshell:sysmon"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        color: "transparent"

        Rectangle {
            anchors.fill: parent
            color: "#18000000"
            opacity: root.openProgress

            MouseArea {
                anchors.fill: parent
                onClicked: root.close()
            }
        }

        Rectangle {
            id: card
            width: 380
            height: contentCol.implicitHeight + 28

            readonly property real targetX: root.anchorX >= 0
                ? Math.max(10, Math.min(overlay.width - width - 10, root.anchorX - width / 2))
                : (overlay.width - width) / 2

            x: targetX
            y: Config.barVariant === "vertical" ? 12 : (Config.barHeight + (Config.barVariant === "floating" ? 14 : 8))

            radius: 18
            color: Theme.bg
            border.color: Theme.border
            border.width: 1
            clip: true

            opacity: Math.min(1.0, root.openProgress * 1.45)
            scale: 0.94 + 0.06 * root.openProgress
            transformOrigin: Item.Top

            transform: Translate {
                y: (1.0 - root.openProgress) * -18
            }

            Behavior on color { ColorAnimation { duration: 150 } }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
            }

            Item {
                id: keyHost
                anchors.fill: parent
                focus: true
                Keys.onEscapePressed: root.close()
            }

            ColumnLayout {
                id: contentCol
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    margins: 14
                }
                spacing: 10

                // Header
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "󰄪"
                        font.family: Theme.fontFamily
                        font.pixelSize: 16
                        color: Theme.blue
                    }

                    Text {
                        text: "Monitor do Sistema"
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        font.bold: true
                        color: Theme.fg
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        visible: root.stats !== null
                        text: root.stats ? ("load " + root.stats.cpu.load) : ""
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        color: Theme.fgDim
                    }

                    Rectangle {
                        implicitWidth: btopTxt.implicitWidth + 14
                        implicitHeight: 24
                        radius: 8
                        color: btopMouse.containsMouse ? Theme.surfaceHi : Theme.bgAlt
                        border.color: Theme.border
                        border.width: 1

                        Text {
                            id: btopTxt
                            anchors.centerIn: parent
                            text: "󰆍 btop"
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            font.bold: true
                            color: Theme.cyan
                        }

                        MouseArea {
                            id: btopMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.close();
                                btopProc.running = false;
                                btopProc.running = true;
                            }
                        }
                    }
                }

                // Loading state
                Text {
                    visible: root.stats === null
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 12
                    Layout.bottomMargin: 12
                    text: "Lendo sensores..."
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    color: Theme.fgDim
                }

                // --- CPU CARD ---
                Rectangle {
                    visible: root.stats !== null
                    Layout.fillWidth: true
                    implicitHeight: cpuCol.implicitHeight + 18
                    radius: 13
                    color: Theme.bgDark
                    border.color: Theme.border
                    border.width: 1

                    ColumnLayout {
                        id: cpuCol
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: parent.top
                            margins: 9
                        }
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                text: "󰻠"
                                font.family: Theme.fontFamily
                                font.pixelSize: 15
                                color: Theme.purple
                            }

                            Text {
                                Layout.fillWidth: true
                                text: root.stats ? root.stats.cpu.model : "CPU"
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.bold: true
                                color: Theme.fg
                                elide: Text.ElideRight
                            }

                            Text {
                                visible: root.stats && root.stats.cpu.temp !== null
                                text: root.stats && root.stats.cpu.temp !== null ? (root.stats.cpu.temp + "°C") : ""
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.bold: true
                                color: root.stats ? root.tempColor(root.stats.cpu.temp) : Theme.fgDim
                            }

                            Text {
                                text: root.stats ? (root.stats.cpu.pct + "%") : "--"
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.purple
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            height: 6
                            radius: 3
                            color: Theme.surface
                            clip: true

                            Rectangle {
                                width: parent.width * (root.stats ? Math.min(1, root.stats.cpu.pct / 100.0) : 0)
                                height: parent.height
                                radius: 3
                                color: root.stats && root.stats.cpu.pct > 80 ? Theme.red : Theme.purple
                                Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                text: root.stats && root.stats.cpu.freq_ghz > 0 ? (root.stats.cpu.freq_ghz.toFixed(2) + " GHz") : ""
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                color: Theme.fgDim
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                visible: root.stats && root.stats.cpu.temp_ccd !== null
                                text: root.stats && root.stats.cpu.temp_ccd !== null ? ("CCD " + root.stats.cpu.temp_ccd + "°C") : ""
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                color: Theme.fgDim
                            }
                        }
                    }
                }

                // --- GPU CARD ---
                Rectangle {
                    visible: root.stats !== null && root.stats.gpu && root.stats.gpu.available
                    Layout.fillWidth: true
                    implicitHeight: gpuCol.implicitHeight + 18
                    radius: 13
                    color: Theme.bgDark
                    border.color: Theme.border
                    border.width: 1

                    ColumnLayout {
                        id: gpuCol
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: parent.top
                            margins: 9
                        }
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                text: "󰢮"
                                font.family: Theme.fontFamily
                                font.pixelSize: 15
                                color: Theme.blue
                            }

                            Text {
                                Layout.fillWidth: true
                                text: (root.stats && root.stats.gpu) ? root.stats.gpu.name : "GPU"
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.bold: true
                                color: Theme.fg
                                elide: Text.ElideRight
                            }

                            Text {
                                visible: root.stats && root.stats.gpu && root.stats.gpu.temp_edge !== null
                                text: (root.stats && root.stats.gpu && root.stats.gpu.temp_edge !== null) ? (root.stats.gpu.temp_edge + "°C") : ""
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.bold: true
                                color: (root.stats && root.stats.gpu) ? root.tempColor(root.stats.gpu.temp_edge) : Theme.fgDim
                            }

                            Text {
                                text: (root.stats && root.stats.gpu) ? (root.stats.gpu.pct + "%") : "--"
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.blue
                            }
                        }

                        // GPU core utilization bar
                        Rectangle {
                            Layout.fillWidth: true
                            height: 6
                            radius: 3
                            color: Theme.surface
                            clip: true

                            Rectangle {
                                width: parent.width * ((root.stats && root.stats.gpu) ? Math.min(1, root.stats.gpu.pct / 100.0) : 0)
                                height: parent.height
                                radius: 3
                                color: Theme.blue
                                Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            }
                        }

                        // VRAM bar + label
                        RowLayout {
                            Layout.fillWidth: true
                            visible: root.stats && root.stats.gpu && root.stats.gpu.vram_total_gb > 0

                            Text {
                                text: "VRAM"
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                color: Theme.fgDim
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                text: (root.stats && root.stats.gpu)
                                    ? (root.stats.gpu.vram_used_gb.toFixed(1) + " / " + root.stats.gpu.vram_total_gb.toFixed(1) + " GB (" + root.stats.gpu.vram_pct + "%)")
                                    : ""
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                font.bold: true
                                color: Theme.fgMuted
                            }
                        }

                        Rectangle {
                            visible: root.stats && root.stats.gpu && root.stats.gpu.vram_total_gb > 0
                            Layout.fillWidth: true
                            height: 5
                            radius: 3
                            color: Theme.surface
                            clip: true

                            Rectangle {
                                width: parent.width * ((root.stats && root.stats.gpu) ? Math.min(1, root.stats.gpu.vram_pct / 100.0) : 0)
                                height: parent.height
                                radius: 3
                                color: (root.stats && root.stats.gpu && root.stats.gpu.vram_pct > 85) ? Theme.yellow : Theme.cyan
                                Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            }
                        }

                        // Detailed GPU sensors (Hotspot, Mem, Power, Fan)
                        Text {
                            Layout.fillWidth: true
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            color: Theme.fgDim
                            elide: Text.ElideRight
                            text: {
                                if (!root.stats || !root.stats.gpu) return "";
                                const g = root.stats.gpu;
                                const parts = [];
                                if (g.temp_junction !== null && g.temp_junction !== undefined) parts.push("Hotspot " + g.temp_junction + "°C");
                                if (g.temp_mem !== null && g.temp_mem !== undefined) parts.push("Mem " + g.temp_mem + "°C");
                                if (g.power_w !== null && g.power_w !== undefined) parts.push(g.power_w + "W");
                                if (g.fan_rpm !== null && g.fan_rpm !== undefined) parts.push(g.fan_rpm + " RPM");
                                return parts.join(" · ");
                            }
                        }
                    }
                }

                // --- RAM + NVMe CARD ---
                Rectangle {
                    visible: root.stats !== null
                    Layout.fillWidth: true
                    implicitHeight: memCol.implicitHeight + 18
                    radius: 13
                    color: Theme.bgDark
                    border.color: Theme.border
                    border.width: 1

                    ColumnLayout {
                        id: memCol
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: parent.top
                            margins: 9
                        }
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                text: "󰍛"
                                font.family: Theme.fontFamily
                                font.pixelSize: 15
                                color: Theme.cyan
                            }

                            Text {
                                text: "Memória RAM"
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.bold: true
                                color: Theme.fg
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                text: root.stats
                                    ? (root.stats.mem.used_gb.toFixed(1) + " / " + root.stats.mem.total_gb.toFixed(1) + " GB")
                                    : ""
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                color: Theme.fgMuted
                            }

                            Text {
                                text: root.stats ? (root.stats.mem.pct + "%") : "--"
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.cyan
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            height: 6
                            radius: 3
                            color: Theme.surface
                            clip: true

                            Rectangle {
                                width: parent.width * (root.stats ? Math.min(1, root.stats.mem.pct / 100.0) : 0)
                                height: parent.height
                                radius: 3
                                color: root.stats && root.stats.mem.pct > 85 ? Theme.red : Theme.cyan
                                Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                visible: root.stats && root.stats.mem.swap_total_gb > 0
                                text: root.stats
                                    ? ("Swap " + root.stats.mem.swap_used_gb.toFixed(1) + "/" + root.stats.mem.swap_total_gb.toFixed(1) + " GB")
                                    : ""
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                color: Theme.fgDim
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                visible: root.stats && root.stats.nvme && root.stats.nvme.length > 0
                                text: {
                                    if (!root.stats || !root.stats.nvme) return "";
                                    return root.stats.nvme.map(n => n.name + " " + n.temp + "°C").join(" · ");
                                }
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                color: Theme.fgDim
                            }
                        }
                    }
                }

                // --- TOP PROCESSES ---
                Rectangle {
                    visible: root.stats !== null && root.stats.top_procs && root.stats.top_procs.length > 0
                    Layout.fillWidth: true
                    implicitHeight: procCol.implicitHeight + 16
                    radius: 13
                    color: Theme.bgDark
                    border.color: Theme.border
                    border.width: 1

                    ColumnLayout {
                        id: procCol
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: parent.top
                            margins: 8
                        }
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                text: "Top processos"
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                font.bold: true
                                color: Theme.fgDim
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                text: "CPU   RAM"
                                font.family: Theme.fontFamily
                                font.pixelSize: 9
                                color: Theme.fgDim
                            }
                        }

                        Repeater {
                            model: (root.stats && root.stats.top_procs) ? root.stats.top_procs : []

                            delegate: RowLayout {
                                required property var modelData
                                Layout.fillWidth: true
                                spacing: 8

                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.name
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 10
                                    color: Theme.fgMuted
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.preferredWidth: 38
                                    horizontalAlignment: Text.AlignRight
                                    text: modelData.cpu + "%"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 10
                                    color: Theme.purple
                                }

                                Text {
                                    Layout.preferredWidth: 38
                                    horizontalAlignment: Text.AlignRight
                                    text: modelData.mem + "%"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 10
                                    color: Theme.cyan
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
