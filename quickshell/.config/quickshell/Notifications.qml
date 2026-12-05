import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Notifications
import Quickshell.Widgets

Scope {
    id: root

    property bool centerOpen: false
    property real centerProgress: 0.0
    property bool dnd: false
    property var targetScreen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    property var activePopups: []

    readonly property int count: server.trackedNotifications.values.length

    signal centerOpened()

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

    function openCenter() {
        targetScreen = resolveFocusedScreen();
        centerOpened();
        centerOpen = true;
        closeAnim.stop();
        openAnim.restart();
        focusTimer.restart();
    }

    function closeCenter() {
        if (!centerOpen) return;
        centerOpen = false;
        openAnim.stop();
        closeAnim.restart();
    }

    function toggleCenter() {
        if (centerOpen) closeCenter();
        else openCenter();
    }

    function toggleDnd() {
        dnd = !dnd;
        if (dnd) activePopups = [];
    }

    function clearAll() {
        const list = server.trackedNotifications.values.slice();
        for (let i = 0; i < list.length; i++) {
            if (list[i]) list[i].dismiss();
        }
        activePopups = [];
    }

    function removePopupById(nid) {
        activePopups = activePopups.filter(p => p.notif && p.notif.id !== nid);
    }

    NotificationServer {
        id: server
        bodySupported: true
        actionsSupported: true
        imageSupported: true
        keepOnReload: false

        onNotification: (notif) => {
            notif.tracked = true;
            if (!root.dnd && !root.centerOpen && Config.showNotifications) {
                root.targetScreen = root.resolveFocusedScreen();
                const isCritical = notif.urgency === NotificationUrgency.Critical;
                const ttl = isCritical ? 0 : (notif.expireTimeout > 0 ? notif.expireTimeout : 5000);
                const entry = {
                    notif: notif,
                    expireAt: ttl > 0 ? (Date.now() + ttl) : 0
                };
                const next = [entry].concat(root.activePopups.filter(p => p.notif && p.notif.id !== notif.id));
                root.activePopups = next.slice(0, 4);
            }
        }
    }

    Timer {
        interval: 500
        running: root.activePopups.length > 0
        repeat: true
        onTriggered: {
            const now = Date.now();
            const remaining = root.activePopups.filter(p => {
                if (!p.notif || !p.notif.tracked) return false;
                if (p.expireAt === 0) return true;
                return p.expireAt > now;
            });
            if (remaining.length !== root.activePopups.length) {
                root.activePopups = remaining;
            }
        }
    }

    NumberAnimation {
        id: openAnim
        target: root
        property: "centerProgress"
        to: 1.0
        duration: 240
        easing.type: Easing.OutExpo
    }

    NumberAnimation {
        id: closeAnim
        target: root
        property: "centerProgress"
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

    // --- 1. FLOATING TOAST POPUPS (Top-Right) ---
    PanelWindow {
        id: toastWindow
        screen: root.targetScreen
        visible: root.activePopups.length > 0 && !root.centerOpen

        WlrLayershell.namespace: "quickshell:notifications"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore

        anchors {
            top: true
            right: true
        }

        margins {
            top: Config.barHeight + (Config.barFloating ? 14 : 8)
            right: 12
        }

        implicitWidth: 360
        implicitHeight: Math.max(10, toastCol.implicitHeight + 4)
        color: "transparent"

        ColumnLayout {
            id: toastCol
            width: parent.width
            spacing: 8

            Repeater {
                model: root.activePopups

                delegate: Rectangle {
                    id: toastCard
                    required property var modelData
                    readonly property var n: modelData.notif
                    readonly property bool isCritical: n && n.urgency === NotificationUrgency.Critical
                    readonly property string iconPath: {
                        if (!n) return "";
                        if (n.image && n.image.length > 0) return n.image;
                        if (n.appIcon && n.appIcon.length > 0) return Quickshell.iconPath(n.appIcon, true);
                        return "";
                    }

                    Layout.fillWidth: true
                    implicitHeight: toastInner.implicitHeight + 20
                    radius: 14
                    color: Theme.bgDrawer
                    border.color: isCritical ? Theme.red : Theme.border
                    border.width: 1
                    clip: true

                    // Left urgency accent stripe
                    Rectangle {
                        anchors {
                            left: parent.left
                            top: parent.top
                            bottom: parent.bottom
                        }
                        width: 4
                        color: toastCard.isCritical ? Theme.red : Theme.blue
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (toastCard.n) root.removePopupById(toastCard.n.id);
                        }
                    }

                    RowLayout {
                        id: toastInner
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: parent.top
                            leftMargin: 14
                            rightMargin: 12
                            topMargin: 10
                        }
                        spacing: 10

                        IconImage {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            Layout.alignment: Qt.AlignTop
                            visible: toastCard.iconPath.length > 0
                            source: toastCard.iconPath
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3

                            RowLayout {
                                Layout.fillWidth: true

                                Text {
                                    text: (toastCard.n && toastCard.n.appName) ? toastCard.n.appName : "Sistema"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: toastCard.isCritical ? Theme.red : Theme.blue
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                                Text {
                                    text: "󰅖"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 12
                                    color: dismissMouse.containsMouse ? Theme.fg : Theme.fgDim

                                    MouseArea {
                                        id: dismissMouse
                                        anchors.fill: parent
                                        anchors.margins: -4
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (toastCard.n) {
                                                root.removePopupById(toastCard.n.id);
                                                toastCard.n.dismiss();
                                            }
                                        }
                                    }
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: toastCard.n ? toastCard.n.summary : ""
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.fg
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                visible: text.length > 0
                                text: toastCard.n ? toastCard.n.body : ""
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                color: Theme.fgMuted
                                wrapMode: Text.Wrap
                                maximumLineCount: 3
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }
        }
    }

    // --- 2. NOTIFICATION CENTER DRAWER (Top-Right) ---
    PanelWindow {
        id: centerOverlay
        screen: root.targetScreen
        visible: root.centerOpen || root.centerProgress > 0.001

        WlrLayershell.namespace: "quickshell:notifications"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.centerOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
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
            color: "#4416161e"
            opacity: root.centerProgress

            MouseArea {
                anchors.fill: parent
                onClicked: root.closeCenter()
            }
        }

        Rectangle {
            id: panel
            width: 390
            height: 520

            anchors {
                top: parent.top
                right: parent.right
                topMargin: Config.barHeight + (Config.barFloating ? 14 : 8)
                rightMargin: 12
            }

            radius: 18
            color: Theme.bgDrawer
            border.color: Theme.border
            border.width: 1
            clip: true

            opacity: Math.min(1.0, root.centerProgress * 1.4)
            scale: 0.95 + 0.05 * root.centerProgress
            transformOrigin: Item.TopRight

            transform: Translate {
                y: (1.0 - root.centerProgress) * -20
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
            }

            Item {
                id: keyHost
                anchors.fill: parent
                focus: true
                Keys.onEscapePressed: root.closeCenter()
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
                        text: root.dnd ? "󰂛" : "󰂚"
                        font.family: Theme.fontFamily
                        font.pixelSize: 17
                        color: root.dnd ? Theme.yellow : Theme.blue
                    }

                    Text {
                        text: "Notificações"
                        font.family: Theme.fontFamily
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.fg
                    }

                    Rectangle {
                        visible: root.count > 0
                        implicitWidth: cntLbl.implicitWidth + 10
                        implicitHeight: 20
                        radius: 10
                        color: Theme.surface

                        Text {
                            id: cntLbl
                            anchors.centerIn: parent
                            text: root.count
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.bold: true
                            color: Theme.blue
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // DND toggle pill
                    Rectangle {
                        implicitWidth: dndRow.implicitWidth + 12
                        implicitHeight: 26
                        radius: 8
                        color: root.dnd ? Theme.surfaceHi : (dndMouse.containsMouse ? Theme.surface : Theme.bgAlt)

                        RowLayout {
                            id: dndRow
                            anchors.centerIn: parent
                            spacing: 4

                            Text {
                                text: "󰂛"
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                color: root.dnd ? Theme.yellow : Theme.fgDim
                            }

                            Text {
                                text: "DND"
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                font.bold: true
                                color: root.dnd ? Theme.yellow : Theme.fgMuted
                            }
                        }

                        MouseArea {
                            id: dndMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.toggleDnd()
                        }
                    }

                    // Clear all button
                    Rectangle {
                        visible: root.count > 0
                        implicitWidth: clearLbl.implicitWidth + 12
                        implicitHeight: 26
                        radius: 8
                        color: clearMouse.containsMouse ? Theme.surfaceHi : Theme.bgAlt

                        Text {
                            id: clearLbl
                            anchors.centerIn: parent
                            text: "Limpar"
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            font.bold: true
                            color: Theme.red
                        }

                        MouseArea {
                            id: clearMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.clearAll()
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.border
                }

                // Notification History List
                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 8
                    boundsBehavior: Flickable.StopAtBounds
                    model: server.trackedNotifications

                    delegate: Rectangle {
                        id: histItem
                        required property var modelData
                        readonly property bool isCritical: modelData && modelData.urgency === NotificationUrgency.Critical

                        width: ListView.view.width
                        height: histCol.implicitHeight + 20
                        radius: 12
                        color: Theme.bgAlt
                        border.color: isCritical ? Theme.red : Theme.border
                        border.width: 1

                        ColumnLayout {
                            id: histCol
                            anchors {
                                left: parent.left
                                right: parent.right
                                top: parent.top
                                margins: 10
                            }
                            spacing: 4

                            RowLayout {
                                Layout.fillWidth: true

                                Text {
                                    text: (histItem.modelData && histItem.modelData.appName) ? histItem.modelData.appName : "Sistema"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: histItem.isCritical ? Theme.red : Theme.blue
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: "󰅖"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 12
                                    color: hCloseMouse.containsMouse ? Theme.fg : Theme.fgDim

                                    MouseArea {
                                        id: hCloseMouse
                                        anchors.fill: parent
                                        anchors.margins: -4
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (histItem.modelData) {
                                                root.removePopupById(histItem.modelData.id);
                                                histItem.modelData.dismiss();
                                            }
                                        }
                                    }
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: histItem.modelData ? histItem.modelData.summary : ""
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.fg
                                wrapMode: Text.Wrap
                            }

                            Text {
                                Layout.fillWidth: true
                                visible: text.length > 0
                                text: histItem.modelData ? histItem.modelData.body : ""
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                color: Theme.fgMuted
                                wrapMode: Text.Wrap
                            }
                        }
                    }

                    ColumnLayout {
                        anchors.centerIn: parent
                        visible: root.count === 0
                        spacing: 6

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: root.dnd ? "󰂛" : "󰂜"
                            font.family: Theme.fontFamily
                            font.pixelSize: 32
                            color: Theme.fgDim
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: root.dnd ? "Modo Não Perturbe ativado" : "Sem notificações"
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            color: Theme.fgDim
                        }
                    }
                }
            }
        }
    }
}
