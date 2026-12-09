import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import ".."

Rectangle {
    id: root

    property var settingsController: null

    readonly property var device: UPower.displayDevice
    readonly property bool available: device && device.ready && device.isLaptopBattery && device.isPresent
    readonly property int percent: available ? Math.round(device.percentage * 100) : 0
    readonly property bool charging: available && (device.state === UPowerDeviceState.Charging
        || device.state === UPowerDeviceState.FullyCharged
        || device.state === UPowerDeviceState.PendingCharge)

    readonly property var dischargeIcons: ["󰂎", "󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂁", "󰂂", "󰁹"]
    readonly property var chargeIcons: ["󰢟", "󰢜", "󰂆", "󰂇", "󰂈", "󰢝", "󰂉", "󰢞", "󰂊", "󰂋", "󰂅"]

    readonly property color levelColor: {
        if (charging) return Theme.green;
        if (percent <= 15) return Theme.red;
        if (percent <= 30) return Theme.yellow;
        return Theme.cyan;
    }

    visible: available
    implicitWidth: contentRow.implicitWidth + 14
    implicitHeight: 26
    radius: 8
    color: mouseArea.containsMouse ? Theme.surfaceHi : Theme.bgAlt

    Behavior on color { ColorAnimation { duration: 120 } }

    RowLayout {
        id: contentRow
        anchors.centerIn: parent
        spacing: 5

        Text {
            font.family: Theme.fontFamily
            font.pixelSize: 14
            color: root.levelColor
            text: {
                const idx = Math.max(0, Math.min(10, Math.round(root.percent / 10)));
                return root.charging ? root.chargeIcons[idx] : root.dischargeIcons[idx];
            }
        }

        Text {
            font.family: Theme.fontFamily
            font.pixelSize: 11
            font.bold: true
            color: root.percent <= 15 && !root.charging ? Theme.red : Theme.fg
            text: root.percent + "%"
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (root.settingsController && root.settingsController.hasTab("power")) {
                root.settingsController.open("power");
            }
        }
    }
}
