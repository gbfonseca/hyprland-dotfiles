import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Widgets
import "../.."

// One card per app. With several notifications it shows the newest one plus a
// "stack" hint; expanding reveals the rest below with a height animation.
Item {
    id: root

    required property var group          // { key, appName, appIcon, notifs[] }
    property bool expanded: false
    property var controller: null

    signal toggleRequested()

    readonly property var notifs: group ? group.notifs : []
    readonly property int count: notifs.length
    readonly property bool stacked: count > 1
    readonly property bool anyCritical: notifs.some(n => n && n.urgency === NotificationUrgency.Critical)
    readonly property string appIconPath: {
        if (group && group.appIcon && group.appIcon.length > 0) return Quickshell.iconPath(group.appIcon, true);
        const first = notifs.length > 0 ? notifs[0] : null;
        if (first && first.image && first.image.length > 0) return first.image;
        return "";
    }

    // Room for the stacked "cards behind" peeking under the main card
    property int stackPeek: (stacked && !expanded) ? (count > 2 ? 8 : 4) : 0

    implicitHeight: card.height + stackPeek
    Behavior on stackPeek { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

    // Stack hints (drawn behind the main card)
    Rectangle {
        visible: root.count > 2
        opacity: root.expanded ? 0 : 0.45
        x: 16; width: parent.width - 32
        y: card.height - 12 + 8
        height: 12
        radius: 10
        color: Theme.bgAlt
        border.color: Theme.border
        border.width: 1
        Behavior on opacity { NumberAnimation { duration: 150 } }
    }
    Rectangle {
        visible: root.stacked
        opacity: root.expanded ? 0 : 0.75
        x: 8; width: parent.width - 16
        y: card.height - 12 + 4
        height: 12
        radius: 11
        color: Theme.bgAlt
        border.color: Theme.border
        border.width: 1
        Behavior on opacity { NumberAnimation { duration: 150 } }
    }

    Rectangle {
        id: card
        width: parent.width
        height: content.implicitHeight + 18
        radius: 12
        color: Theme.bgAlt
        border.color: root.anyCritical ? Theme.red : Theme.border
        border.width: 1
        clip: true

        ColumnLayout {
            id: content
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: 9
            }
            spacing: 6

            // --- Header: app icon, name, count badge, chevron, dismiss all ---
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                IconImage {
                    Layout.preferredWidth: 18
                    Layout.preferredHeight: 18
                    visible: root.appIconPath.length > 0
                    source: root.appIconPath
                }

                Text {
                    text: root.group ? root.group.appName : ""
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    font.bold: true
                    color: root.anyCritical ? Theme.red : Theme.blue
                    elide: Text.ElideRight
                    Layout.fillWidth: !root.stacked
                }

                Rectangle {
                    visible: root.stacked
                    implicitWidth: countText.implicitWidth + 10
                    implicitHeight: 16
                    radius: 8
                    color: Theme.surface

                    Text {
                        id: countText
                        anchors.centerIn: parent
                        text: root.count
                        font.family: Theme.fontFamily
                        font.pixelSize: 9
                        font.bold: true
                        color: Theme.fg
                    }
                }

                Item { Layout.fillWidth: root.stacked; visible: root.stacked }

                Text {
                    visible: root.stacked
                    text: "󰅀"
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    color: headerMouse.containsMouse ? Theme.fg : Theme.fgMuted
                    rotation: root.expanded ? 180 : 0
                    Behavior on rotation { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                }

                Text {
                    text: "󰅖"
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    color: dismissAllMouse.containsMouse ? Theme.red : Theme.fgDim

                    MouseArea {
                        id: dismissAllMouse
                        anchors.fill: parent
                        anchors.margins: -4
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (root.controller && root.group) root.controller.dismissGroup(root.group.key)
                    }
                }
            }

            // --- Newest notification (always visible) ---
            NotifEntry {
                Layout.fillWidth: true
                notif: root.count > 0 ? root.notifs[0] : null
                showDismiss: root.stacked
            }

            // --- Collapsed hint ---
            Text {
                visible: root.stacked && !root.expanded
                text: "+" + (root.count - 1) + (root.count - 1 === 1 ? " notificação" : " notificações")
                font.family: Theme.fontFamily
                font.pixelSize: 9
                color: Theme.fgDim
            }

            // --- Older notifications (revealed when expanded) ---
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: root.expanded ? olderCol.implicitHeight : 0
                visible: Layout.preferredHeight > 0
                clip: true
                opacity: root.expanded ? 1 : 0

                Behavior on Layout.preferredHeight { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: 180 } }

                ColumnLayout {
                    id: olderCol
                    width: parent.width
                    spacing: 6

                    Repeater {
                        model: root.stacked ? root.notifs.slice(1) : []

                        delegate: ColumnLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: 6

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 1
                                color: Theme.border
                            }

                            NotifEntry {
                                Layout.fillWidth: true
                                notif: modelData
                                showDismiss: true
                            }
                        }
                    }
                }
            }
        }

        // Header/collapsed-card click toggles expansion (declared before the
        // close buttons' MouseAreas in z-order, so those still win).
        MouseArea {
            id: headerMouse
            z: -1
            anchors.fill: parent
            enabled: root.stacked
            hoverEnabled: true
            cursorShape: root.stacked ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: root.toggleRequested()
        }
    }

    // A single notification's summary/body (+ optional own dismiss button)
    component NotifEntry: RowLayout {
        id: entry
        property var notif: null
        property bool showDismiss: false
        readonly property bool critical: notif && notif.urgency === NotificationUrgency.Critical
        spacing: 8

        Image {
            Layout.preferredWidth: 26
            Layout.preferredHeight: 26
            Layout.alignment: Qt.AlignTop
            // Skip themed-icon images: the group header already shows the app icon
            readonly property string img: (entry.notif && entry.notif.image) ? entry.notif.image : ""
            visible: img.length > 0 && !img.startsWith("image://icon/")
            source: visible ? img : ""
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: 52
            sourceSize.height: 52
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            Text {
                Layout.fillWidth: true
                text: entry.notif ? entry.notif.summary : ""
                font.family: Theme.fontFamily
                font.pixelSize: 11
                font.bold: true
                color: entry.critical ? Theme.red : Theme.fg
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                visible: text.length > 0
                text: entry.notif ? entry.notif.body : ""
                font.family: Theme.fontFamily
                font.pixelSize: 10
                color: Theme.fgMuted
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }
        }

        Text {
            visible: entry.showDismiss
            Layout.alignment: Qt.AlignTop
            text: "󰅖"
            font.family: Theme.fontFamily
            font.pixelSize: 10
            color: entryDismiss.containsMouse ? Theme.fg : Theme.fgDim

            MouseArea {
                id: entryDismiss
                anchors.fill: parent
                anchors.margins: -4
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: if (root.controller) root.controller.dismissNotification(entry.notif)
            }
        }
    }
}
