import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Notifications
import Quickshell.Widgets
import "components/sidebar"

Scope {
    id: root

    required property var notificationsController
    required property var settingsController
    required property var powerMenuController

    property bool isOpen: false
    property real openProgress: 0.0
    property int topTab: 0      // 0: Painel (Controls/Notifs/Calendar), 1: AI Chat
    property int bottomTab: 0   // 0: Calendar, 1: To-Do, 2: Timer
    property var targetScreen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null

    signal opened()

    readonly property var bottomTabs: [
        { icon: "󰃭", label: "Calendário" },
        { icon: "󰄲", label: "To-Do" },
        { icon: "󰔟", label: "Timer" }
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

    function open(tabIndex, mainTab) {
        if (typeof mainTab === "number") {
            topTab = mainTab;
        } else if (typeof tabIndex === "number") {
            topTab = 0;
        }
        if (typeof tabIndex === "number") {
            bottomTab = tabIndex;
        }
        targetScreen = resolveFocusedScreen();
        opened();
        isOpen = true;
        if (notificationsController) notificationsController.suppressPopups = true;
        closeAnim.stop();
        openAnim.restart();
        quickControls.refreshStatus();
        focusTimer.restart();
    }

    function openAi() {
        open(undefined, 1);
    }

    function toggleAi() {
        if (isOpen && topTab === 1) close();
        else openAi();
    }

    function close() {
        if (!isOpen) return;
        isOpen = false;
        if (notificationsController) notificationsController.suppressPopups = false;
        openAnim.stop();
        closeAnim.restart();
    }

    function toggle(tabIndex) {
        if (isOpen && topTab === 0 && (typeof tabIndex !== "number" || bottomTab === tabIndex)) {
            close();
        } else {
            open(tabIndex, 0);
        }
    }

    NumberAnimation {
        id: openAnim
        target: root
        property: "openProgress"
        to: 1.0
        duration: 280
        easing.type: Easing.OutExpo
    }

    NumberAnimation {
        id: closeAnim
        target: root
        property: "openProgress"
        to: 0.0
        duration: 180
        easing.type: Easing.InCubic
    }

    Timer {
        id: focusTimer
        interval: 30
        repeat: false
        onTriggered: {
            if (root.topTab === 1) aiChat.focusInput();
            else keyHost.forceActiveFocus();
        }
    }

    PanelWindow {
        id: overlay
        screen: root.targetScreen
        visible: root.isOpen || root.openProgress > 0.001

        WlrLayershell.namespace: "quickshell:sidebar"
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

        // Subtle click-catcher backdrop (no blur, keeps desktop crisp)
        Rectangle {
            anchors.fill: parent
            color: "#1a000000"
            opacity: root.openProgress

            MouseArea {
                anchors.fill: parent
                onClicked: root.close()
            }
        }

        // Right Sidebar Container (end-4 style, crisp solid surface)
        Rectangle {
            id: sidebar
            width: 420

            anchors {
                top: parent.top
                bottom: parent.bottom
                right: parent.right
                topMargin: Config.barVariant === "vertical" ? 10 : (Config.barHeight + (Config.barVariant === "floating" ? 14 : 8))
                bottomMargin: 10
                rightMargin: 10
            }

            radius: 22
            color: Theme.bg
            border.color: Theme.border
            border.width: 1
            clip: true

            opacity: Math.min(1.0, root.openProgress * 1.4)
            transform: Translate {
                x: (1.0 - root.openProgress) * 90
            }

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

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 12

                // --- MODE SWITCHER: Painel | AI Chat ---
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 34
                    radius: 12
                    color: Theme.bgDark
                    border.color: Theme.border
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 3
                        spacing: 4

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 9
                            color: root.topTab === 0 ? Theme.surface : "transparent"

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 6

                                Text {
                                    text: "󰒓"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 13
                                    color: root.topTab === 0 ? Theme.blue : Theme.fgDim
                                }

                                Text {
                                    text: "Painel"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    font.bold: root.topTab === 0
                                    color: root.topTab === 0 ? Theme.fg : Theme.fgMuted
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.topTab = 0
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 9
                            color: root.topTab === 1 ? Theme.surface : "transparent"

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 6

                                Text {
                                    text: "󰚩"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 13
                                    color: root.topTab === 1 ? Theme.blue : Theme.fgDim
                                }

                                Text {
                                    text: "AI Chat"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    font.bold: root.topTab === 1
                                    color: root.topTab === 1 ? Theme.fg : Theme.fgMuted
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.topTab = 1;
                                    aiChat.focusInput();
                                }
                            }
                        }
                    }
                }

                // --- PAGE 1: AI CHAT ---
                AiChatWidget {
                    id: aiChat
                    visible: root.topTab === 1
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    onRequestClose: root.close()
                }

                // --- PAGE 0: CONTROL PANEL + NOTIFICATIONS + BOTTOM WIDGETS ---
                ColumnLayout {
                    visible: root.topTab === 0
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 12

                // --- TOP: Uptime, Volume Slider & Quick Toggles ---
                QuickControls {
                    id: quickControls
                    Layout.fillWidth: true
                    notificationsController: root.notificationsController
                    settingsController: root.settingsController
                    powerMenuController: root.powerMenuController
                    onRequestClose: root.close()
                }

                // --- MIDDLE: Notifications Card ---
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 16
                    color: Theme.bgDark
                    border.color: Theme.border
                    border.width: 1
                    clip: true

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 8

                        ListView {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: 6
                            boundsBehavior: Flickable.StopAtBounds
                            model: root.notificationsController ? root.notificationsController.notificationsModel : null

                            delegate: Rectangle {
                                id: nItem
                                required property var modelData
                                readonly property bool isCritical: modelData && modelData.urgency === NotificationUrgency.Critical
                                readonly property string iconPath: {
                                    if (!modelData) return "";
                                    if (modelData.image && modelData.image.length > 0) return modelData.image;
                                    if (modelData.appIcon && modelData.appIcon.length > 0) return Quickshell.iconPath(modelData.appIcon, true);
                                    return "";
                                }

                                width: ListView.view.width
                                height: nRow.implicitHeight + 18
                                radius: 12
                                color: Theme.bgAlt
                                border.color: isCritical ? Theme.red : Theme.border
                                border.width: 1

                                RowLayout {
                                    id: nRow
                                    anchors {
                                        left: parent.left
                                        right: parent.right
                                        top: parent.top
                                        margins: 9
                                    }
                                    spacing: 10

                                    IconImage {
                                        Layout.preferredWidth: 26
                                        Layout.preferredHeight: 26
                                        Layout.alignment: Qt.AlignTop
                                        visible: nItem.iconPath.length > 0
                                        source: nItem.iconPath
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2

                                        RowLayout {
                                            Layout.fillWidth: true

                                            Text {
                                                text: (nItem.modelData && nItem.modelData.appName) ? nItem.modelData.appName : "Sistema"
                                                font.family: Theme.fontFamily
                                                font.pixelSize: 10
                                                font.bold: true
                                                color: nItem.isCritical ? Theme.red : Theme.blue
                                                Layout.fillWidth: true
                                                elide: Text.ElideRight
                                            }

                                            Text {
                                                text: "󰅖"
                                                font.family: Theme.fontFamily
                                                font.pixelSize: 12
                                                color: closeNMouse.containsMouse ? Theme.fg : Theme.fgDim

                                                MouseArea {
                                                    id: closeNMouse
                                                    anchors.fill: parent
                                                    anchors.margins: -4
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        if (nItem.modelData) {
                                                            root.notificationsController.removePopupById(nItem.modelData.id);
                                                            nItem.modelData.dismiss();
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: nItem.modelData ? nItem.modelData.summary : ""
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 11
                                            font.bold: true
                                            color: Theme.fg
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            visible: text.length > 0
                                            text: nItem.modelData ? nItem.modelData.body : ""
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 10
                                            color: Theme.fgMuted
                                            wrapMode: Text.Wrap
                                            maximumLineCount: 2
                                            elide: Text.ElideRight
                                        }
                                    }
                                }
                            }

                            ColumnLayout {
                                anchors.centerIn: parent
                                visible: !root.notificationsController || root.notificationsController.count === 0
                                spacing: 4

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: (root.notificationsController && root.notificationsController.dnd) ? "󰂛" : "󰂜"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 26
                                    color: Theme.fgDim
                                }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: (root.notificationsController && root.notificationsController.dnd)
                                        ? "Modo Não Perturbe ativo"
                                        : "Sem notificações"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    color: Theme.fgDim
                                }
                            }
                        }

                        // Notifications footer bar (matching end-4 reference!)
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Rectangle {
                                implicitWidth: 28
                                implicitHeight: 26
                                radius: 9
                                color: dndBtnMouse.containsMouse ? Theme.surfaceHi : Theme.bgAlt

                                Text {
                                    anchors.centerIn: parent
                                    text: (root.notificationsController && root.notificationsController.dnd) ? "󰂛" : "󰂚"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 13
                                    color: (root.notificationsController && root.notificationsController.dnd) ? Theme.yellow : Theme.fgMuted
                                }

                                MouseArea {
                                    id: dndBtnMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root.notificationsController) root.notificationsController.toggleDnd();
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 26
                                radius: 9
                                color: Theme.bgAlt

                                Text {
                                    anchors.centerIn: parent
                                    readonly property int nCount: root.notificationsController ? root.notificationsController.count : 0
                                    text: nCount === 0 ? "0 notificações" : (nCount === 1 ? "1 notificação" : nCount + " notificações")
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    color: Theme.fgMuted
                                }
                            }

                            Rectangle {
                                implicitWidth: 28
                                implicitHeight: 26
                                radius: 9
                                color: clrMouse.containsMouse ? Theme.surfaceHi : Theme.bgAlt

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰎟"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 14
                                    color: (root.notificationsController && root.notificationsController.count > 0) ? Theme.red : Theme.fgDim
                                }

                                MouseArea {
                                    id: clrMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root.notificationsController) root.notificationsController.clearAll();
                                    }
                                }
                            }
                        }
                    }
                }

                // --- BOTTOM: Tabbed Calendar / To-Do / Timer Card (end-4 layout!) ---
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 274
                    radius: 16
                    color: Theme.bgDark
                    border.color: Theme.border
                    border.width: 1
                    clip: true

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 10

                        // Left vertical icon tab rail (fixed 66px width!)
                        ColumnLayout {
                            Layout.fillWidth: false
                            Layout.minimumWidth: 66
                            Layout.preferredWidth: 66
                            Layout.maximumWidth: 66
                            Layout.fillHeight: true
                            spacing: 6

                            Repeater {
                                model: root.bottomTabs

                                delegate: Rectangle {
                                    id: bTab
                                    required property var modelData
                                    required property int index
                                    readonly property bool isCurrent: root.bottomTab === index

                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 12
                                    color: isCurrent
                                        ? Theme.surface
                                        : (bTabMouse.containsMouse ? Theme.bgAlt : "transparent")

                                    Behavior on color { ColorAnimation { duration: 120 } }

                                    ColumnLayout {
                                        anchors.centerIn: parent
                                        spacing: 3

                                        Text {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: bTab.modelData.icon
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 17
                                            color: bTab.isCurrent ? Theme.blue : Theme.fgDim
                                        }

                                        Text {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: bTab.modelData.label
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 9
                                            font.bold: bTab.isCurrent
                                            color: bTab.isCurrent ? Theme.fg : Theme.fgDim
                                        }
                                    }

                                    MouseArea {
                                        id: bTabMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.bottomTab = bTab.index
                                    }
                                }
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 1
                            Layout.fillHeight: true
                            color: Theme.border
                        }

                        // Active bottom widget page
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            CalendarWidget {
                                anchors.fill: parent
                                visible: root.bottomTab === 0
                            }

                            TodoWidget {
                                anchors.fill: parent
                                visible: root.bottomTab === 1
                            }

                            TimerWidget {
                                anchors.fill: parent
                                visible: root.bottomTab === 2
                            }
                        }
                    }
                }
                }
            }
        }
    }
}
