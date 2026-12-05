import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: root

    property bool isOpen: false
    property real openProgress: 0.0
    property var targetScreen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    property int activeTab: 0

    signal opened()

    readonly property var tabs: [
        { icon: "󰏘", label: "Temas" },
        { icon: "󱂬", label: "Barra" },
        { icon: "󰖲", label: "Hyprland" },
        { icon: "󰍉", label: "Launcher" }
    ]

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

    function open() {
        targetScreen = resolveFocusedScreen();
        opened();
        isOpen = true;
        closeAnim.stop();
        openAnim.restart();
        focusTimer.restart();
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
                    text: (slRow.decimals > 0 ? slRow.value.toFixed(slRow.decimals) : Math.round(slRow.value)) + slRow.suffix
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
            width: 720
            height: 540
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

                                readonly property bool isCurrent: root.activeTab === index

                                Layout.fillWidth: true
                                implicitHeight: 38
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
                                        text: tabBtn.modelData.icon
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 15
                                        color: tabBtn.isCurrent ? Theme.blue : Theme.fgDim
                                    }

                                    Text {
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
                                    onClicked: root.activeTab = tabBtn.index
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
                            text: root.tabs[root.activeTab].label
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

                        ColumnLayout {
                            id: pageStack
                            width: flick.width
                            spacing: 8

                            // === TAB 0: TEMAS ===
                            ColumnLayout {
                                visible: root.activeTab === 0
                                Layout.fillWidth: true
                                spacing: 8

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

                            // === TAB 1: BARRA (end-4) ===
                            ColumnLayout {
                                visible: root.activeTab === 1
                                Layout.fillWidth: true
                                spacing: 8

                                SettingSwitch {
                                    label: "Barra flutuante (grupos arredondados)"
                                    sublabel: "Desative para colar a barra inteira na borda superior"
                                    checked: Config.barFloating
                                    onToggled: (v) => { Config.barFloating = v; Config.scheduleSave(); }
                                }

                                SettingSlider {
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
                                    label: "Arredondamento dos grupos"
                                    value: Config.barRadius
                                    from: 0
                                    to: 22
                                    step: 1
                                    suffix: " px"
                                    onMoved: (v) => { Config.barRadius = Math.round(v); Config.scheduleSave(); }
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

                            // === TAB 2: HYPRLAND ===
                            ColumnLayout {
                                visible: root.activeTab === 2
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

                            // === TAB 3: LAUNCHER ===
                            ColumnLayout {
                                visible: root.activeTab === 3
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
                        }
                    }
                }
            }
        }
    }
}
