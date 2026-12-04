import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray
import ".."

Rectangle {
    id: root

    required property var parentWindow
    property bool enabledByConfig: true

    visible: enabledByConfig && SystemTray.items.values.length > 0
    implicitWidth: trayRow.implicitWidth + 12
    implicitHeight: 26
    radius: 8
    color: Theme.bgAlt

    RowLayout {
        id: trayRow
        anchors.centerIn: parent
        spacing: 6

        Repeater {
            model: SystemTray.items

            delegate: Item {
                id: trayItem
                required property SystemTrayItem modelData

                implicitWidth: 18
                implicitHeight: 18

                Image {
                    anchors.centerIn: parent
                    width: 16
                    height: 16
                    source: trayItem.modelData.icon
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor

                    onClicked: (mouse) => {
                        const openMenu = () => {
                            if (!trayItem.modelData.hasMenu) return;
                            const pos = trayItem.mapToItem(null, 0, trayItem.height);
                            trayMenu.menu = trayItem.modelData.menu;
                            trayMenu.anchor.window = root.parentWindow;
                            trayMenu.anchor.rect.x = pos.x;
                            trayMenu.anchor.rect.y = root.parentWindow.height + 6;
                            trayMenu.open();
                        };

                        if (mouse.button === Qt.RightButton) {
                            openMenu();
                        } else if (trayItem.modelData.onlyMenu) {
                            openMenu();
                        } else {
                            trayItem.modelData.activate();
                        }
                    }
                }
            }
        }
    }

    QsMenuAnchor {
        id: trayMenu
        onClosed: menu = null
    }
}
