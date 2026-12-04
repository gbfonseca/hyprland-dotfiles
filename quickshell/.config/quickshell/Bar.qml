import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "components"

PanelWindow {
    id: barWindow

    readonly property var hyprMonitor: Hyprland.monitorFor(screen)

    WlrLayershell.namespace: "quickshell:bar"

    anchors {
        top: true
        left: true
        right: true
    }

    margins {
        top: Theme.barMarginTop
        left: Theme.barMarginX
        right: Theme.barMarginX
    }

    implicitHeight: Theme.barHeight
    color: "transparent"
    exclusionMode: ExclusionMode.Normal

    Rectangle {
        id: barBg
        anchors.fill: parent
        radius: Theme.barRadius
        color: Theme.bgAlpha
        border.color: Theme.border
        border.width: 1

        // Left section: Workspaces + Active Window
        RowLayout {
            id: leftRow
            anchors {
                left: parent.left
                leftMargin: 8
                verticalCenter: parent.verticalCenter
            }
            spacing: 10

            Workspaces {
                monitor: barWindow.hyprMonitor
            }

            Rectangle {
                visible: activeWin.hasTitle
                width: 1
                height: 14
                color: Theme.border
                Layout.alignment: Qt.AlignVCenter
            }

            ActiveWindow {
                id: activeWin
                monitor: barWindow.hyprMonitor
            }
        }

        // Center section: Clock (truly centered regardless of side widths)
        Clock {
            anchors.centerIn: parent
        }

        // Right section: Systray + Network + Audio
        RowLayout {
            id: rightRow
            anchors {
                right: parent.right
                rightMargin: 8
                verticalCenter: parent.verticalCenter
            }
            spacing: 8

            Tray {
                parentWindow: barWindow
            }

            Network {}

            Audio {}
        }
    }
}
