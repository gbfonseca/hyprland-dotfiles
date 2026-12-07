import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import "../.."

ColumnLayout {
    id: root

    required property var notificationsController
    required property var settingsController
    required property var powerMenuController
    signal requestClose()

    spacing: 10

    property string uptimeText: "Up 0m"
    property bool wifiEnabled: true
    property string wifiLabel: "Wi-Fi"
    property bool btPowered: false
    property string powerProfile: "balanced"

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property bool hasAudio: sink !== null && sink.audio !== null
    readonly property bool muted: hasAudio ? sink.audio.muted : false
    readonly property real volume: hasAudio ? sink.audio.volume : 0
    readonly property int volumePct: Math.round(volume * 100)

    PwObjectTracker {
        objects: root.sink ? [root.sink] : []
    }

    function refreshStatus() {
        if (!statusProc.running) statusProc.running = true;
    }

    function runCmd(args) {
        actionProc.command = args;
        actionProc.running = false;
        actionProc.running = true;
    }

    function cyclePowerProfile() {
        const order = ["power-saver", "balanced", "performance"];
        const idx = order.indexOf(powerProfile);
        const next = order[(idx + 1) % order.length];
        powerProfile = next;
        runCmd(["powerprofilesctl", "set", next]);
    }

    Process {
        id: statusProc
        running: false
        command: [
            "sh", "-c",
            "printf 'UPSEC:%s\\n' \"$(cut -d. -f1 /proc/uptime)\"; " +
            "echo \"WIFI:$(nmcli radio wifi 2>/dev/null || echo disabled)\"; " +
            "echo \"ETH:$(nmcli -t -f TYPE,STATE device 2>/dev/null | grep -q '^ethernet:connected' && echo yes || echo no)\"; " +
            "echo \"BT:$(bluetoothctl show 2>/dev/null | awk '/Powered:/ {print $2; exit}')\"; " +
            "echo \"PWR:$(powerprofilesctl get 2>/dev/null || echo balanced)\""
        ]

        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                let ethConnected = false;
                for (let i = 0; i < lines.length; i++) {
                    const line = lines[i];
                    if (line.startsWith("UPSEC:")) {
                        const secs = parseInt(line.slice(6).trim(), 10) || 0;
                        const totalMin = Math.floor(secs / 60);
                        const hours = Math.floor(totalMin / 60);
                        const mins = totalMin % 60;
                        root.uptimeText = hours > 0 ? ("Up " + hours + "h " + mins + "m") : ("Up " + mins + "m");
                    } else if (line.startsWith("WIFI:")) {
                        root.wifiEnabled = (line.slice(5).trim() === "enabled");
                    } else if (line.startsWith("ETH:")) {
                        ethConnected = (line.slice(4).trim() === "yes");
                    } else if (line.startsWith("BT:")) {
                        root.btPowered = (line.slice(3).trim() === "yes");
                    } else if (line.startsWith("PWR:")) {
                        const p = line.slice(4).trim();
                        if (p.length > 0) root.powerProfile = p;
                    }
                }
                root.wifiLabel = ethConnected ? "Ethernet" : (root.wifiEnabled ? "Wi-Fi" : "Wi-Fi off");
            }
        }
    }

    Process {
        id: actionProc
        running: false
        onExited: refreshTimer.restart()
    }

    Timer {
        id: refreshTimer
        interval: 350
        repeat: false
        onTriggered: root.refreshStatus()
    }

    Component.onCompleted: refreshStatus()

    // Reusable Quick Toggle Pill
    component ToggleTile: Rectangle {
        id: tile
        required property string icon
        required property string label
        property string sublabel: ""
        required property bool active
        signal clicked()
        signal secondaryClicked()

        Layout.fillWidth: true
        implicitHeight: 46
        radius: 14
        color: active
            ? Theme.blue
            : (tileMouse.containsMouse ? Theme.surfaceHi : Theme.surface)

        Behavior on color { ColorAnimation { duration: 140 } }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 10
            spacing: 8

            Text {
                text: tile.icon
                font.family: Theme.fontFamily
                font.pixelSize: 16
                color: tile.active ? Theme.bgDark : Theme.fgMuted
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                Text {
                    Layout.fillWidth: true
                    text: tile.label
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                    color: tile.active ? Theme.bgDark : Theme.fg
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    visible: tile.sublabel.length > 0
                    text: tile.sublabel
                    font.family: Theme.fontFamily
                    font.pixelSize: 9
                    color: tile.active ? Theme.bgAlt : Theme.fgDim
                    elide: Text.ElideRight
                }
            }
        }

        MouseArea {
            id: tileMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: (mouse) => mouse.button === Qt.RightButton ? tile.secondaryClicked() : tile.clicked()
        }
    }

    // --- 1. TOP HEADER: Uptime + Action Buttons ---
    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        RowLayout {
            spacing: 6

            Text {
                text: "󰣇"
                font.family: Theme.fontFamily
                font.pixelSize: 17
                color: Theme.blue
            }

            Text {
                text: root.uptimeText
                font.family: Theme.fontFamily
                font.pixelSize: 12
                font.bold: true
                color: Theme.fg
            }
        }

        Item { Layout.fillWidth: true }

        // Reload Quickshell
        Rectangle {
            implicitWidth: 30
            implicitHeight: 30
            radius: 15
            color: relMouse.containsMouse ? Theme.surfaceHi : Theme.bgAlt

            Behavior on color { ColorAnimation { duration: 120 } }

            Text {
                anchors.centerIn: parent
                text: "󰑐"
                font.family: Theme.fontFamily
                font.pixelSize: 14
                color: Theme.fgMuted
            }

            MouseArea {
                id: relMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.runCmd(["sh", "-c", "quickshell kill; sleep 0.2; quickshell -d"])
            }
        }

        // Open Settings
        Rectangle {
            implicitWidth: 30
            implicitHeight: 30
            radius: 15
            color: setMouse.containsMouse ? Theme.surfaceHi : Theme.bgAlt

            Behavior on color { ColorAnimation { duration: 120 } }

            Text {
                anchors.centerIn: parent
                text: "󰒓"
                font.family: Theme.fontFamily
                font.pixelSize: 14
                color: Theme.blue
            }

            MouseArea {
                id: setMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.requestClose();
                    if (root.settingsController) root.settingsController.open();
                }
            }
        }

        // Open Power Menu
        Rectangle {
            implicitWidth: 30
            implicitHeight: 30
            radius: 15
            color: pwrMouse.containsMouse ? Theme.surfaceHi : Theme.bgAlt

            Behavior on color { ColorAnimation { duration: 120 } }

            Text {
                anchors.centerIn: parent
                text: "󰐥"
                font.family: Theme.fontFamily
                font.pixelSize: 14
                color: Theme.red
            }

            MouseArea {
                id: pwrMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.requestClose();
                    if (root.powerMenuController) root.powerMenuController.open();
                }
            }
        }
    }

    // --- 2. MATERIAL YOU THICK VOLUME SLIDER PILL ---
    Rectangle {
        id: volTrack
        Layout.fillWidth: true
        implicitHeight: 34
        radius: 14
        color: Theme.surface
        clip: true

        readonly property real frac: root.muted ? 0 : Math.max(0, Math.min(1, root.volume))

        function setFromX(mx) {
            if (!root.hasAudio) return;
            const ratio = Math.max(0.0, Math.min(1.0, mx / volTrack.width));
            root.sink.audio.volume = ratio;
            if (root.sink.audio.muted && ratio > 0) {
                root.sink.audio.muted = false;
            }
        }

        // Filled accent track
        Rectangle {
            anchors {
                left: parent.left
                top: parent.top
                bottom: parent.bottom
            }
            width: Math.max(36, parent.width * volTrack.frac)
            radius: 14
            color: root.muted ? Theme.surfaceHi : Theme.blue

            Behavior on width { NumberAnimation { duration: 80; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: 140 } }
        }

        // Left mute icon button
        Item {
            id: muteBtn
            anchors {
                left: parent.left
                top: parent.top
                bottom: parent.bottom
            }
            width: 36
            z: 2

            Text {
                anchors.centerIn: parent
                font.family: Theme.fontFamily
                font.pixelSize: 15
                color: root.muted ? Theme.red : Theme.bgDark
                text: {
                    if (root.muted || root.volumePct === 0) return "󰝟";
                    if (root.volumePct < 35) return "󰕿";
                    if (root.volumePct < 70) return "󰖀";
                    return "󰕾";
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (root.hasAudio) root.sink.audio.muted = !root.sink.audio.muted;
                }
            }
        }

        // Right percentage label
        Text {
            anchors {
                right: parent.right
                rightMargin: 12
                verticalCenter: parent.verticalCenter
            }
            z: 2
            text: root.hasAudio ? (root.muted ? "Mute" : root.volumePct + "%") : "--"
            font.family: Theme.fontFamily
            font.pixelSize: 11
            font.bold: true
            color: volTrack.frac > 0.85 && !root.muted ? Theme.bgDark : Theme.fg
        }

        MouseArea {
            anchors {
                left: muteBtn.right
                right: parent.right
                top: parent.top
                bottom: parent.bottom
            }
            cursorShape: Qt.PointingHandCursor
            onPressed: (m) => volTrack.setFromX(m.x + muteBtn.width)
            onPositionChanged: (m) => { if (pressed) volTrack.setFromX(m.x + muteBtn.width); }
        }
    }

    // --- 3. QUICK TOGGLES GRID (2x3) ---
    GridLayout {
        Layout.fillWidth: true
        columns: 3
        columnSpacing: 8
        rowSpacing: 8

        ToggleTile {
            icon: root.wifiLabel === "Ethernet" ? "󰈀" : (root.wifiEnabled ? "󰤨" : "󰤭")
            label: root.wifiLabel
            sublabel: root.wifiEnabled ? "Ativo" : "Desligado"
            active: root.wifiEnabled || root.wifiLabel === "Ethernet"
            onClicked: {
                const next = !root.wifiEnabled;
                root.wifiEnabled = next;
                root.runCmd(["nmcli", "radio", "wifi", next ? "on" : "off"]);
            }
            onSecondaryClicked: if (root.settingsController) root.settingsController.open("network")
        }

        ToggleTile {
            icon: root.btPowered ? "󰂯" : "󰂲"
            label: "Bluetooth"
            sublabel: root.btPowered ? "Ligado" : "Desligado"
            active: root.btPowered
            onClicked: {
                const next = !root.btPowered;
                root.btPowered = next;
                root.runCmd(["bluetoothctl", "power", next ? "on" : "off"]);
            }
            onSecondaryClicked: if (root.settingsController) root.settingsController.open("bluetooth")
        }

        ToggleTile {
            icon: root.powerProfile === "performance" ? "󰓅" : (root.powerProfile === "power-saver" ? "󰾆" : "󰾅")
            label: "Energia"
            sublabel: root.powerProfile === "performance" ? "Max" : (root.powerProfile === "power-saver" ? "Eco" : "Balanc.")
            active: root.powerProfile === "performance"
            onClicked: root.cyclePowerProfile()
        }

        ToggleTile {
            icon: (root.notificationsController && root.notificationsController.dnd) ? "󰂛" : "󰂚"
            label: "DND"
            sublabel: (root.notificationsController && root.notificationsController.dnd) ? "Silencioso" : "Normal"
            active: root.notificationsController ? root.notificationsController.dnd : false
            onClicked: {
                if (root.notificationsController) root.notificationsController.toggleDnd();
            }
        }

        ToggleTile {
            icon: "󰂵"
            label: "Blur"
            sublabel: Config.hyprBlurEnabled ? "Ativo" : "Desligado"
            active: Config.hyprBlurEnabled
            onClicked: {
                Config.hyprBlurEnabled = !Config.hyprBlurEnabled;
                Config.scheduleSave();
            }
        }

        ToggleTile {
            icon: "󰔟"
            label: "Animações"
            sublabel: Config.hyprAnimationsEnabled ? "Ativas" : "Deslig."
            active: Config.hyprAnimationsEnabled
            onClicked: {
                Config.hyprAnimationsEnabled = !Config.hyprAnimationsEnabled;
                Config.scheduleSave();
            }
        }
    }
}
