import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: root

    property bool isOpen: false
    property var targetScreen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    property int selectedIndex: 0

    signal opened()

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

    function syncSelectedToCurrent() {
        for (let i = 0; i < Theme.themes.length; i++) {
            if (Theme.themes[i].id === Theme.currentId) {
                selectedIndex = i;
                return;
            }
        }
        selectedIndex = 0;
    }

    function open() {
        targetScreen = resolveFocusedScreen();
        syncSelectedToCurrent();
        opened();
        isOpen = true;
        focusTimer.restart();
    }

    function close() {
        isOpen = false;
    }

    function toggle() {
        if (isOpen) {
            close();
        } else {
            open();
        }
    }

    function applySelected() {
        if (selectedIndex >= 0 && selectedIndex < Theme.themes.length) {
            Theme.setTheme(Theme.themes[selectedIndex].id);
        }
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
        visible: root.isOpen

        WlrLayershell.namespace: "quickshell:theme-picker"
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

        // Dim backdrop — click outside to close
        Rectangle {
            anchors.fill: parent
            color: "#6616161e"
            opacity: root.isOpen ? 1 : 0

            Behavior on opacity {
                NumberAnimation { duration: 160 }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.close()
            }
        }

        // Caelestia-style bottom-centered Theme Picker drawer
        Rectangle {
            id: drawer
            width: 520
            height: Math.min(480, Theme.themes.length * 60 + 76)

            anchors {
                bottom: parent.bottom
                bottomMargin: 12
                horizontalCenter: parent.horizontalCenter
            }

            radius: 22
            color: Theme.bgDrawer
            border.color: Theme.border
            border.width: 1
            clip: true

            Behavior on color { ColorAnimation { duration: 180 } }
            Behavior on border.color { ColorAnimation { duration: 180 } }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
            }

            Item {
                id: keyHost
                anchors.fill: parent
                focus: true

                Keys.onEscapePressed: root.close()
                Keys.onReturnPressed: root.applySelected()
                Keys.onEnterPressed: root.applySelected()

                Keys.onDownPressed: {
                    if (Theme.themes.length === 0) return;
                    root.selectedIndex = (root.selectedIndex + 1) % Theme.themes.length;
                    root.applySelected();
                }

                Keys.onUpPressed: {
                    if (Theme.themes.length === 0) return;
                    root.selectedIndex = (root.selectedIndex - 1 + Theme.themes.length) % Theme.themes.length;
                    root.applySelected();
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                // Header
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "󰏘"
                        font.family: Theme.fontFamily
                        font.pixelSize: 18
                        color: Theme.blue
                    }

                    Text {
                        text: "Temas"
                        font.family: Theme.fontFamily
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.fg
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: "↑↓ trocar ao vivo · Esc fechar"
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        color: Theme.fgDim
                    }
                }

                // Theme list
                ListView {
                    id: themeList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 6
                    boundsBehavior: Flickable.StopAtBounds
                    model: Theme.themes

                    delegate: Rectangle {
                        id: card
                        required property var modelData
                        required property int index

                        readonly property bool isActive: modelData && modelData.id === Theme.currentId
                        readonly property bool isHovered: cardMouse.containsMouse

                        width: themeList.width
                        height: 54
                        radius: 14
                        color: isActive
                            ? Theme.surface
                            : (isHovered ? Theme.bgAlt : "transparent")
                        border.color: isActive ? Theme.blue : "transparent"
                        border.width: isActive ? 1 : 0

                        Behavior on color { ColorAnimation { duration: 140 } }
                        Behavior on border.color { ColorAnimation { duration: 140 } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 14
                            anchors.rightMargin: 14
                            spacing: 12

                            // Swatch preview pill
                            Rectangle {
                                Layout.preferredWidth: 74
                                Layout.preferredHeight: 30
                                radius: 10
                                color: card.modelData.bg
                                border.color: card.modelData.border
                                border.width: 1

                                Row {
                                    anchors.centerIn: parent
                                    spacing: 4

                                    Repeater {
                                        model: [
                                            card.modelData.surface,
                                            card.modelData.blue,
                                            card.modelData.purple,
                                            card.modelData.cyan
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

                            // Name + description
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    Layout.fillWidth: true
                                    text: card.modelData.name
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 13
                                    font.bold: card.isActive
                                    color: card.isActive ? Theme.fg : Theme.fgMuted
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: card.modelData.description || ""
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    color: Theme.fgDim
                                    elide: Text.ElideRight
                                }
                            }

                            // Active checkmark
                            Text {
                                visible: card.isActive
                                text: "󰄬"
                                font.family: Theme.fontFamily
                                font.pixelSize: 16
                                color: Theme.blue
                            }
                        }

                        MouseArea {
                            id: cardMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.selectedIndex = card.index;
                                Theme.setTheme(card.modelData.id);
                            }
                        }
                    }
                }
            }
        }
    }
}
