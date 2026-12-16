import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "components"

PanelWindow {
    id: barWindow

    required property var launcherController
    required property var themePickerController
    required property var settingsController
    required property var notificationsController
    required property var powerMenuController
    required property var rightSidebarController
    required property var mediaPlayerController
    required property var systemMonitorController
    required property var clipboardController
    readonly property var hyprMonitor: Hyprland.monitorFor(screen)

    readonly property bool isVertical: Config.barVariant === "vertical"
    readonly property bool isUnified: Config.barVariant === "unified"
    readonly property bool isFloating: !isVertical && !isUnified && Config.barFloating

    WlrLayershell.namespace: "quickshell:bar"

    anchors {
        top: true
        bottom: isVertical
        left: true
        right: !isVertical
    }

    margins {
        top: isVertical ? 8 : (isFloating ? 6 : 0)
        bottom: isVertical ? 8 : 0
        left: isVertical ? 8 : (isFloating ? 8 : 0)
        right: isVertical ? 0 : (isFloating ? 8 : 0)
    }

    implicitWidth: isVertical ? 44 : 0
    implicitHeight: isVertical ? 0 : Config.barHeight
    color: "transparent"
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: isVertical ? 44 : Config.barHeight

    readonly property color pillBg: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, Config.barOpacity)
    readonly property int groupRadius: isFloating ? Config.barRadius : 0

    // =========================================================================
    // VARIANT A & B: HORIZONTAL TOP BAR ("floating" & "unified" orange-image)
    // =========================================================================
    Item {
        visible: !barWindow.isVertical
        anchors.fill: parent

        // Full-width flush background for "unified" (or non-floating)
        Rectangle {
            visible: !barWindow.isFloating
            anchors.fill: parent
            color: barWindow.pillBg

            Behavior on color { ColorAnimation { duration: 160 } }

            Rectangle {
                anchors {
                    left: parent.left
                    right: parent.right
                    bottom: parent.bottom
                }
                height: 1
                color: Theme.border
            }
        }

        // --- LEFT GROUP ---
        Rectangle {
            id: leftGroup
            anchors {
                left: parent.left
                leftMargin: barWindow.isFloating ? 0 : 8
                verticalCenter: parent.verticalCenter
            }
            height: barWindow.isFloating ? parent.height : parent.height - 6
            width: leftRow.implicitWidth + (barWindow.isFloating ? 14 : 6)
            radius: barWindow.isFloating ? barWindow.groupRadius : 8
            color: barWindow.isFloating ? barWindow.pillBg : "transparent"
            border.color: barWindow.isFloating ? Theme.border : "transparent"
            border.width: barWindow.isFloating ? 1 : 0

            Behavior on color { ColorAnimation { duration: 160 } }
            Behavior on border.color { ColorAnimation { duration: 160 } }

            RowLayout {
                id: leftRow
                anchors.centerIn: parent
                spacing: 8

                Rectangle {
                    implicitWidth: 28
                    implicitHeight: 26
                    radius: Math.max(6, Math.min(10, Config.barRadius - 2))
                    color: osMouse.containsMouse
                        ? Theme.blue
                        : (barWindow.launcherController && barWindow.launcherController.isOpen ? Theme.surfaceHi : Theme.bgAlt)

                    Behavior on color { ColorAnimation { duration: 140 } }

                    Text {
                        anchors.centerIn: parent
                        text: "󰣇"
                        font.family: Theme.fontFamily
                        font.pixelSize: 16
                        color: osMouse.containsMouse ? Theme.bgDark : Theme.blue
                    }

                    MouseArea {
                        id: osMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (barWindow.launcherController) barWindow.launcherController.toggle();
                        }
                    }
                }

                Rectangle {
                    visible: Config.showActiveWindow && activeWin.hasWindow
                    width: 1
                    height: 14
                    color: Theme.border
                }

                ActiveWindow {
                    id: activeWin
                    visible: Config.showActiveWindow && hasWindow
                    monitor: barWindow.hyprMonitor
                    twoLine: barWindow.isUnified
                    maxTitleWidth: barWindow.isUnified ? 230 : 250
                }
            }
        }

        // --- CENTER GROUP ---
        Rectangle {
            id: centerGroup
            anchors.centerIn: parent
            height: barWindow.isFloating ? parent.height : parent.height - 6
            width: centerRow.implicitWidth + 18
            radius: barWindow.isFloating ? barWindow.groupRadius : 12
            color: barWindow.isFloating ? barWindow.pillBg : "transparent"
            border.color: barWindow.isFloating ? Theme.border : "transparent"
            border.width: barWindow.isFloating ? 1 : 0

            Behavior on color { ColorAnimation { duration: 160 } }
            Behavior on border.color { ColorAnimation { duration: 160 } }

            RowLayout {
                id: centerRow
                anchors.centerIn: parent
                spacing: 10

                Resources {
                    visible: Config.showResources
                    parentWindow: barWindow
                    systemMonitorController: barWindow.systemMonitorController
                }

                Rectangle {
                    visible: Config.showResources && Config.showMedia
                    width: 1
                    height: 14
                    color: Theme.border
                }

                MediaPill {
                    visible: Config.showMedia
                    compact: !barWindow.isUnified
                    mediaPlayerController: barWindow.mediaPlayerController
                }

                Rectangle {
                    visible: Config.showResources || Config.showMedia
                    width: 1
                    height: 14
                    color: Theme.border
                }

                // In unified mode, wrap workspaces in a signature end-4 rounded capsule!
                Rectangle {
                    implicitWidth: wsCenter.implicitWidth + (barWindow.isUnified ? 14 : 0)
                    implicitHeight: barWindow.isUnified ? 28 : wsCenter.implicitHeight
                    radius: 14
                    color: barWindow.isUnified ? Theme.bgAlt : "transparent"

                    Workspaces {
                        id: wsCenter
                        anchors.centerIn: parent
                        monitor: barWindow.hyprMonitor
                        vertical: false
                    }
                }

                Rectangle {
                    width: 1
                    height: 14
                    color: Theme.border
                }

                Clock {
                    rightSidebarController: barWindow.rightSidebarController
                }
            }
        }

        // --- RIGHT GROUP ---
        Rectangle {
            id: rightGroup
            anchors {
                right: parent.right
                rightMargin: barWindow.isFloating ? 0 : 8
                verticalCenter: parent.verticalCenter
            }
            height: barWindow.isFloating ? parent.height : parent.height - 6
            width: rightRow.implicitWidth + (barWindow.isFloating ? 14 : 6)
            radius: barWindow.isFloating ? barWindow.groupRadius : 8
            color: barWindow.isFloating ? barWindow.pillBg : "transparent"
            border.color: barWindow.isFloating ? Theme.border : "transparent"
            border.width: barWindow.isFloating ? 1 : 0

            Behavior on color { ColorAnimation { duration: 160 } }
            Behavior on border.color { ColorAnimation { duration: 160 } }

            RowLayout {
                id: rightRow
                anchors.centerIn: parent
                spacing: 6

                Tray {
                    parentWindow: barWindow
                    enabledByConfig: Config.showTray
                }

                Network {
                    visible: Config.showNetwork
                    settingsController: barWindow.settingsController
                }

                Audio {
                    visible: Config.showAudio
                    settingsController: barWindow.settingsController
                }

                Battery {
                    visible: Config.showBattery && available
                    settingsController: barWindow.settingsController
                }

                Rectangle {
                    width: 1
                    height: 14
                    color: Theme.border
                }

                Rectangle {
                    implicitWidth: 26
                    implicitHeight: 26
                    radius: Math.max(6, Math.min(10, Config.barRadius - 3))
                    color: clipMouse.containsMouse
                        ? Theme.surfaceHi
                        : (barWindow.clipboardController && barWindow.clipboardController.isOpen ? Theme.surface : "transparent")

                    Behavior on color { ColorAnimation { duration: 120 } }

                    Text {
                        anchors.centerIn: parent
                        text: "󰅍"
                        font.family: Theme.fontFamily
                        font.pixelSize: 15
                        color: Theme.green
                    }

                    MouseArea {
                        id: clipMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (barWindow.clipboardController) barWindow.clipboardController.toggle();
                        }
                    }
                }

                // AI Chat quick button
                Rectangle {
                    implicitWidth: 26
                    implicitHeight: 26
                    radius: Math.max(6, Math.min(10, Config.barRadius - 3))
                    color: aiMouse.containsMouse
                        ? Theme.surfaceHi
                        : (barWindow.rightSidebarController && barWindow.rightSidebarController.isOpen && barWindow.rightSidebarController.topTab === 1 ? Theme.surface : "transparent")

                    Behavior on color { ColorAnimation { duration: 120 } }

                    Text {
                        anchors.centerIn: parent
                        text: "󰚩"
                        font.family: Theme.fontFamily
                        font.pixelSize: 15
                        color: Theme.cyan
                    }

                    MouseArea {
                        id: aiMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (barWindow.rightSidebarController) barWindow.rightSidebarController.toggleAi();
                        }
                    }
                }

                // Notification Center / Right Sidebar bell
                Rectangle {
                    implicitWidth: notifRow.implicitWidth + 12
                    implicitHeight: 26
                    radius: Math.max(6, Math.min(10, Config.barRadius - 3))
                    color: notifMouse.containsMouse
                        ? Theme.surfaceHi
                        : (barWindow.rightSidebarController && barWindow.rightSidebarController.isOpen ? Theme.surface : "transparent")

                    Behavior on color { ColorAnimation { duration: 120 } }

                    RowLayout {
                        id: notifRow
                        anchors.centerIn: parent
                        spacing: 4

                        Text {
                            text: (barWindow.notificationsController && barWindow.notificationsController.dnd) ? "󰂛" : "󰂚"
                            font.family: Theme.fontFamily
                            font.pixelSize: 15
                            color: (barWindow.notificationsController && barWindow.notificationsController.dnd)
                                ? Theme.yellow
                                : ((barWindow.notificationsController && barWindow.notificationsController.count > 0) ? Theme.blue : Theme.fgMuted)
                        }

                        Text {
                            visible: barWindow.notificationsController && barWindow.notificationsController.count > 0
                            text: barWindow.notificationsController ? barWindow.notificationsController.count : ""
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            font.bold: true
                            color: Theme.blue
                        }
                    }

                    MouseArea {
                        id: notifMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: (mouse) => {
                            if (mouse.button === Qt.RightButton) {
                                if (barWindow.notificationsController) barWindow.notificationsController.toggleDnd();
                            } else if (barWindow.rightSidebarController) {
                                barWindow.rightSidebarController.toggle();
                            }
                        }
                    }
                }

                // Quick Theme Switcher button
                Rectangle {
                    implicitWidth: 26
                    implicitHeight: 26
                    radius: Math.max(6, Math.min(10, Config.barRadius - 3))
                    color: themeMouse.containsMouse
                        ? Theme.surfaceHi
                        : (barWindow.themePickerController && barWindow.themePickerController.isOpen ? Theme.surface : "transparent")

                    Behavior on color { ColorAnimation { duration: 120 } }

                    Text {
                        anchors.centerIn: parent
                        text: "󰏘"
                        font.family: Theme.fontFamily
                        font.pixelSize: 15
                        color: Theme.purple
                    }

                    MouseArea {
                        id: themeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (barWindow.themePickerController) barWindow.themePickerController.toggle();
                        }
                    }
                }

                // Settings gear button
                Rectangle {
                    implicitWidth: 26
                    implicitHeight: 26
                    radius: Math.max(6, Math.min(10, Config.barRadius - 3))
                    color: settingsMouse.containsMouse
                        ? Theme.surfaceHi
                        : (barWindow.settingsController && barWindow.settingsController.isOpen ? Theme.surface : "transparent")

                    Behavior on color { ColorAnimation { duration: 120 } }

                    Text {
                        anchors.centerIn: parent
                        text: "󰒓"
                        font.family: Theme.fontFamily
                        font.pixelSize: 15
                        color: Theme.blue
                    }

                    MouseArea {
                        id: settingsMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (barWindow.settingsController) barWindow.settingsController.toggle();
                        }
                    }
                }

                // Power Menu button
                Rectangle {
                    implicitWidth: 26
                    implicitHeight: 26
                    radius: Math.max(6, Math.min(10, Config.barRadius - 3))
                    color: powerMouse.containsMouse
                        ? Theme.surfaceHi
                        : (barWindow.powerMenuController && barWindow.powerMenuController.isOpen ? Theme.surface : "transparent")

                    Behavior on color { ColorAnimation { duration: 120 } }

                    Text {
                        anchors.centerIn: parent
                        text: "󰐥"
                        font.family: Theme.fontFamily
                        font.pixelSize: 15
                        color: Theme.red
                    }

                    MouseArea {
                        id: powerMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (barWindow.powerMenuController) barWindow.powerMenuController.toggle();
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // VARIANT C: VERTICAL LEFT BAR ("vertical" — Caelestia style)
    // =========================================================================
    Rectangle {
        visible: barWindow.isVertical
        anchors.fill: parent
        radius: 16
        color: barWindow.pillBg
        border.color: Theme.border
        border.width: 1

        Behavior on color { ColorAnimation { duration: 160 } }

        ColumnLayout {
            anchors.fill: parent
            anchors.topMargin: 8
            anchors.bottomMargin: 8
            spacing: 10

            // Top: OS / Launcher trigger
            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: 32
                implicitHeight: 32
                radius: 16
                color: vOsMouse.containsMouse ? Theme.blue : Theme.bgAlt

                Text {
                    anchors.centerIn: parent
                    text: "󰣇"
                    font.family: Theme.fontFamily
                    font.pixelSize: 18
                    color: vOsMouse.containsMouse ? Theme.bgDark : Theme.blue
                }

                MouseArea {
                    id: vOsMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { if (barWindow.launcherController) barWindow.launcherController.toggle(); }
                }
            }

            // Vertical Workspaces capsule
            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: 32
                implicitHeight: vWs.implicitHeight + 12
                radius: 14
                color: Theme.bgAlt

                Workspaces {
                    id: vWs
                    anchors.centerIn: parent
                    monitor: barWindow.hyprMonitor
                    vertical: true
                }
            }

            Item { Layout.fillHeight: true }

            // Center: Media Player quick trigger
            Rectangle {
                visible: Config.showMedia
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: 32
                implicitHeight: 32
                radius: 12
                color: vMedMouse.containsMouse ? Theme.surfaceHi : Theme.bgAlt

                Text {
                    anchors.centerIn: parent
                    text: "󰎈"
                    font.family: Theme.fontFamily
                    font.pixelSize: 16
                    color: Theme.cyan
                }

                MouseArea {
                    id: vMedMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { if (barWindow.mediaPlayerController) barWindow.mediaPlayerController.toggle(); }
                }
            }

            Item { Layout.fillHeight: true }

            // Bottom quick action rail (Clipboard + Bell + Theme + Settings + Power)
            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: 32
                implicitHeight: vUtilCol.implicitHeight + 12
                radius: 14
                color: Theme.bgAlt

                ColumnLayout {
                    id: vUtilCol
                    anchors.centerIn: parent
                    spacing: 10

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "󰅍"
                        font.family: Theme.fontFamily
                        font.pixelSize: 15
                        color: Theme.green

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -4
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { if (barWindow.clipboardController) barWindow.clipboardController.toggle(); }
                        }
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: (barWindow.notificationsController && barWindow.notificationsController.dnd) ? "󰂛" : "󰂚"
                        font.family: Theme.fontFamily
                        font.pixelSize: 15
                        color: (barWindow.notificationsController && barWindow.notificationsController.count > 0) ? Theme.blue : Theme.fgMuted

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -4
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { if (barWindow.rightSidebarController) barWindow.rightSidebarController.toggle(); }
                        }
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "󰏘"
                        font.family: Theme.fontFamily
                        font.pixelSize: 15
                        color: Theme.purple

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -4
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { if (barWindow.themePickerController) barWindow.themePickerController.toggle(); }
                        }
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "󰒓"
                        font.family: Theme.fontFamily
                        font.pixelSize: 15
                        color: Theme.blue

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -4
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { if (barWindow.settingsController) barWindow.settingsController.toggle(); }
                        }
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "󰐥"
                        font.family: Theme.fontFamily
                        font.pixelSize: 15
                        color: Theme.red

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -4
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { if (barWindow.powerMenuController) barWindow.powerMenuController.toggle(); }
                        }
                    }
                }
            }

            // Stacked vertical clock (click opens Calendar!)
            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: 32
                implicitHeight: vClkCol.implicitHeight + 12
                radius: 14
                color: vClkMouse.containsMouse ? Theme.surfaceHi : Theme.bgAlt

                SystemClock {
                    id: vClock
                    precision: SystemClock.Minutes
                }

                ColumnLayout {
                    id: vClkCol
                    anchors.centerIn: parent
                    spacing: 1

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Qt.formatDateTime(vClock.date, "HH")
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        font.bold: true
                        color: Theme.blue
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Qt.formatDateTime(vClock.date, "mm")
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.fg
                    }
                }

                MouseArea {
                    id: vClkMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { if (barWindow.rightSidebarController) barWindow.rightSidebarController.toggle(0); }
                }
            }
        }
    }
}
