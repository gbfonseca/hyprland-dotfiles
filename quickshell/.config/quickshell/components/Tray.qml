import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray
import ".."

Rectangle {
    id: root

    required property var parentWindow

    visible: SystemTray.items.values.length > 0
    implicitWidth: Theme.innerWidth
    implicitHeight: trayCol.implicitHeight + 12
    radius: Theme.pillRadius
    color: Theme.bgAlt

    ColumnLayout {
        id: trayCol
        anchors.centerIn: parent
        spacing: 8

        Repeater {
            model: SystemTray.items

            delegate: Item {
                id: trayItem
                required property SystemTrayItem modelData

                Layout.alignment: Qt.AlignHCenter
                implicitWidth: 20
                implicitHeight: 20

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
                            const pos = trayItem.mapToItem(null, 0, 0);
                            trayMenu.menu = trayItem.modelData.menu;
                            trayMenu.anchor.window = root.parentWindow;
                            trayMenu.anchor.rect.x = root.parentWindow.width + 6;
                            trayMenu.anchor.rect.y = pos.y;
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
