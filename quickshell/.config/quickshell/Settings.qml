import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Networking
import Quickshell.Bluetooth
import "components"

Scope {
    id: root

    property bool isOpen: false
    property real openProgress: 0.0
    property var targetScreen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    property string activeTab: "themes"
    property var wallpaperList: []
    property string wallpaperFilter: "all"   // "all" | "live" | "image"
    property bool hypridleInstalled: true

    readonly property var filteredWallpapers: {
        if (wallpaperFilter === "live") return wallpaperList.filter(w => w.live);
        if (wallpaperFilter === "image") return wallpaperList.filter(w => !w.live);
        return wallpaperList;
    }

    signal opened()

    readonly property bool hasWifi: Networking.devices.values.some(d => d.type === DeviceType.Wifi)
    readonly property bool hasBluetooth: Bluetooth.adapters.values.length > 0

    readonly property var tabs: [
        { id: "network",   icon: "󰤨", label: "Rede",      available: hasWifi },
        { id: "bluetooth", icon: "󰂯", label: "Bluetooth", available: hasBluetooth },
        { id: "audio",     icon: "󰓃", label: "Áudio" },
        { id: "monitors",  icon: "󰍹", label: "Monitores" },
        { id: "themes",    icon: "󰏘", label: "Temas" },
        { id: "wallpaper", icon: "󰸉", label: "Wallpaper" },
        { id: "bar",       icon: "󱂬", label: "Barra" },
        { id: "hyprland",  icon: "󰖲", label: "Hyprland" },
        { id: "launcher",  icon: "󰍉", label: "Launcher" },
        { id: "power",     icon: "󱐋", label: "Energia" }
    ].filter(t => t.available !== false)

    // Se o adaptador sumir com a aba aberta (USB removido, rfkill), cai na primeira aba.
    readonly property var currentTab: tabs.find(t => t.id === activeTab) || tabs[0]

    readonly property var audioSinks: {
        const out = [];
        const all = Pipewire.nodes.values;
        for (let i = 0; i < all.length; i++) {
            const n = all[i];
            if (n && n.isSink && !n.isStream && n.audio) out.push(n);
        }
        return out;
    }

    readonly property var audioSources: {
        const out = [];
        const all = Pipewire.nodes.values;
        for (let i = 0; i < all.length; i++) {
            const n = all[i];
            if (n && !n.isSink && !n.isStream && n.audio && !(n.name || "").endsWith(".monitor")) out.push(n);
        }
        return out;
    }

    function sinkLabel(n) {
        if (!n) return "";
        return n.nickname || n.description || n.name || "Dispositivo";
    }

    function sinkIcon(n) {
        const d = ((n && (n.description || n.name)) || "").toLowerCase();
        if (d.includes("hdmi") || d.includes("displayport") || d.includes("/dp")) return "󰍹";
        if (d.includes("usb") || d.includes("fosi") || d.includes("dac")) return "󰋋";
        if (d.includes("iec958") || d.includes("digital")) return "󰓃";
        return "󰕾";
    }

    PwObjectTracker {
        objects: root.audioSinks.concat(root.audioSources)
    }

    // Quickshell só expõe nós; as portas (fone, mic do headset) vêm do pactl. Em combo jack
    // (ex. Dell ALC3204) a presença do mic é "unknown", então o WirePlumber não troca sozinho.
    property var audioPorts: ({})

    readonly property var portLabels: ({
        "analog-output-speaker": "Alto-falantes",
        "analog-output-headphones": "Fone de ouvido",
        "analog-output-lineout": "Saída de linha",
        "analog-input-internal-mic": "Microfone interno",
        "analog-input-headset-mic": "Microfone do headset",
        "analog-input-headphone-mic": "Microfone externo",
        "analog-input-mic": "Microfone",
        "analog-input-linein": "Entrada de linha"
    })

    function portLabel(p) {
        return portLabels[p.name] || p.description || p.name;
    }

    function portIcon(name) {
        if (name.includes("headset")) return "󰋎";
        if (name.includes("headphone")) return name.includes("mic") ? "󰍬" : "󰋋";
        if (name.includes("speaker")) return "󰕾";
        if (name.includes("hdmi")) return "󰍹";
        if (name.includes("line")) return "󰓃";
        return "󰍬";
    }

    function refreshAudioPorts() {
        if (!audioPortsProc.running) audioPortsProc.running = true;
    }

    function setAudioPort(node, port) {
        const next = Object.assign({}, audioPorts);
        if (next[node.name]) next[node.name] = Object.assign({}, next[node.name], { active: port });
        audioPorts = next;

        audioPortSetProc.command = ["pactl", node.isSink ? "set-sink-port" : "set-source-port", node.name, port];
        audioPortSetProc.running = true;
        if (node.isSink) Pipewire.preferredDefaultAudioSink = node;
        else Pipewire.preferredDefaultAudioSource = node;
    }

    Process {
        id: audioPortsProc
        running: false
        command: ["sh", "-c", "printf '{\"sinks\":'; pactl -f json list sinks; printf ',\"sources\":'; pactl -f json list sources; printf '}'"]

        stdout: StdioCollector {
            onStreamFinished: {
                let data;
                try { data = JSON.parse(text); } catch (e) { return; }
                const out = {};
                const all = (data.sinks || []).concat(data.sources || []);
                for (let i = 0; i < all.length; i++) {
                    const d = all[i];
                    const ports = (d.ports || [])
                        .filter(p => p.availability !== "not available")
                        .sort((a, b) => b.priority - a.priority);
                    out[d.name] = { active: d.active_port, ports: ports };
                }
                root.audioPorts = out;
            }
        }
    }

    Process {
        id: audioPortSetProc
        running: false
        onExited: root.refreshAudioPorts()
    }

    Process {
        id: audioEventsProc
        running: root.isOpen && root.currentTab.id === "audio"
        command: ["pactl", "subscribe"]
        onRunningChanged: if (running) root.refreshAudioPorts()

        stdout: SplitParser {
            onRead: (line) => {
                if (/'(change|new|remove)' on (sink|source|card) /.test(line)) audioPortsDebounce.restart();
            }
        }
    }

    Timer {
        id: audioPortsDebounce
        interval: 150
        onTriggered: root.refreshAudioPorts()
    }

    readonly property var powerProfiles: [
        { id: "power-saver", icon: "󰾆", label: "Eco",        desc: "Menor consumo",     color: Theme.green },
        { id: "balanced",    icon: "󰾅", label: "Balanceado", desc: "Uso diário",        color: Theme.blue },
        { id: "performance", icon: "󰓅", label: "Performance",desc: "Desempenho máximo", color: Theme.red }
    ]

    readonly property var schemes: [
        { id: "tonal",   label: "Tonal" },
        { id: "vibrant", label: "Vibrante" },
        { id: "neutral", label: "Neutro" }
    ]

    readonly property var barVariants: [
        { id: "floating", icon: "󱂬", label: "Flutuante", desc: "3 grupos no topo" },
        { id: "unified",  icon: "󰘔", label: "Unificada", desc: "Barra cheia no topo" },
        { id: "vertical", icon: "󰕮", label: "Vertical",  desc: "Lateral esquerda" }
    ]

    function fileNameOf(path) {
        if (!path) return "Nenhum";
        const idx = path.lastIndexOf("/");
        return idx >= 0 ? path.slice(idx + 1) : path;
    }

    function scanWallpapers() {
        if (!scanProc.running) scanProc.running = true;
    }

    function applyWallpaper(path) {
        if (!path || path.length === 0) return;
        Config.wallpaperPath = path;
        Config.liveWallpaperPaused = false;
        Config.scheduleSave();
        if (Config.autoThemeFromWallpaper) {
            Theme.generateFromWallpaper(path, Config.wallpaperScheme);
        }
    }

    function pickWallpaperFile() {
        close();
        pickProc.running = false;
        pickProc.running = true;
    }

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

    function hasTab(id) {
        return tabs.some(t => t.id === id);
    }

    function open(tabId) {
        if (typeof tabId === "string" && hasTab(tabId)) {
            activeTab = tabId;
        }
        targetScreen = resolveFocusedScreen();
        opened();
        isOpen = true;
        closeAnim.stop();
        openAnim.restart();
        focusTimer.restart();
        scanWallpapers();
        if (!powerCheckProc.running) powerCheckProc.running = true;
        if (currentTab.id === "monitors") monitorsPanel.refreshMonitors();
    }

    function close() {
        if (!isOpen) return;
        isOpen = false;
        openAnim.stop();
        closeAnim.restart();
    }

    function toggle() {
        if (isOpen) {
            close();
        } else {
            open();
        }
    }

    Process {
        id: powerCheckProc
        running: false
        command: [
            "sh", "-c",
            "printf 'PROF:%s\\n' \"$(powerprofilesctl get 2>/dev/null || echo balanced)\"; " +
            "printf 'IDLE:%s\\n' \"$(command -v hypridle >/dev/null 2>&1 && echo 1 || echo 0)\""
        ]

        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                for (let i = 0; i < lines.length; i++) {
                    if (lines[i].startsWith("PROF:")) {
                        const p = lines[i].slice(5).trim();
                        if (p === "power-saver" || p === "balanced" || p === "performance") {
                            Config.powerProfile = p;
                        }
                    } else if (lines[i].startsWith("IDLE:")) {
                        root.hypridleInstalled = (lines[i].slice(5).trim() === "1");
                    }
                }
            }
        }
    }

    Process {
        id: powerActionProc
        running: false
    }

    Process {
        id: scanProc
        running: false
        command: ["python3", Quickshell.env("HOME") + "/.config/quickshell/scripts/wallpaper-scan.py"]

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const parsed = JSON.parse(text.trim());
                    if (Array.isArray(parsed)) {
                        root.wallpaperList = parsed;
                    }
                } catch (e) {
                    console.warn("Settings: failed to parse wallpaper-scan output:", e);
                }
            }
        }
    }

    Process {
        id: pickProc
        running: false
        command: [
            "sh", "-c",
            "f=$(zenity --file-selection --title='Escolher Wallpaper (Imagem ou Vídeo)' " +
            "--file-filter='Wallpapers (Imagens e Vídeos) | *.jpg *.jpeg *.png *.webp *.gif *.mp4 *.webm *.mkv *.mov *.m4v *.JPG *.JPEG *.PNG *.WEBP *.GIF *.MP4 *.WEBM *.MKV *.MOV' " +
            "--file-filter='Live Wallpapers (Vídeo / GIF) | *.mp4 *.webm *.mkv *.mov *.m4v *.gif *.MP4 *.WEBM *.MKV *.MOV *.GIF' " +
            "--file-filter='Imagens Estáticas | *.jpg *.jpeg *.png *.webp *.JPG *.JPEG *.PNG *.WEBP' 2>/dev/null); " +
            "if [ -n \"$f\" ] && [ -f \"$f\" ]; then mkdir -p \"$HOME/.local/share/wallpapers\"; base=$(basename \"$f\"); dest=\"$HOME/.local/share/wallpapers/$base\"; [ \"$f\" != \"$dest\" ] && cp -f \"$f\" \"$dest\"; printf '%s' \"$dest\"; fi"
        ]

        stdout: StdioCollector {
            onStreamFinished: {
                const chosen = text.trim();
                if (chosen.length > 0) {
                    root.applyWallpaper(chosen);
                }
                root.open("wallpaper");
            }
        }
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

    // Reusable Toggle Switch row
    component SettingSwitch: Rectangle {
        id: swRow
        required property string label
        property string sublabel: ""
        required property bool checked
        signal toggled(bool value)

        Layout.fillWidth: true
        implicitHeight: sublabel.length > 0 ? 54 : 44
        radius: 12
        color: swMouse.containsMouse ? Theme.bgAlt : "transparent"

        Behavior on color { ColorAnimation { duration: 110 } }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            spacing: 12

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                    text: swRow.label
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    color: Theme.fg
                }

                Text {
                    visible: swRow.sublabel.length > 0
                    text: swRow.sublabel
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.fgDim
                }
            }

            Rectangle {
                implicitWidth: 42
                implicitHeight: 24
                radius: 12
                color: swRow.checked ? Theme.blue : Theme.surface

                Behavior on color { ColorAnimation { duration: 140 } }

                Rectangle {
                    width: 18
                    height: 18
                    radius: 9
                    anchors.verticalCenter: parent.verticalCenter
                    x: swRow.checked ? parent.width - width - 3 : 3
                    color: swRow.checked ? Theme.bgDark : Theme.fgMuted

                    Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                }
            }
        }

        MouseArea {
            id: swMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: swRow.toggled(!swRow.checked)
        }
    }

    // Reusable Slider row
    component SettingSlider: Rectangle {
        id: slRow
        required property string label
        required property real value
        required property real from
        required property real to
        property real step: 1
        property string suffix: ""
        property string zeroLabel: ""
        property int decimals: 0
        signal moved(real newValue)

        Layout.fillWidth: true
        implicitHeight: 58
        radius: 12
        color: Theme.bgAlt

        function setFromX(mx) {
            const ratio = Math.max(0, Math.min(1, mx / track.width));
            const raw = from + ratio * (to - from);
            const snapped = Math.round(raw / step) * step;
            const clamped = Math.max(from, Math.min(to, snapped));
            moved(clamped);
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            anchors.topMargin: 8
            anchors.bottomMargin: 8
            spacing: 8

            RowLayout {
                Layout.fillWidth: true

                Text {
                    text: slRow.label
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    color: Theme.fg
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: (slRow.zeroLabel.length > 0 && Math.round(slRow.value) === 0)
                        ? slRow.zeroLabel
                        : ((slRow.decimals > 0 ? slRow.value.toFixed(slRow.decimals) : Math.round(slRow.value)) + slRow.suffix)
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.blue
                }
            }

            Item {
                id: track
                Layout.fillWidth: true
                implicitHeight: 16

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 6
                    radius: 3
                    color: Theme.surface

                    Rectangle {
                        readonly property real frac: (slRow.to > slRow.from)
                            ? Math.max(0, Math.min(1, (slRow.value - slRow.from) / (slRow.to - slRow.from)))
                            : 0
                        width: parent.width * frac
                        height: parent.height
                        radius: 3
                        color: Theme.blue
                    }
                }

                Rectangle {
                    readonly property real frac: (slRow.to > slRow.from)
                        ? Math.max(0, Math.min(1, (slRow.value - slRow.from) / (slRow.to - slRow.from)))
                        : 0
                    width: 14
                    height: 14
                    radius: 7
                    anchors.verticalCenter: parent.verticalCenter
                    x: Math.max(0, Math.min(parent.width - width, frac * parent.width - width / 2))
                    color: Theme.fg
                    border.color: Theme.blue
                    border.width: 2
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onPressed: (mouse) => slRow.setFromX(mouse.x)
                    onPositionChanged: (mouse) => {
                        if (pressed) slRow.setFromX(mouse.x);
                    }
                }
            }
        }
    }

    PanelWindow {
        id: overlay
        screen: root.targetScreen
        visible: root.isOpen || root.openProgress > 0.001

        WlrLayershell.namespace: "quickshell:settings"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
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
            color: "#6616161e"
            opacity: root.openProgress

            MouseArea {
                anchors.fill: parent
                onClicked: root.close()
            }
        }

        Rectangle {
            id: modal
            width: 760
            height: 560
            anchors.centerIn: parent
            radius: 20
            color: Theme.bgDrawer
            border.color: Theme.border
            border.width: 1
            clip: true

            opacity: Math.min(1.0, root.openProgress * 1.4)
            scale: 0.94 + 0.06 * root.openProgress

            Behavior on color { ColorAnimation { duration: 160 } }
            Behavior on border.color { ColorAnimation { duration: 160 } }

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

            RowLayout {
                anchors.fill: parent
                spacing: 0

                // --- LEFT SIDEBAR ---
                Rectangle {
                    Layout.preferredWidth: 184
                    Layout.fillHeight: true
                    color: Theme.bgDark

                    Behavior on color { ColorAnimation { duration: 160 } }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.bottomMargin: 10
                            spacing: 8

                            Text {
                                text: "󰒓"
                                font.family: Theme.fontFamily
                                font.pixelSize: 18
                                color: Theme.blue
                            }

                            Text {
                                text: "Configurações"
                                font.family: Theme.fontFamily
                                font.pixelSize: 14
                                font.bold: true
                                color: Theme.fg
                            }
                        }

                        Repeater {
                            model: root.tabs

                            delegate: Rectangle {
                                id: tabBtn
                                required property var modelData
                                required property int index

                                readonly property bool isCurrent: root.currentTab.id === modelData.id

                                Layout.fillWidth: true
                                implicitHeight: 34
                                radius: 10
                                color: isCurrent
                                    ? Theme.surface
                                    : (tabMouse.containsMouse ? Theme.bgAlt : "transparent")

                                Behavior on color { ColorAnimation { duration: 120 } }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 10

                                    Text {
                                        Layout.preferredWidth: 18
                                        horizontalAlignment: Text.AlignHCenter
                                        text: tabBtn.modelData.icon
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 15
                                        color: tabBtn.isCurrent ? Theme.blue : Theme.fgDim
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: tabBtn.modelData.label
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 13
                                        font.bold: tabBtn.isCurrent
                                        color: tabBtn.isCurrent ? Theme.fg : Theme.fgMuted
                                    }
                                }

                                MouseArea {
                                    id: tabMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.activeTab = tabBtn.modelData.id;
                                        flick.contentY = 0;
                                        if (tabBtn.modelData.id === "wallpaper") root.scanWallpapers();
                                        if (tabBtn.modelData.id === "monitors" && !monitorsPanel.dirty) monitorsPanel.refreshMonitors();
                                    }
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }

                        // Reset button
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 34
                            radius: 10
                            color: resetMouse.containsMouse ? Theme.surface : Theme.bgAlt
                            border.color: Theme.border
                            border.width: 1

                            Behavior on color { ColorAnimation { duration: 120 } }

                            Text {
                                anchors.centerIn: parent
                                text: "󰑐 Restaurar padrões"
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                color: Theme.fgMuted
                            }

                            MouseArea {
                                id: resetMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Config.resetDefaults()
                            }
                        }
                    }
                }

                // Divider
                Rectangle {
                    Layout.preferredWidth: 1
                    Layout.fillHeight: true
                    color: Theme.border
                }

                // --- RIGHT CONTENT AREA ---
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 0

                    // Top bar with active tab title + close button
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.margins: 16
                        Layout.bottomMargin: 10

                        Text {
                            text: root.currentTab.label
                            font.family: Theme.fontFamily
                            font.pixelSize: 16
                            font.bold: true
                            color: Theme.fg
                        }

                        Item { Layout.fillWidth: true }

                        Rectangle {
                            implicitWidth: 28
                            implicitHeight: 28
                            radius: 8
                            color: closeBtnMouse.containsMouse ? Theme.surfaceHi : Theme.bgAlt

                            Text {
                                anchors.centerIn: parent
                                text: "󰅖"
                                font.family: Theme.fontFamily
                                font.pixelSize: 14
                                color: Theme.fgMuted
                            }

                            MouseArea {
                                id: closeBtnMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.close()
                            }
                        }
                    }

                    // Scrollable tab content
                    Flickable {
                        id: flick
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.leftMargin: 16
                        Layout.rightMargin: 16
                        Layout.bottomMargin: 16
                        clip: true
                        contentWidth: width
                        contentHeight: pageStack.implicitHeight
                        boundsBehavior: Flickable.StopAtBounds
                        interactive: !monitorsPanel.isDragging

                        ColumnLayout {
                            id: pageStack
                            width: flick.width
                            spacing: 8

                            // === TAB: TEMAS ===
                            ColumnLayout {
                                visible: root.currentTab.id === "themes"
                                Layout.fillWidth: true
                                spacing: 8

                                // Quick Material You generator banner
                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: 48
                                    radius: 12
                                    color: genQuickMouse.containsMouse ? Theme.surfaceHi : Theme.surface
                                    border.color: Theme.blue
                                    border.width: 1

                                    Behavior on color { ColorAnimation { duration: 120 } }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 14
                                        anchors.rightMargin: 14
                                        spacing: 10

                                        Text {
                                            text: "󰸉"
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 18
                                            color: Theme.blue
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: Theme.extracting
                                                ? "Extraindo cores do wallpaper..."
                                                : "Gerar paleta dinâmica do wallpaper atual"
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 12
                                            font.bold: true
                                            color: Theme.fg
                                        }

                                        Text {
                                            text: "Gerar →"
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 11
                                            font.bold: true
                                            color: Theme.blue
                                        }
                                    }

                                    MouseArea {
                                        id: genQuickMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: Theme.generateFromWallpaper(Config.wallpaperPath, Config.wallpaperScheme)
                                    }
                                }

                                Repeater {
                                    model: Theme.themes

                                    delegate: Rectangle {
                                        id: tCard
                                        required property var modelData
                                        readonly property bool isActive: modelData.id === Theme.currentId

                                        Layout.fillWidth: true
                                        implicitHeight: 56
                                        radius: 12
                                        color: isActive ? Theme.surface : (tMouse.containsMouse ? Theme.bgAlt : "transparent")
                                        border.color: isActive ? Theme.blue : Theme.border
                                        border.width: 1

                                        Behavior on color { ColorAnimation { duration: 120 } }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 12
                                            anchors.rightMargin: 12
                                            spacing: 12

                                            Rectangle {
                                                Layout.preferredWidth: 74
                                                Layout.preferredHeight: 30
                                                radius: 8
                                                color: tCard.modelData.bg
                                                border.color: tCard.modelData.border
                                                border.width: 1

                                                Row {
                                                    anchors.centerIn: parent
                                                    spacing: 4
                                                    Repeater {
                                                        model: [
                                                            tCard.modelData.surface,
                                                            tCard.modelData.blue,
                                                            tCard.modelData.purple,
                                                            tCard.modelData.cyan
                                                        ]
                                                        Rectangle {
                                                            required property var modelData
                                                            width: 12
                                                            height: 12
                                                            radius: 6
                                                            color: modelData
                                                        }
                                                    }
                                                }
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 1

                                                Text {
                                                    text: tCard.modelData.name
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 13
                                                    font.bold: tCard.isActive
                                                    color: Theme.fg
                                                }

                                                Text {
                                                    text: tCard.modelData.description || ""
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 11
                                                    color: Theme.fgDim
                                                    elide: Text.ElideRight
                                                    Layout.fillWidth: true
                                                }
                                            }

                                            Text {
                                                visible: tCard.isActive
                                                text: "󰄬"
                                                font.family: Theme.fontFamily
                                                font.pixelSize: 16
                                                color: Theme.blue
                                            }
                                        }

                                        MouseArea {
                                            id: tMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: Theme.setTheme(tCard.modelData.id)
                                        }
                                    }
                                }
                            }

                            // === TAB: WALLPAPER + GERADOR DE TEMA ===
                            ColumnLayout {
                                visible: root.currentTab.id === "wallpaper"
                                Layout.fillWidth: true
                                spacing: 10

                                // Active wallpaper preview card
                                Rectangle {
                                    id: activePreviewCard
                                    Layout.fillWidth: true
                                    implicitHeight: 164
                                    radius: 14
                                    color: Theme.bgDark
                                    border.color: Theme.border
                                    border.width: 1
                                    clip: true

                                    readonly property bool activeIsLive: Config.isLiveWallpaper(Config.wallpaperPath)
                                    readonly property bool activeIsVideo: Config.isVideoWallpaper(Config.wallpaperPath)

                                    Image {
                                        anchors.fill: parent
                                        source: Config.toFileUrl(Config.wallpaperPosterPath || Config.wallpaperPath)
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        smooth: true
                                    }

                                    // Live badge (top-left)
                                    Rectangle {
                                        visible: activePreviewCard.activeIsLive
                                        anchors {
                                            top: parent.top
                                            left: parent.left
                                            margins: 10
                                        }
                                        implicitWidth: liveBadgeRow.implicitWidth + 14
                                        implicitHeight: 24
                                        radius: 12
                                        color: "#cc16161e"
                                        border.color: Config.liveWallpaperPaused ? Theme.yellow : Theme.cyan
                                        border.width: 1

                                        RowLayout {
                                            id: liveBadgeRow
                                            anchors.centerIn: parent
                                            spacing: 5

                                            Text {
                                                text: Config.liveWallpaperPaused ? "󰏤" : "󰕧"
                                                font.family: Theme.fontFamily
                                                font.pixelSize: 12
                                                color: Config.liveWallpaperPaused ? Theme.yellow : Theme.cyan
                                            }

                                            Text {
                                                text: Config.liveWallpaperPaused
                                                    ? "PAUSADO"
                                                    : (activePreviewCard.activeIsVideo ? "LIVE VIDEO" : "LIVE GIF")
                                                font.family: Theme.fontFamily
                                                font.pixelSize: 10
                                                font.bold: true
                                                color: "#ffffff"
                                            }
                                        }
                                    }

                                    Rectangle {
                                        anchors {
                                            left: parent.left
                                            right: parent.right
                                            bottom: parent.bottom
                                        }
                                        height: 48
                                        gradient: Gradient {
                                            GradientStop { position: 0.0; color: "transparent" }
                                            GradientStop { position: 1.0; color: "#d8000000" }
                                        }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 12
                                            anchors.rightMargin: 10
                                            spacing: 8

                                            Text {
                                                Layout.fillWidth: true
                                                text: root.fileNameOf(Config.wallpaperPath)
                                                font.family: Theme.fontFamily
                                                font.pixelSize: 12
                                                font.bold: true
                                                color: "#ffffff"
                                                elide: Text.ElideMiddle
                                            }

                                            // Quick Mute/Unmute pill on video wallpapers
                                            Rectangle {
                                                visible: Config.isVideoWallpaper(Config.wallpaperPath)
                                                implicitWidth: 30
                                                implicitHeight: 28
                                                radius: 9
                                                color: mutePreviewMouse.containsMouse ? "#cc343b58" : "#aa1a1b26"
                                                border.color: Config.liveWallpaperMuted ? "#55ffffff" : Theme.blue
                                                border.width: 1

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: Config.liveWallpaperMuted ? "󰝟" : "󰕾"
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 13
                                                    color: Config.liveWallpaperMuted ? "#cccccc" : Theme.blue
                                                }

                                                MouseArea {
                                                    id: mutePreviewMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        Config.liveWallpaperMuted = !Config.liveWallpaperMuted;
                                                        Config.scheduleSave();
                                                    }
                                                }
                                            }

                                            // Quick Play/Pause pill on live wallpapers
                                            Rectangle {
                                                visible: Config.isLiveWallpaper(Config.wallpaperPath)
                                                implicitWidth: playLbl.implicitWidth + 18
                                                implicitHeight: 28
                                                radius: 9
                                                color: playPreviewMouse.containsMouse ? Theme.purple : Theme.blue

                                                Text {
                                                    id: playLbl
                                                    anchors.centerIn: parent
                                                    text: Config.liveWallpaperPaused ? "󰐊 Reproduzir" : "󰏤 Pausar"
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 11
                                                    font.bold: true
                                                    color: Theme.bgDark
                                                }

                                                MouseArea {
                                                    id: playPreviewMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        Config.liveWallpaperPaused = !Config.liveWallpaperPaused;
                                                        Config.scheduleSave();
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // Scheme selector + Generate Theme button
                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: 54
                                    radius: 12
                                    color: Theme.bgAlt

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        spacing: 8

                                        // Scheme pills (Tonal / Vibrante / Neutro)
                                        Repeater {
                                            model: root.schemes

                                            delegate: Rectangle {
                                                id: schPill
                                                required property var modelData
                                                readonly property bool isSelected: Config.wallpaperScheme === modelData.id

                                                implicitWidth: schLbl.implicitWidth + 18
                                                implicitHeight: 32
                                                radius: 9
                                                color: isSelected
                                                    ? Theme.surfaceHi
                                                    : (schMouse.containsMouse ? Theme.surface : "transparent")
                                                border.color: isSelected ? Theme.blue : Theme.border
                                                border.width: 1

                                                Text {
                                                    id: schLbl
                                                    anchors.centerIn: parent
                                                    text: schPill.modelData.label
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 11
                                                    font.bold: schPill.isSelected
                                                    color: schPill.isSelected ? Theme.blue : Theme.fgMuted
                                                }

                                                MouseArea {
                                                    id: schMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        Config.wallpaperScheme = schPill.modelData.id;
                                                        Config.scheduleSave();
                                                        if (Theme.currentId === "wallpaper") {
                                                            Theme.generateFromWallpaper(Config.wallpaperPath, Config.wallpaperScheme);
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        Item { Layout.fillWidth: true }

                                        // Primary CTA: Generate theme from wallpaper
                                        Rectangle {
                                            implicitWidth: genRow.implicitWidth + 22
                                            implicitHeight: 34
                                            radius: 10
                                            color: genBtnMouse.containsMouse ? Theme.purple : Theme.blue

                                            Behavior on color { ColorAnimation { duration: 120 } }

                                            RowLayout {
                                                id: genRow
                                                anchors.centerIn: parent
                                                spacing: 6

                                                Text {
                                                    text: "󰏘"
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 14
                                                    color: Theme.bgDark
                                                }

                                                Text {
                                                    text: Theme.extracting ? "Gerando..." : "Gerar tema"
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 12
                                                    font.bold: true
                                                    color: Theme.bgDark
                                                }
                                            }

                                            MouseArea {
                                                id: genBtnMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: Theme.generateFromWallpaper(Config.wallpaperPath, Config.wallpaperScheme)
                                            }
                                        }
                                    }
                                }

                                SettingSwitch {
                                    label: "Gerar tema automaticamente ao trocar wallpaper"
                                    sublabel: "Extrai e aplica as cores estilo Material You (imagens e vídeos)"
                                    checked: Config.autoThemeFromWallpaper
                                    onToggled: (v) => { Config.autoThemeFromWallpaper = v; Config.scheduleSave(); }
                                }

                                SettingSwitch {
                                    label: "Pausar Live Wallpaper em tela cheia / jogos"
                                    sublabel: "Economiza GPU e CPU quando há janela fullscreen ou Gaming Mode ativo"
                                    checked: Config.liveWallpaperPauseFullscreen
                                    onToggled: (v) => { Config.liveWallpaperPauseFullscreen = v; Config.scheduleSave(); }
                                }

                                SettingSwitch {
                                    visible: Config.isVideoWallpaper(Config.wallpaperPath)
                                    label: "Áudio do Live Wallpaper"
                                    sublabel: "Desativado por padrão para não abrir stream no PipeWire"
                                    checked: !Config.liveWallpaperMuted
                                    onToggled: (v) => { Config.liveWallpaperMuted = !v; Config.scheduleSave(); }
                                }

                                SettingSlider {
                                    visible: Config.isVideoWallpaper(Config.wallpaperPath) && !Config.liveWallpaperMuted
                                    label: "Volume do Live Wallpaper"
                                    value: Math.round(Config.liveWallpaperVolume * 100)
                                    from: 5
                                    to: 100
                                    step: 5
                                    suffix: "%"
                                    onMoved: (v) => { Config.liveWallpaperVolume = v / 100.0; Config.scheduleSave(); }
                                }

                                // Gallery actions + filter pills
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Rectangle {
                                        implicitWidth: pickRow.implicitWidth + 18
                                        implicitHeight: 34
                                        radius: 10
                                        color: pickBtnMouse.containsMouse ? Theme.surfaceHi : Theme.surface
                                        border.color: Theme.border
                                        border.width: 1

                                        RowLayout {
                                            id: pickRow
                                            anchors.centerIn: parent
                                            spacing: 6

                                            Text {
                                                text: "󰉋"
                                                font.family: Theme.fontFamily
                                                font.pixelSize: 14
                                                color: Theme.cyan
                                            }

                                            Text {
                                                text: "Escolher arquivo..."
                                                font.family: Theme.fontFamily
                                                font.pixelSize: 12
                                                color: Theme.fg
                                            }
                                        }

                                        MouseArea {
                                            id: pickBtnMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.pickWallpaperFile()
                                        }
                                    }

                                    Rectangle {
                                        implicitWidth: refLbl.implicitWidth + 16
                                        implicitHeight: 34
                                        radius: 10
                                        color: refMouse.containsMouse ? Theme.surfaceHi : Theme.bgAlt
                                        border.color: Theme.border
                                        border.width: 1

                                        Text {
                                            id: refLbl
                                            anchors.centerIn: parent
                                            text: "󰑐"
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 13
                                            color: Theme.fgMuted
                                        }

                                        MouseArea {
                                            id: refMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.scanWallpapers()
                                        }
                                    }

                                    Repeater {
                                        model: [
                                            { id: "all",   label: "Todos" },
                                            { id: "live",  label: "󰕧 Live" },
                                            { id: "image", label: "Imagens" }
                                        ]

                                        delegate: Rectangle {
                                            id: fPill
                                            required property var modelData
                                            readonly property bool isSel: root.wallpaperFilter === modelData.id

                                            implicitWidth: fLbl.implicitWidth + 16
                                            implicitHeight: 30
                                            radius: 9
                                            color: isSel
                                                ? Theme.surfaceHi
                                                : (fMouse.containsMouse ? Theme.surface : "transparent")
                                            border.color: isSel ? Theme.blue : Theme.border
                                            border.width: 1

                                            Text {
                                                id: fLbl
                                                anchors.centerIn: parent
                                                text: fPill.modelData.label
                                                font.family: Theme.fontFamily
                                                font.pixelSize: 11
                                                font.bold: isSel
                                                color: isSel ? Theme.blue : Theme.fgMuted
                                            }

                                            MouseArea {
                                                id: fMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.wallpaperFilter = fPill.modelData.id
                                            }
                                        }
                                    }

                                    Item { Layout.fillWidth: true }

                                    Text {
                                        text: root.filteredWallpapers.length + (root.filteredWallpapers.length === 1 ? " item" : " itens")
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 11
                                        color: Theme.fgDim
                                    }
                                }

                                // Thumbnail Grid
                                GridLayout {
                                    Layout.fillWidth: true
                                    columns: 3
                                    columnSpacing: 8
                                    rowSpacing: 8

                                    Repeater {
                                        model: root.filteredWallpapers

                                        delegate: Rectangle {
                                            id: thumb
                                            required property var modelData
                                            readonly property string itemPath: modelData.path || ""
                                            readonly property string itemThumb: modelData.thumb || itemPath
                                            readonly property bool itemIsLive: Boolean(modelData.live)
                                            readonly property string itemKind: modelData.kind || "image"
                                            readonly property bool isCurrent: Config.wallpaperPath === itemPath

                                            Layout.fillWidth: true
                                            implicitHeight: 96
                                            radius: 10
                                            color: Theme.bgDark
                                            border.color: isCurrent
                                                ? Theme.blue
                                                : (thumbMouse.containsMouse ? Theme.fgMuted : Theme.border)
                                            border.width: isCurrent ? 2 : 1
                                            clip: true

                                            Image {
                                                anchors.fill: parent
                                                anchors.margins: thumb.isCurrent ? 2 : 1
                                                source: Config.toFileUrl(thumb.itemThumb)
                                                sourceSize.width: 260
                                                fillMode: Image.PreserveAspectCrop
                                                asynchronous: true
                                                smooth: true
                                            }

                                            // LIVE / GIF badge on animated thumbnails
                                            Rectangle {
                                                visible: thumb.itemIsLive
                                                anchors {
                                                    top: parent.top
                                                    left: parent.left
                                                    margins: 6
                                                }
                                                implicitWidth: thumbBadgeTxt.implicitWidth + 10
                                                implicitHeight: 18
                                                radius: 6
                                                color: "#cc16161e"
                                                border.color: Theme.cyan
                                                border.width: 1

                                                Text {
                                                    id: thumbBadgeTxt
                                                    anchors.centerIn: parent
                                                    text: thumb.itemKind === "gif" ? "GIF" : "󰕧 LIVE"
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 9
                                                    font.bold: true
                                                    color: Theme.cyan
                                                }
                                            }

                                            Rectangle {
                                                visible: thumb.isCurrent
                                                anchors {
                                                    top: parent.top
                                                    right: parent.right
                                                    margins: 6
                                                }
                                                width: 20
                                                height: 20
                                                radius: 10
                                                color: Theme.blue

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "󰄬"
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 12
                                                    color: Theme.bgDark
                                                }
                                            }

                                            Rectangle {
                                                anchors {
                                                    left: parent.left
                                                    right: parent.right
                                                    bottom: parent.bottom
                                                }
                                                height: 22
                                                color: "#aa16161e"

                                                Text {
                                                    anchors {
                                                        verticalCenter: parent.verticalCenter
                                                        left: parent.left
                                                        right: parent.right
                                                        leftMargin: 6
                                                        rightMargin: 6
                                                    }
                                                    text: root.fileNameOf(thumb.itemPath)
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 9
                                                    color: "#e6e6f0"
                                                    elide: Text.ElideMiddle
                                                }
                                            }

                                            MouseArea {
                                                id: thumbMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.applyWallpaper(thumb.itemPath)
                                            }
                                        }
                                    }
                                }
                            }

                            // === TAB: BARRA ===
                            ColumnLayout {
                                visible: root.currentTab.id === "bar"
                                Layout.fillWidth: true
                                spacing: 8

                                // Bar Variant Selector (3 sleek cards!)
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Repeater {
                                        model: root.barVariants

                                        delegate: Rectangle {
                                            id: bvCard
                                            required property var modelData
                                            readonly property bool isSelected: Config.barVariant === modelData.id

                                            Layout.fillWidth: true
                                            implicitHeight: 70
                                            radius: 12
                                            color: isSelected
                                                ? Theme.surface
                                                : (bvMouse.containsMouse ? Theme.bgAlt : Theme.bgDark)
                                            border.color: isSelected ? Theme.blue : Theme.border
                                            border.width: isSelected ? 2 : 1

                                            Behavior on color { ColorAnimation { duration: 120 } }
                                            Behavior on border.color { ColorAnimation { duration: 120 } }

                                            ColumnLayout {
                                                anchors.centerIn: parent
                                                spacing: 3

                                                Text {
                                                    Layout.alignment: Qt.AlignHCenter
                                                    text: bvCard.modelData.icon
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 18
                                                    color: bvCard.isSelected ? Theme.blue : Theme.fgDim
                                                }

                                                Text {
                                                    Layout.alignment: Qt.AlignHCenter
                                                    text: bvCard.modelData.label
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 12
                                                    font.bold: bvCard.isSelected
                                                    color: Theme.fg
                                                }

                                                Text {
                                                    Layout.alignment: Qt.AlignHCenter
                                                    text: bvCard.modelData.desc
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 9
                                                    color: Theme.fgDim
                                                }
                                            }

                                            MouseArea {
                                                id: bvMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    Config.barVariant = bvCard.modelData.id;
                                                    Config.barFloating = (bvCard.modelData.id === "floating");
                                                    Config.scheduleSave();
                                                }
                                            }
                                        }
                                    }
                                }

                                SettingSlider {
                                    visible: Config.barVariant !== "vertical"
                                    label: "Altura da barra"
                                    value: Config.barHeight
                                    from: 30
                                    to: 48
                                    step: 1
                                    suffix: " px"
                                    onMoved: (v) => { Config.barHeight = Math.round(v); Config.scheduleSave(); }
                                }

                                SettingSlider {
                                    label: "Opacidade da barra"
                                    value: Math.round(Config.barOpacity * 100)
                                    from: 65
                                    to: 100
                                    step: 1
                                    suffix: "%"
                                    onMoved: (v) => { Config.barOpacity = v / 100.0; Config.scheduleSave(); }
                                }

                                SettingSlider {
                                    visible: Config.barVariant === "floating"
                                    label: "Arredondamento dos grupos"
                                    value: Config.barRadius
                                    from: 0
                                    to: 22
                                    step: 1
                                    suffix: " px"
                                    onMoved: (v) => { Config.barRadius = Math.round(v); Config.scheduleSave(); }
                                }

                                SettingSwitch {
                                    label: "Mostrar pílula de Mídia (MPRIS)"
                                    sublabel: "Clique na pílula abre o Player + Lyrics sincronizadas"
                                    checked: Config.showMedia
                                    onToggled: (v) => { Config.showMedia = v; Config.scheduleSave(); }
                                }

                                SettingSwitch {
                                    label: "Mostrar janela ativa"
                                    checked: Config.showActiveWindow
                                    onToggled: (v) => { Config.showActiveWindow = v; Config.scheduleSave(); }
                                }

                                SettingSwitch {
                                    label: "Mostrar monitor de CPU e RAM"
                                    checked: Config.showResources
                                    onToggled: (v) => { Config.showResources = v; Config.scheduleSave(); }
                                }

                                SettingSwitch {
                                    label: "Mostrar System Tray"
                                    checked: Config.showTray
                                    onToggled: (v) => { Config.showTray = v; Config.scheduleSave(); }
                                }

                                SettingSwitch {
                                    label: "Mostrar módulo de Rede"
                                    checked: Config.showNetwork
                                    onToggled: (v) => { Config.showNetwork = v; Config.scheduleSave(); }
                                }

                                SettingSwitch {
                                    label: "Mostrar módulo de Áudio"
                                    checked: Config.showAudio
                                    onToggled: (v) => { Config.showAudio = v; Config.scheduleSave(); }
                                }

                                SettingSwitch {
                                    label: "Mostrar bateria (notebook)"
                                    checked: Config.showBattery
                                    onToggled: (v) => { Config.showBattery = v; Config.scheduleSave(); }
                                }

                                SettingSwitch {
                                    label: "Mostrar data no relógio"
                                    checked: Config.clockShowDate
                                    onToggled: (v) => { Config.clockShowDate = v; Config.scheduleSave(); }
                                }

                                SettingSwitch {
                                    label: "Mostrar segundos no relógio"
                                    checked: Config.clockShowSeconds
                                    onToggled: (v) => { Config.clockShowSeconds = v; Config.scheduleSave(); }
                                }

                                SettingSwitch {
                                    label: "Popups de notificação"
                                    sublabel: "Exibir toasts no canto superior direito"
                                    checked: Config.showNotifications
                                    onToggled: (v) => { Config.showNotifications = v; Config.scheduleSave(); }
                                }

                                SettingSwitch {
                                    label: "OSD flutuante de volume"
                                    sublabel: "Mostrar indicador ao alterar volume ou mute"
                                    checked: Config.showOsd
                                    onToggled: (v) => { Config.showOsd = v; Config.scheduleSave(); }
                                }
                            }

                            // === TAB: HYPRLAND ===
                            ColumnLayout {
                                visible: root.currentTab.id === "hyprland"
                                Layout.fillWidth: true
                                spacing: 8

                                SettingSlider {
                                    label: "Gaps internos (gaps_in)"
                                    value: Config.hyprGapsIn
                                    from: 0
                                    to: 16
                                    step: 1
                                    suffix: " px"
                                    onMoved: (v) => { Config.hyprGapsIn = Math.round(v); Config.scheduleSave(); }
                                }

                                SettingSlider {
                                    label: "Gaps externos (gaps_out)"
                                    value: Config.hyprGapsOut
                                    from: 0
                                    to: 24
                                    step: 1
                                    suffix: " px"
                                    onMoved: (v) => { Config.hyprGapsOut = Math.round(v); Config.scheduleSave(); }
                                }

                                SettingSlider {
                                    label: "Espessura da borda"
                                    value: Config.hyprBorderSize
                                    from: 0
                                    to: 5
                                    step: 1
                                    suffix: " px"
                                    onMoved: (v) => { Config.hyprBorderSize = Math.round(v); Config.scheduleSave(); }
                                }

                                SettingSlider {
                                    label: "Arredondamento das janelas"
                                    value: Config.hyprRounding
                                    from: 0
                                    to: 20
                                    step: 1
                                    suffix: " px"
                                    onMoved: (v) => { Config.hyprRounding = Math.round(v); Config.scheduleSave(); }
                                }

                                SettingSwitch {
                                    label: "Blur ativado"
                                    checked: Config.hyprBlurEnabled
                                    onToggled: (v) => { Config.hyprBlurEnabled = v; Config.scheduleSave(); }
                                }

                                SettingSlider {
                                    label: "Intensidade do blur (passes)"
                                    value: Config.hyprBlurPasses
                                    from: 1
                                    to: 4
                                    step: 1
                                    onMoved: (v) => { Config.hyprBlurPasses = Math.round(v); Config.scheduleSave(); }
                                }

                                SettingSlider {
                                    label: "Opacidade de janelas inativas"
                                    value: Math.round(Config.hyprInactiveOpacity * 100)
                                    from: 75
                                    to: 100
                                    step: 1
                                    suffix: "%"
                                    onMoved: (v) => { Config.hyprInactiveOpacity = v / 100.0; Config.scheduleSave(); }
                                }

                                SettingSwitch {
                                    label: "Animações do Hyprland"
                                    checked: Config.hyprAnimationsEnabled
                                    onToggled: (v) => { Config.hyprAnimationsEnabled = v; Config.scheduleSave(); }
                                }
                            }

                            // === TAB: LAUNCHER ===
                            ColumnLayout {
                                visible: root.currentTab.id === "launcher"
                                Layout.fillWidth: true
                                spacing: 8

                                SettingSlider {
                                    label: "Largura do launcher"
                                    value: Config.launcherWidth
                                    from: 440
                                    to: 680
                                    step: 10
                                    suffix: " px"
                                    onMoved: (v) => { Config.launcherWidth = Math.round(v); Config.scheduleSave(); }
                                }

                                SettingSlider {
                                    label: "Máximo de resultados visíveis"
                                    value: Config.launcherMaxRows
                                    from: 4
                                    to: 10
                                    step: 1
                                    suffix: " apps"
                                    onMoved: (v) => { Config.launcherMaxRows = Math.round(v); Config.scheduleSave(); }
                                }

                                SettingSwitch {
                                    label: "Mostrar descrições dos aplicativos"
                                    sublabel: "Desative para um visual mais compacto"
                                    checked: Config.launcherShowDescriptions
                                    onToggled: (v) => { Config.launcherShowDescriptions = v; Config.scheduleSave(); }
                                }
                            }

                            // === TAB: ENERGIA & INATIVIDADE ===
                            ColumnLayout {
                                visible: root.currentTab.id === "power"
                                Layout.fillWidth: true
                                spacing: 10

                                // Power Profile Cards (Eco / Balanceado / Performance)
                                Text {
                                    text: "Perfil de energia (amd_pstate / power-profiles-daemon)"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.fgDim
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Repeater {
                                        model: root.powerProfiles

                                        delegate: Rectangle {
                                            id: pCard
                                            required property var modelData
                                            readonly property bool isSel: Config.powerProfile === modelData.id

                                            Layout.fillWidth: true
                                            implicitHeight: 74
                                            radius: 12
                                            color: isSel
                                                ? Theme.surface
                                                : (pCardM.containsMouse ? Theme.bgAlt : Theme.bgDark)
                                            border.color: isSel ? modelData.color : Theme.border
                                            border.width: isSel ? 2 : 1

                                            Behavior on color { ColorAnimation { duration: 120 } }
                                            Behavior on border.color { ColorAnimation { duration: 120 } }

                                            ColumnLayout {
                                                anchors.centerIn: parent
                                                spacing: 3

                                                Text {
                                                    Layout.alignment: Qt.AlignHCenter
                                                    text: pCard.modelData.icon
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 20
                                                    color: pCard.isSel ? pCard.modelData.color : Theme.fgDim
                                                }

                                                Text {
                                                    Layout.alignment: Qt.AlignHCenter
                                                    text: pCard.modelData.label
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 12
                                                    font.bold: pCard.isSel
                                                    color: Theme.fg
                                                }

                                                Text {
                                                    Layout.alignment: Qt.AlignHCenter
                                                    text: pCard.modelData.desc
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 9
                                                    color: Theme.fgDim
                                                }
                                            }

                                            MouseArea {
                                                id: pCardM
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: Config.setPowerProfile(pCard.modelData.id)
                                            }
                                        }
                                    }
                                }

                                // Warning banner if hypridle is not installed yet
                                Rectangle {
                                    visible: !root.hypridleInstalled
                                    Layout.fillWidth: true
                                    implicitHeight: 42
                                    radius: 10
                                    color: Theme.bgAlt
                                    border.color: Theme.yellow
                                    border.width: 1

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 12
                                        spacing: 8

                                        Text {
                                            text: "󰀪"
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 15
                                            color: Theme.yellow
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Instale hypridle (sudo pacman -S hypridle) para ativar os tempos abaixo."
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 11
                                            color: Theme.fgMuted
                                            elide: Text.ElideRight
                                        }
                                    }
                                }

                                // Master Idle Switch (Caffeine toggle)
                                SettingSwitch {
                                    label: "Temporizadores de inatividade (hypridle)"
                                    sublabel: "Desative para manter a tela sempre ligada (modo cafeína)"
                                    checked: Config.idleEnabled
                                    onToggled: (v) => { Config.idleEnabled = v; Config.scheduleSave(); }
                                }

                                // Quick idle presets
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6
                                    enabled: Config.idleEnabled
                                    opacity: Config.idleEnabled ? 1.0 : 0.45

                                    Repeater {
                                        model: [
                                            { label: "Nunca",   lock: 0,  dpms: 0,  susp: 0 },
                                            { label: "Desktop", lock: 10, dpms: 15, susp: 0 },
                                            { label: "Padrão",  lock: 5,  dpms: 10, susp: 30 },
                                            { label: "Economia",lock: 3,  dpms: 5,  susp: 15 }
                                        ]

                                        delegate: Rectangle {
                                            id: prePill
                                            required property var modelData
                                            readonly property bool isMatch: Config.idleLockMinutes === modelData.lock
                                                && Config.idleDpmsMinutes === modelData.dpms
                                                && Config.idleSuspendMinutes === modelData.susp

                                            Layout.fillWidth: true
                                            implicitHeight: 28
                                            radius: 8
                                            color: isMatch ? Theme.surfaceHi : (preM.containsMouse ? Theme.surface : Theme.bgAlt)
                                            border.color: isMatch ? Theme.blue : Theme.border
                                            border.width: 1

                                            Text {
                                                anchors.centerIn: parent
                                                text: prePill.modelData.label
                                                font.family: Theme.fontFamily
                                                font.pixelSize: 11
                                                font.bold: prePill.isMatch
                                                color: prePill.isMatch ? Theme.blue : Theme.fgMuted
                                            }

                                            MouseArea {
                                                id: preM
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    Config.idleLockMinutes = prePill.modelData.lock;
                                                    Config.idleDpmsMinutes = prePill.modelData.dpms;
                                                    Config.idleSuspendMinutes = prePill.modelData.susp;
                                                    Config.scheduleSave();
                                                }
                                            }
                                        }
                                    }
                                }

                                // Idle timeout sliders
                                SettingSlider {
                                    enabled: Config.idleEnabled
                                    opacity: Config.idleEnabled ? 1.0 : 0.45
                                    label: "Bloquear tela automaticamente (hyprlock)"
                                    value: Config.idleLockMinutes
                                    from: 0
                                    to: 60
                                    step: 1
                                    suffix: " min"
                                    zeroLabel: "Nunca"
                                    onMoved: (v) => { Config.idleLockMinutes = Math.round(v); Config.scheduleSave(); }
                                }

                                SettingSlider {
                                    enabled: Config.idleEnabled
                                    opacity: Config.idleEnabled ? 1.0 : 0.45
                                    label: "Desligar monitores (DPMS)"
                                    value: Config.idleDpmsMinutes
                                    from: 0
                                    to: 90
                                    step: 1
                                    suffix: " min"
                                    zeroLabel: "Nunca"
                                    onMoved: (v) => { Config.idleDpmsMinutes = Math.round(v); Config.scheduleSave(); }
                                }

                                SettingSlider {
                                    enabled: Config.idleEnabled
                                    opacity: Config.idleEnabled ? 1.0 : 0.45
                                    label: "Suspender computador"
                                    value: Config.idleSuspendMinutes
                                    from: 0
                                    to: 120
                                    step: 5
                                    suffix: " min"
                                    zeroLabel: "Nunca"
                                    onMoved: (v) => { Config.idleSuspendMinutes = Math.round(v); Config.scheduleSave(); }
                                }

                                // Quick actions row
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: 34
                                        radius: 10
                                        color: lkNowM.containsMouse ? Theme.surfaceHi : Theme.bgAlt
                                        border.color: Theme.border
                                        border.width: 1

                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰌾 Bloquear agora"
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 11
                                            color: Theme.blue
                                        }

                                        MouseArea {
                                            id: lkNowM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.close();
                                                powerActionProc.command = ["hyprlock"];
                                                powerActionProc.running = false;
                                                powerActionProc.running = true;
                                            }
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: 34
                                        radius: 10
                                        color: spNowM.containsMouse ? Theme.surfaceHi : Theme.bgAlt
                                        border.color: Theme.border
                                        border.width: 1

                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰤄 Suspender agora"
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 11
                                            color: Theme.cyan
                                        }

                                        MouseArea {
                                            id: spNowM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.close();
                                                powerActionProc.command = ["systemctl", "suspend"];
                                                powerActionProc.running = false;
                                                powerActionProc.running = true;
                                            }
                                        }
                                    }
                                }
                            }

                            // === TAB: ÁUDIO ===
                            ColumnLayout {
                                visible: root.currentTab.id === "audio"
                                Layout.fillWidth: true
                                spacing: 8

                                Text {
                                    text: "Saída de áudio"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.fgDim
                                }

                                Repeater {
                                    model: root.audioSinks

                                    delegate: Rectangle {
                                        id: sinkCard
                                        required property var modelData
                                        readonly property bool isDefault: Pipewire.defaultAudioSink === modelData
                                        readonly property real vol: modelData.audio ? modelData.audio.volume : 0
                                        readonly property bool muted: modelData.audio ? modelData.audio.muted : false

                                        Layout.fillWidth: true
                                        implicitHeight: sinkCol.implicitHeight + 20
                                        radius: 12
                                        color: isDefault ? Theme.surface : (sinkM.containsMouse ? Theme.bgAlt : Theme.bgDark)
                                        border.color: isDefault ? Theme.blue : Theme.border
                                        border.width: isDefault ? 2 : 1

                                        Behavior on color { ColorAnimation { duration: 120 } }

                                        MouseArea {
                                            id: sinkM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: Pipewire.preferredDefaultAudioSink = sinkCard.modelData
                                        }

                                        ColumnLayout {
                                            id: sinkCol
                                            anchors {
                                                left: parent.left
                                                right: parent.right
                                                top: parent.top
                                                margins: 10
                                            }
                                            spacing: 8

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 10

                                                Text {
                                                    text: root.sinkIcon(sinkCard.modelData)
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 18
                                                    color: sinkCard.isDefault ? Theme.blue : Theme.fgDim
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: root.sinkLabel(sinkCard.modelData)
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 12
                                                    font.bold: sinkCard.isDefault
                                                    color: Theme.fg
                                                    elide: Text.ElideRight
                                                }

                                                Text {
                                                    visible: sinkCard.isDefault
                                                    text: "󰄬 Ativa"
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 10
                                                    font.bold: true
                                                    color: Theme.blue
                                                }
                                            }

                                            // Per-device volume
                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 8

                                                Text {
                                                    text: sinkCard.muted ? "󰝟" : "󰕾"
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 14
                                                    color: sinkCard.muted ? Theme.red : Theme.fgMuted

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        anchors.margins: -4
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            if (sinkCard.modelData.audio) sinkCard.modelData.audio.muted = !sinkCard.muted;
                                                        }
                                                    }
                                                }

                                                Item {
                                                    id: volTrack
                                                    Layout.fillWidth: true
                                                    implicitHeight: 16

                                                    function setFromX(mx) {
                                                        if (!sinkCard.modelData.audio) return;
                                                        sinkCard.modelData.audio.volume = Math.max(0, Math.min(1, mx / width));
                                                    }

                                                    Rectangle {
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        width: parent.width
                                                        height: 6
                                                        radius: 3
                                                        color: Theme.bgAlt

                                                        Rectangle {
                                                            width: parent.width * Math.min(1, sinkCard.vol)
                                                            height: parent.height
                                                            radius: 3
                                                            color: sinkCard.muted ? Theme.fgDim : Theme.blue
                                                        }
                                                    }

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onPressed: (m) => volTrack.setFromX(m.x)
                                                        onPositionChanged: (m) => { if (pressed) volTrack.setFromX(m.x); }
                                                    }
                                                }

                                                Text {
                                                    Layout.preferredWidth: 36
                                                    horizontalAlignment: Text.AlignRight
                                                    text: Math.round(sinkCard.vol * 100) + "%"
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 10
                                                    font.bold: true
                                                    color: Theme.fgMuted
                                                }
                                            }

                                            AudioPortList {
                                                settings: root
                                                node: sinkCard.modelData
                                                accent: Theme.blue
                                            }
                                        }
                                    }
                                }

                                Text {
                                    visible: root.audioSinks.length === 0
                                    text: "Nenhuma saída de áudio encontrada"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    color: Theme.fgDim
                                }

                                Text {
                                    Layout.topMargin: 6
                                    text: "Entrada (microfone)"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.fgDim
                                }

                                Repeater {
                                    model: root.audioSources

                                    delegate: Rectangle {
                                        id: srcCard
                                        required property var modelData
                                        readonly property bool isDefault: Pipewire.defaultAudioSource === modelData

                                        Layout.fillWidth: true
                                        implicitHeight: srcCol.implicitHeight + 20
                                        radius: 12
                                        color: isDefault ? Theme.surface : (srcM.containsMouse ? Theme.bgAlt : Theme.bgDark)
                                        border.color: isDefault ? Theme.purple : Theme.border
                                        border.width: isDefault ? 2 : 1

                                        MouseArea {
                                            id: srcM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: Pipewire.preferredDefaultAudioSource = srcCard.modelData
                                        }

                                        ColumnLayout {
                                            id: srcCol
                                            anchors {
                                                left: parent.left
                                                right: parent.right
                                                top: parent.top
                                                margins: 10
                                            }
                                            spacing: 8

                                        RowLayout {
                                            Layout.fillWidth: true
                                            Layout.leftMargin: 2
                                            Layout.rightMargin: 2
                                            spacing: 10

                                            Text {
                                                text: "󰍬"
                                                font.family: Theme.fontFamily
                                                font.pixelSize: 16
                                                color: srcCard.isDefault ? Theme.purple : Theme.fgDim
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: root.sinkLabel(srcCard.modelData)
                                                font.family: Theme.fontFamily
                                                font.pixelSize: 12
                                                font.bold: srcCard.isDefault
                                                color: Theme.fg
                                                elide: Text.ElideRight
                                            }

                                            Text {
                                                visible: srcCard.isDefault
                                                text: "󰄬 Ativa"
                                                font.family: Theme.fontFamily
                                                font.pixelSize: 10
                                                font.bold: true
                                                color: Theme.purple
                                            }
                                        }

                                            AudioPortList {
                                                settings: root
                                                node: srcCard.modelData
                                                accent: Theme.purple
                                            }
                                        }
                                    }
                                }
                            }

                            // === TAB: MONITORES ===
                            MonitorsSettings {
                                id: monitorsPanel
                                visible: root.currentTab.id === "monitors"
                            }

                            NetworkSettings {
                                visible: active
                                active: root.isOpen && root.currentTab.id === "network"
                            }

                            BluetoothSettings {
                                visible: active
                                active: root.isOpen && root.currentTab.id === "bluetooth"
                            }
                        }
                    }
                }
            }
        }
    }
}
