import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Notifications
import Quickshell.Widgets

Scope {
    id: root

    property bool suppressPopups: false
    property bool dnd: false
    property var targetScreen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    property var activePopups: []

    readonly property alias notificationsModel: server.trackedNotifications
    readonly property int count: server.trackedNotifications.values.length

    // Notifications grouped per app, newest group first; each group's
    // `notifs` is ordered newest first.
    readonly property var groups: {
        const list = server.trackedNotifications.values;
        const map = {};
        const order = [];
        for (let i = list.length - 1; i >= 0; i--) {
            const n = list[i];
            if (!n) continue;
            const name = (n.appName && n.appName.length > 0) ? n.appName : "Sistema";
            const key = ((n.desktopEntry && n.desktopEntry.length > 0) ? n.desktopEntry : name).toLowerCase();
            if (!map[key]) {
                map[key] = { key: key, appName: name, appIcon: n.appIcon || "", notifs: [] };
                order.push(key);
            }
            map[key].notifs.push(n);
        }
        return order.map(k => map[k]);
    }

    function dismissNotification(n) {
        if (!n) return;
        removePopupById(n.id);
        n.dismiss();
    }

    function dismissGroup(key) {
        const g = groups.find(x => x.key === key);
        if (!g) return;
        const list = g.notifs.slice();
        for (let i = 0; i < list.length; i++) dismissNotification(list[i]);
    }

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
            if (!root.dnd && !root.suppressPopups && Config.showNotifications) {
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

    // Floating Toast Popups (Top-Right)
    PanelWindow {
        id: toastWindow
        screen: root.targetScreen
        visible: root.activePopups.length > 0 && !root.suppressPopups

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

                    // Inset rounded urgency accent pill (stays cleanly inside rounded corners)
                    Rectangle {
                        anchors {
                            left: parent.left
                            leftMargin: 6
                            top: parent.top
                            bottom: parent.bottom
                            topMargin: 10
                            bottomMargin: 10
                        }
                        width: 3
                        radius: 2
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
                            leftMargin: 16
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
}
