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
    readonly property var hyprMonitor: Hyprland.monitorFor(screen)

    WlrLayershell.namespace: "quickshell:bar"

    anchors {
        top: true
        left: true
        right: true
    }

    margins {
        top: Config.barFloating ? 6 : 0
        left: Config.barFloating ? 8 : 0
        right: Config.barFloating ? 8 : 0
    }

    implicitHeight: Config.barHeight
    color: "transparent"
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: Config.barHeight

    readonly property color pillBg: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, Config.barOpacity)
    readonly property int groupRadius: Config.barFloating ? Config.barRadius : 0

    // Optional full-width background when barFloating is disabled (flush top edge mode)
    Rectangle {
        visible: !Config.barFloating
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

    // --- LEFT GROUP: Launcher button + Active Window ---
    Rectangle {
        id: leftGroup
        anchors {
            left: parent.left
            leftMargin: Config.barFloating ? 0 : 8
            verticalCenter: parent.verticalCenter
        }
        height: Config.barFloating ? parent.height : parent.height - 6
        width: leftRow.implicitWidth + 14
        radius: Config.barFloating ? barWindow.groupRadius : Math.min(10, Config.barRadius)
        color: Config.barFloating ? barWindow.pillBg : "transparent"
        border.color: Config.barFloating ? Theme.border : "transparent"
        border.width: Config.barFloating ? 1 : 0

        Behavior on color { ColorAnimation { duration: 160 } }
        Behavior on border.color { ColorAnimation { duration: 160 } }

        RowLayout {
            id: leftRow
            anchors.centerIn: parent
            spacing: 8

            // OS / App Launcher pill button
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

                    Behavior on color { ColorAnimation { duration: 140 } }
                }

                MouseArea {
                    id: osMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (barWindow.launcherController) {
                            barWindow.launcherController.toggle();
                        }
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
            }
        }
    }

    // --- CENTER GROUP (end-4 hub): Resources + Workspaces + Clock ---
    Rectangle {
        id: centerGroup
        anchors.centerIn: parent
        height: Config.barFloating ? parent.height : parent.height - 6
        width: centerRow.implicitWidth + 18
        radius: Config.barFloating ? barWindow.groupRadius : Math.min(10, Config.barRadius)
        color: Config.barFloating ? barWindow.pillBg : Theme.bgAlt
        border.color: Config.barFloating ? Theme.border : "transparent"
        border.width: Config.barFloating ? 1 : 0

        Behavior on color { ColorAnimation { duration: 160 } }
        Behavior on border.color { ColorAnimation { duration: 160 } }

        RowLayout {
            id: centerRow
            anchors.centerIn: parent
            spacing: 10

            Resources {
                visible: Config.showResources
            }

            Rectangle {
                visible: Config.showResources
                width: 1
                height: 14
                color: Theme.border
            }

            Workspaces {
                monitor: barWindow.hyprMonitor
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

    // --- RIGHT GROUP: Tray + Network + Audio + Theme + Settings ---
    Rectangle {
        id: rightGroup
        anchors {
            right: parent.right
            rightMargin: Config.barFloating ? 0 : 8
            verticalCenter: parent.verticalCenter
        }
        height: Config.barFloating ? parent.height : parent.height - 6
        width: rightRow.implicitWidth + 14
        radius: Config.barFloating ? barWindow.groupRadius : Math.min(10, Config.barRadius)
        color: Config.barFloating ? barWindow.pillBg : "transparent"
        border.color: Config.barFloating ? Theme.border : "transparent"
        border.width: Config.barFloating ? 1 : 0

        Behavior on color { ColorAnimation { duration: 160 } }
        Behavior on border.color { ColorAnimation { duration: 160 } }

        RowLayout {
            id: rightRow
            anchors.centerIn: parent
            spacing: 6

            Tray {
                id: trayModule
                parentWindow: barWindow
                enabledByConfig: Config.showTray
            }

            Network {
                visible: Config.showNetwork
            }

            Audio {
                visible: Config.showAudio
            }

            Rectangle {
                width: 1
                height: 14
                color: Theme.border
            }

            // Notification Center / Right Sidebar bell button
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
                        if (barWindow.themePickerController) {
                            barWindow.themePickerController.toggle();
                        }
                    }
                }
            }

            // Settings UI gear button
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
                        if (barWindow.settingsController) {
                            barWindow.settingsController.toggle();
                        }
                    }
                }
            }

            // Power / Session menu button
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
                        if (barWindow.powerMenuController) {
                            barWindow.powerMenuController.toggle();
                        }
                    }
                }
            }
        }
    }
}
