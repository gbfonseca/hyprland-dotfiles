import QtQml
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import ".."

ColumnLayout {
    id: root

    property bool active: false

    Layout.fillWidth: true
    spacing: 8

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool powered: adapter !== null && adapter.enabled
    readonly property bool blocked: adapter !== null && adapter.state === BluetoothAdapterState.Blocked

    readonly property var allDevices: adapter ? adapter.devices.values : []

    readonly property var pairedDevices: allDevices
        .filter(d => d.paired || d.bonded)
        .sort((a, b) => (a.connected === b.connected) ? a.name.localeCompare(b.name) : (a.connected ? -1 : 1))

    // Sem deviceName o BlueZ só conhece o MAC: listar esses polui a lista com dezenas de beacons.
    readonly property var availableDevices: allDevices
        .filter(d => !d.paired && !d.bonded && d.deviceName && d.deviceName.length > 0)
        .sort((a, b) => a.name.localeCompare(b.name))

    readonly property int connectedCount: pairedDevices.filter(d => d.connected).length

    Binding {
        target: root.adapter
        property: "discovering"
        value: root.active && root.powered
        when: root.adapter !== null
    }

    property string pendingPair: ""

    // pair() sozinho não conecta nem marca como confiável (sem trusted o aparelho
    // não reconecta sozinho). Fica fora do DeviceRow porque a linha é destruída
    // ao mudar de lista justamente quando paired muda.
    Instantiator {
        model: root.allDevices
        delegate: Connections {
            required property var modelData
            target: modelData
            function onPairedChanged() {
                if (modelData.paired && modelData.address === root.pendingPair) {
                    root.pendingPair = "";
                    modelData.trusted = true;
                    modelData.connect();
                }
            }
        }
    }

    function deviceIcon(d) {
        const i = (d.icon || "").toLowerCase();
        if (i.includes("headset") || i.includes("headphone")) return "󰋋";
        if (i.includes("audio") || i.includes("speaker")) return "󰓃";
        if (i.includes("mouse")) return "󰍽";
        if (i.includes("keyboard")) return "󰌌";
        if (i.includes("gaming") || i.includes("joystick")) return "󰊴";
        if (i.includes("phone")) return "󰏲";
        if (i.includes("computer")) return "󰟀";
        if (i.includes("tablet")) return "󰓶";
        if (i.includes("watch")) return "󰖉";
        return "󰂯";
    }

    function statusLabel(d) {
        if (d.pairing) return "Pareando…";
        if (d.state === BluetoothDeviceState.Connecting) return "Conectando…";
        if (d.state === BluetoothDeviceState.Disconnecting) return "Desconectando…";
        if (d.connected) {
            return d.batteryAvailable ? ("Conectado · 󰁹 " + Math.round(d.battery * 100) + "%") : "Conectado";
        }
        if (d.paired || d.bonded) return "Pareado";
        return "Toque para parear";
    }

    function activate(d) {
        if (d.pairing || d.state === BluetoothDeviceState.Connecting || d.state === BluetoothDeviceState.Disconnecting) return;
        if (d.connected) {
            d.disconnect();
        } else if (d.paired || d.bonded) {
            d.connect();
        } else {
            root.pendingPair = d.address;
            d.pair();
        }
    }

    // --- Bluetooth master switch ---
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 58
        radius: 12
        color: Theme.bgAlt

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            spacing: 12

            Text {
                text: root.powered ? (root.connectedCount > 0 ? "󰂱" : "󰂯") : "󰂲"
                font.family: Theme.fontFamily
                font.pixelSize: 20
                color: root.powered ? Theme.blue : Theme.fgDim
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                    text: "Bluetooth"
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    font.bold: true
                    color: Theme.fg
                }

                Text {
                    Layout.fillWidth: true
                    text: {
                        if (!root.adapter) return "";
                        if (root.blocked) return "Bloqueado pelo rfkill (rfkill unblock bluetooth)";
                        if (!root.powered) return "Desligado";
                        if (root.connectedCount > 0) {
                            return root.connectedCount + (root.connectedCount === 1 ? " dispositivo conectado" : " dispositivos conectados");
                        }
                        return "Visível como " + root.adapter.name;
                    }
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: root.blocked ? Theme.yellow : Theme.fgDim
                    elide: Text.ElideRight
                }
            }

            ToggleSwitch {
                enabled: !root.blocked
                checked: root.powered
                onToggled: (v) => { if (root.adapter) root.adapter.enabled = v; }
            }
        }
    }

    component SectionTitle: RowLayout {
        id: st
        required property string title
        property bool busy: false
        Layout.fillWidth: true
        Layout.topMargin: 4

        Text {
            text: st.title
            font.family: Theme.fontFamily
            font.pixelSize: 11
            font.bold: true
            color: Theme.fgDim
        }

        Item { Layout.fillWidth: true }

        Text {
            visible: st.busy
            text: "󰑐 Procurando…"
            font.family: Theme.fontFamily
            font.pixelSize: 10
            color: Theme.fgDim
        }
    }

    component DeviceRow: Rectangle {
        id: row
        required property var modelData

        readonly property bool busy: modelData.pairing
            || modelData.state === BluetoothDeviceState.Connecting
            || modelData.state === BluetoothDeviceState.Disconnecting

        Layout.fillWidth: true
        implicitHeight: 52
        radius: 12
        color: modelData.connected ? Theme.surface : (rowMouse.containsMouse ? Theme.bgAlt : Theme.bgDark)
        border.color: modelData.connected ? Theme.blue : Theme.border
        border.width: modelData.connected ? 2 : 1
        opacity: busy ? 0.75 : 1.0

        Behavior on color { ColorAnimation { duration: 120 } }

        MouseArea {
            id: rowMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.activate(row.modelData)
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 10
            spacing: 10

            Text {
                text: root.deviceIcon(row.modelData)
                font.family: Theme.fontFamily
                font.pixelSize: 18
                color: row.modelData.connected ? Theme.blue : Theme.fgMuted
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                    Layout.fillWidth: true
                    text: row.modelData.name
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.bold: row.modelData.connected
                    color: Theme.fg
                    elide: Text.ElideRight
                }

                Text {
                    text: root.statusLabel(row.modelData)
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    color: Theme.fgDim
                }
            }

            PillButton {
                visible: (row.modelData.paired || row.modelData.bonded) && !row.busy
                label: "Esquecer"
                tint: Theme.fgMuted
                onClicked: row.modelData.forget()
            }

            PillButton {
                visible: row.modelData.pairing
                label: "Cancelar"
                tint: Theme.red
                onClicked: row.modelData.cancelPair()
            }

            PillButton {
                visible: !row.busy && (row.modelData.paired || row.modelData.bonded)
                label: row.modelData.connected ? "Desconectar" : "Conectar"
                tint: row.modelData.connected ? Theme.red : Theme.blue
                onClicked: root.activate(row.modelData)
            }
        }
    }

    SectionTitle {
        visible: root.powered && root.pairedDevices.length > 0
        title: "Meus dispositivos"
    }

    Repeater {
        model: ScriptModel { values: root.powered ? root.pairedDevices : [] }
        delegate: DeviceRow {}
    }

    SectionTitle {
        visible: root.powered
        title: "Dispositivos próximos"
        busy: root.adapter !== null && root.adapter.discovering
    }

    Text {
        visible: root.powered && root.availableDevices.length === 0
        text: "Nenhum dispositivo novo encontrado. Coloque o aparelho em modo de pareamento."
        font.family: Theme.fontFamily
        font.pixelSize: 11
        color: Theme.fgDim
        wrapMode: Text.WordWrap
        Layout.fillWidth: true
    }

    Repeater {
        model: ScriptModel { values: root.powered ? root.availableDevices : [] }
        delegate: DeviceRow {}
    }
}
