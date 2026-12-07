import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Networking
import ".."

ColumnLayout {
    id: root

    property bool active: false

    Layout.fillWidth: true
    spacing: 8

    readonly property var wifiDevice: {
        const all = Networking.devices.values;
        for (let i = 0; i < all.length; i++) {
            if (all[i].type === DeviceType.Wifi) return all[i];
        }
        return null;
    }

    readonly property var wiredDevice: {
        const all = Networking.devices.values;
        for (let i = 0; i < all.length; i++) {
            if (all[i].type === DeviceType.Wired) return all[i];
        }
        return null;
    }

    readonly property var networks: {
        if (!wifiDevice) return [];
        const list = wifiDevice.networks.values.filter(n => n.name && n.name.length > 0);
        return list.sort((a, b) => {
            if (a.connected !== b.connected) return a.connected ? -1 : 1;
            if (a.known !== b.known) return a.known ? -1 : 1;
            return signalLevel(b.signalStrength) - signalLevel(a.signalStrength)
                || a.name.localeCompare(b.name);
        });
    }

    readonly property var connectedNetwork: networks.length > 0 && networks[0].connected ? networks[0] : null

    property string passwordFor: ""
    property string errorFor: ""
    property string errorText: ""

    // NM escaneia só enquanto a aba está visível, para não gastar bateria em segundo plano.
    Binding {
        target: root.wifiDevice
        property: "scannerEnabled"
        value: root.active && Networking.wifiEnabled
        when: root.wifiDevice !== null
    }

    onActiveChanged: {
        if (!active) {
            passwordFor = "";
            errorFor = "";
        }
    }

    function normStrength(s) {
        return s > 1 ? s / 100 : s;
    }

    function signalLevel(s) {
        return Math.min(4, Math.floor(normStrength(s) * 5));
    }

    function signalIcon(s) {
        return ["󰤯", "󰤟", "󰤢", "󰤥", "󰤨"][signalLevel(s)];
    }

    function isSecured(n) {
        return n.security !== WifiSecurityType.Open && n.security !== WifiSecurityType.Owe;
    }

    function securityLabel(n) {
        switch (n.security) {
        case WifiSecurityType.Open: return "Aberta";
        case WifiSecurityType.Owe: return "Aberta (OWE)";
        case WifiSecurityType.Sae:
        case WifiSecurityType.Wpa3SuiteB192: return "WPA3";
        case WifiSecurityType.Wpa2Psk: return "WPA2";
        case WifiSecurityType.WpaPsk: return "WPA";
        case WifiSecurityType.Wpa2Eap:
        case WifiSecurityType.WpaEap: return "Enterprise";
        case WifiSecurityType.StaticWep:
        case WifiSecurityType.DynamicWep: return "WEP";
        default: return "Protegida";
        }
    }

    function isEnterprise(n) {
        return n.security === WifiSecurityType.Wpa2Eap
            || n.security === WifiSecurityType.WpaEap
            || n.security === WifiSecurityType.Leap;
    }

    function statusLabel(n) {
        if (n.state === ConnectionState.Connecting) return "Conectando…";
        if (n.state === ConnectionState.Disconnecting) return "Desconectando…";
        if (n.connected) return "Conectada";
        if (errorFor === n.name) return errorText;
        if (n.known) return "Salva · " + securityLabel(n);
        return securityLabel(n);
    }

    function activate(n) {
        errorFor = "";
        if (n.connected || n.stateChanging) return;
        if (n.known || !isSecured(n)) {
            passwordFor = "";
            n.connect();
        } else if (isEnterprise(n)) {
            errorFor = n.name;
            errorText = "Enterprise: configure pelo nm-connection-editor";
        } else {
            passwordFor = (passwordFor === n.name) ? "" : n.name;
        }
    }

    function submitPassword(n, psk) {
        if (psk.length === 0) return;
        errorFor = "";
        passwordFor = "";
        n.connectWithPsk(psk);
    }

    function failText(reason) {
        switch (reason) {
        case ConnectionFailReason.NoSecrets:
        case ConnectionFailReason.WifiAuthTimeout: return "Senha incorreta";
        case ConnectionFailReason.WifiNetworkLost: return "Rede fora de alcance";
        default: return "Falha ao conectar";
        }
    }

    // --- Wi-Fi master switch ---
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
                text: !Networking.wifiEnabled ? "󰤭" : (root.connectedNetwork ? root.signalIcon(root.connectedNetwork.signalStrength) : "󰤯")
                font.family: Theme.fontFamily
                font.pixelSize: 20
                color: Networking.wifiEnabled ? Theme.blue : Theme.fgDim
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                    text: "Wi-Fi"
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    font.bold: true
                    color: Theme.fg
                }

                Text {
                    Layout.fillWidth: true
                    text: {
                        if (!Networking.wifiHardwareEnabled) return "Bloqueado pelo botão/chave de hardware";
                        if (!Networking.wifiEnabled) return "Desligado";
                        if (root.connectedNetwork) return "Conectado a " + root.connectedNetwork.name;
                        return "Não conectado";
                    }
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.fgDim
                    elide: Text.ElideRight
                }
            }

            ToggleSwitch {
                enabled: Networking.wifiHardwareEnabled
                checked: Networking.wifiEnabled
                onToggled: (v) => Networking.wifiEnabled = v
            }
        }
    }

    // --- Wired status (only when the machine has an ethernet port) ---
    Rectangle {
        visible: root.wiredDevice !== null
        Layout.fillWidth: true
        implicitHeight: 42
        radius: 12
        color: Theme.bgDark
        border.color: root.wiredDevice && root.wiredDevice.connected ? Theme.cyan : Theme.border
        border.width: 1

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            spacing: 12

            Text {
                text: "󰈀"
                font.family: Theme.fontFamily
                font.pixelSize: 16
                color: root.wiredDevice && root.wiredDevice.connected ? Theme.cyan : Theme.fgDim
            }

            Text {
                Layout.fillWidth: true
                text: "Ethernet"
                font.family: Theme.fontFamily
                font.pixelSize: 12
                color: Theme.fg
            }

            Text {
                text: {
                    const d = root.wiredDevice;
                    if (!d) return "";
                    if (d.connected) return d.linkSpeed > 0 ? ("Conectado · " + d.linkSpeed + " Mb/s") : "Conectado";
                    return d.hasLink ? "Cabo conectado" : "Sem cabo";
                }
                font.family: Theme.fontFamily
                font.pixelSize: 11
                color: Theme.fgDim
            }
        }
    }

    RowLayout {
        visible: Networking.wifiEnabled
        Layout.fillWidth: true
        Layout.topMargin: 4

        Text {
            text: "Redes disponíveis"
            font.family: Theme.fontFamily
            font.pixelSize: 11
            font.bold: true
            color: Theme.fgDim
        }

        Item { Layout.fillWidth: true }

        Text {
            visible: root.wifiDevice !== null && root.wifiDevice.scannerEnabled
            text: "󰑐 Procurando…"
            font.family: Theme.fontFamily
            font.pixelSize: 10
            color: Theme.fgDim
        }
    }

    Text {
        visible: Networking.wifiEnabled && root.networks.length === 0
        text: "Nenhuma rede encontrada ainda"
        font.family: Theme.fontFamily
        font.pixelSize: 11
        color: Theme.fgDim
    }

    Repeater {
        model: ScriptModel { values: Networking.wifiEnabled ? root.networks : [] }

        delegate: Rectangle {
            id: netRow
            required property var modelData

            readonly property bool askingPassword: root.passwordFor === modelData.name
            readonly property bool hasError: root.errorFor === modelData.name

            Layout.fillWidth: true
            implicitHeight: netCol.implicitHeight + 16
            radius: 12
            color: modelData.connected ? Theme.surface : (netMouse.containsMouse ? Theme.bgAlt : Theme.bgDark)
            border.color: modelData.connected ? Theme.blue : (hasError ? Theme.red : Theme.border)
            border.width: modelData.connected ? 2 : 1

            Behavior on color { ColorAnimation { duration: 120 } }

            Connections {
                target: netRow.modelData
                function onConnectionFailed(reason) {
                    root.errorFor = netRow.modelData.name;
                    root.errorText = root.failText(reason);
                    if (reason === ConnectionFailReason.NoSecrets && !root.isEnterprise(netRow.modelData)) {
                        root.passwordFor = netRow.modelData.name;
                    }
                }
            }

            MouseArea {
                id: netMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.activate(netRow.modelData)
            }

            ColumnLayout {
                id: netCol
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    margins: 8
                    leftMargin: 12
                    rightMargin: 10
                }
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        text: root.signalIcon(netRow.modelData.signalStrength)
                        font.family: Theme.fontFamily
                        font.pixelSize: 17
                        color: netRow.modelData.connected ? Theme.blue : Theme.fgMuted
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                Layout.maximumWidth: 300
                                text: netRow.modelData.name
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                font.bold: netRow.modelData.connected
                                color: Theme.fg
                                elide: Text.ElideRight
                            }

                            Text {
                                visible: root.isSecured(netRow.modelData)
                                text: "󰌾"
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                color: Theme.fgDim
                            }

                            Item { Layout.fillWidth: true }
                        }

                        Text {
                            text: root.statusLabel(netRow.modelData)
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            color: netRow.hasError && !netRow.modelData.connected ? Theme.red : Theme.fgDim
                        }
                    }

                    PillButton {
                        visible: netRow.modelData.known && !netRow.modelData.stateChanging
                        label: "Esquecer"
                        tint: Theme.fgMuted
                        onClicked: {
                            root.errorFor = "";
                            netRow.modelData.forget();
                        }
                    }

                    PillButton {
                        visible: netRow.modelData.connected
                        label: "Desconectar"
                        tint: Theme.red
                        onClicked: netRow.modelData.disconnect()
                    }
                }

                RowLayout {
                    visible: netRow.askingPassword
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 32
                        radius: 9
                        color: Theme.bgDark
                        border.color: pskInput.activeFocus ? Theme.blue : Theme.border
                        border.width: 1

                        TextInput {
                            id: pskInput
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            verticalAlignment: TextInput.AlignVCenter
                            echoMode: showPsk.checked ? TextInput.Normal : TextInput.Password
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            color: Theme.fg
                            selectionColor: Theme.blue
                            clip: true

                            Text {
                                visible: pskInput.text.length === 0
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Senha da rede"
                                font: pskInput.font
                                color: Theme.fgDim
                            }

                            Keys.onReturnPressed: root.submitPassword(netRow.modelData, text)
                            Keys.onEnterPressed: root.submitPassword(netRow.modelData, text)
                            Keys.onEscapePressed: root.passwordFor = ""
                        }
                    }

                    Text {
                        id: showPsk
                        property bool checked: false
                        text: checked ? "󰈉" : "󰈈"
                        font.family: Theme.fontFamily
                        font.pixelSize: 15
                        color: Theme.fgMuted

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -4
                            cursorShape: Qt.PointingHandCursor
                            onClicked: showPsk.checked = !showPsk.checked
                        }
                    }

                    PillButton {
                        label: "Conectar"
                        tint: Theme.blue
                        filled: true
                        onClicked: root.submitPassword(netRow.modelData, pskInput.text)
                    }
                }
            }

            onAskingPasswordChanged: {
                pskInput.text = "";
                if (askingPassword) pskInput.forceActiveFocus();
            }
        }
    }
}
