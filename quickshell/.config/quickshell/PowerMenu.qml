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
    property int selectedIndex: 0
    property var targetScreen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null

    signal opened()

    readonly property var actions: [
        { key: "L", icon: "󰌾", label: "Bloquear",  accent: Theme.blue,   cmd: ["hyprlock"] },
        { key: "S", icon: "󰤄", label: "Suspender", accent: Theme.cyan,   cmd: ["systemctl", "suspend"] },
        { key: "E", icon: "󰍃", label: "Sair",      accent: Theme.purple, cmd: ["sh", "-c", "uwsm stop || loginctl terminate-user \"$USER\""] },
        { key: "R", icon: "󰜉", label: "Reiniciar", accent: Theme.yellow, cmd: ["systemctl", "reboot"] },
        { key: "P", icon: "󰐥", label: "Desligar",  accent: Theme.red,    cmd: ["systemctl", "poweroff"] }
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
        selectedIndex = 0;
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
        if (isOpen) close();
        else open();
    }

    function triggerAction(idx) {
        if (idx < 0 || idx >= actions.length) return;
        const act = actions[idx];
        close();
        execProc.command = act.cmd;
        execProc.running = false;
        execProc.running = true;
    }

    Process {
        id: execProc
        running: false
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

        WlrLayershell.namespace: "quickshell:powermenu"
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
            color: "#8816161e"
            opacity: root.openProgress

            MouseArea {
                anchors.fill: parent
                onClicked: root.close()
            }
        }

        Rectangle {
            id: card
            width: rowLayout.implicitWidth + 44
            height: 190
            anchors.centerIn: parent
            radius: 24
            color: Theme.bgDrawer
            border.color: Theme.border
            border.width: 1

            opacity: Math.min(1.0, root.openProgress * 1.4)
            scale: 0.92 + 0.08 * root.openProgress

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
            }

            Item {
                id: keyHost
                anchors.fill: parent
                focus: true

                Keys.onEscapePressed: root.close()
                Keys.onReturnPressed: root.triggerAction(root.selectedIndex)
                Keys.onEnterPressed: root.triggerAction(root.selectedIndex)
                Keys.onLeftPressed: root.selectedIndex = (root.selectedIndex - 1 + root.actions.length) % root.actions.length
                Keys.onRightPressed: root.selectedIndex = (root.selectedIndex + 1) % root.actions.length

                Keys.onPressed: (event) => {
                    const ch = (event.text || "").toUpperCase();
                    for (let i = 0; i < root.actions.length; i++) {
                        if (root.actions[i].key === ch) {
                            event.accepted = true;
                            root.triggerAction(i);
                            return;
                        }
                    }
                }
            }

            ColumnLayout {
                anchors.centerIn: parent
                spacing: 14

                RowLayout {
                    id: rowLayout
                    spacing: 14

                    Repeater {
                        model: root.actions

                        delegate: Rectangle {
                            id: btn
                            required property var modelData
                            required property int index

                            readonly property bool isSelected: root.selectedIndex === index
                            readonly property bool isHovered: btnMouse.containsMouse

                            implicitWidth: 112
                            implicitHeight: 118
                            radius: 18
                            color: (isSelected || isHovered) ? Theme.surface : Theme.bgAlt
                            border.color: (isSelected || isHovered) ? modelData.accent : Theme.border
                            border.width: (isSelected || isHovered) ? 2 : 1
                            scale: isHovered ? 1.04 : 1.0

                            Behavior on color { ColorAnimation { duration: 120 } }
                            Behavior on border.color { ColorAnimation { duration: 120 } }
                            Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 8

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: btn.modelData.icon
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 28
                                    color: btn.modelData.accent
                                }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: btn.modelData.label
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.fg
                                }

                                Rectangle {
                                    Layout.alignment: Qt.AlignHCenter
                                    implicitWidth: 22
                                    implicitHeight: 18
                                    radius: 6
                                    color: Theme.bgDark

                                    Text {
                                        anchors.centerIn: parent
                                        text: btn.modelData.key
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: Theme.fgDim
                                    }
                                }
                            }

                            MouseArea {
                                id: btnMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: root.selectedIndex = btn.index
                                onClicked: root.triggerAction(btn.index)
                            }
                        }
                    }
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "←/→ selecionar · Enter confirmar · Tecla rápida (L/S/E/R/P) · Esc cancelar"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.fgDim
                }
            }
        }
    }
}
