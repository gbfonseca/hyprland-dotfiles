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
    readonly property var hyprMonitor: Hyprland.monitorFor(screen)

    WlrLayershell.namespace: "quickshell:bar"

    anchors {
        top: true
        bottom: true
        left: true
    }

    margins {
        top: Theme.barMargin
        bottom: Theme.barMargin
        left: Theme.barMargin
    }

    implicitWidth: Theme.barWidth
    color: "transparent"
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: Theme.barWidth

    Rectangle {
        id: barBg
        anchors.fill: parent
        radius: Theme.barRadius
        color: Theme.bgAlpha
        border.color: Theme.border
        border.width: 1

        ColumnLayout {
            anchors.fill: parent
            anchors.topMargin: 8
            anchors.bottomMargin: 8
            spacing: 10

            // Top: OS / Launcher trigger button
            Rectangle {
                id: osBtn
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: Theme.innerWidth
                implicitHeight: Theme.innerWidth
                radius: Theme.innerWidth / 2
                color: osMouse.containsMouse
                    ? Theme.blue
                    : (barWindow.launcherController && barWindow.launcherController.isOpen ? Theme.surfaceHi : Theme.bgAlt)

                Behavior on color {
                    ColorAnimation { duration: 150 }
                }

                Text {
                    anchors.centerIn: parent
                    text: "󰣇"
                    font.family: Theme.fontFamily
                    font.pixelSize: 18
                    color: osMouse.containsMouse ? Theme.bgDark : Theme.blue

                    Behavior on color {
                        ColorAnimation { duration: 150 }
                    }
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

            // Top: Vertical Caelestia-style Workspaces capsule
            Workspaces {
                Layout.alignment: Qt.AlignHCenter
                monitor: barWindow.hyprMonitor
            }

            // Flexible spacer
            Item { Layout.fillHeight: true }

            // Center: Active Window indicator (subtle icon pill)
            ActiveWindow {
                Layout.alignment: Qt.AlignHCenter
                monitor: barWindow.hyprMonitor
            }

            // Flexible spacer
            Item { Layout.fillHeight: true }

            // Bottom: Vertical System Tray capsule
            Tray {
                Layout.alignment: Qt.AlignHCenter
                parentWindow: barWindow
            }

            // Bottom: Unified Status Pill (Theme + Network + Audio)
            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: Theme.innerWidth
                implicitHeight: statusCol.implicitHeight + 12
                radius: Theme.pillRadius
                color: Theme.bgAlt

                ColumnLayout {
                    id: statusCol
                    anchors.centerIn: parent
                    spacing: 8

                    Item {
                        Layout.alignment: Qt.AlignHCenter
                        implicitWidth: 26
                        implicitHeight: 24

                        Rectangle {
                            anchors.fill: parent
                            radius: 8
                            color: themeBtnMouse.containsMouse
                                ? Theme.surfaceHi
                                : (barWindow.themePickerController && barWindow.themePickerController.isOpen ? Theme.surface : "transparent")

                            Behavior on color { ColorAnimation { duration: 120 } }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: "󰏘"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.iconSize
                            color: Theme.purple
                        }

                        MouseArea {
                            id: themeBtnMouse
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

                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        width: 16
                        height: 1
                        color: Theme.border
                    }

                    Network {
                        Layout.alignment: Qt.AlignHCenter
                    }

                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        width: 16
                        height: 1
                        color: Theme.border
                    }

                    Audio {
                        Layout.alignment: Qt.AlignHCenter
                    }
                }
            }

            // Bottom: Stacked vertical clock (HH / mm)
            Clock {
                Layout.alignment: Qt.AlignHCenter
            }
        }
    }
}
