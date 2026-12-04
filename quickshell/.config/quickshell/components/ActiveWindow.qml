import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import ".."

Rectangle {
    id: root

    required property var monitor

    readonly property var activeTop: ToplevelManager.activeToplevel
    readonly property bool isFocusedMonitor: monitor ? monitor.focused : true
    readonly property string appId: (isFocusedMonitor && activeTop && activeTop.appId)
        ? activeTop.appId
        : ""
    readonly property string iconSource: {
        if (!appId) return "";
        const entry = DesktopEntries.heuristicLookup(appId);
        if (entry && entry.icon) {
            return Quickshell.iconPath(entry.icon, true);
        }
        return Quickshell.iconPath(appId, true);
    }

    visible: appId.length > 0
    implicitWidth: Theme.innerWidth
    implicitHeight: Theme.innerWidth
    radius: Theme.pillRadius
    color: Theme.bgAlt

    IconImage {
        anchors.centerIn: parent
        width: 20
        height: 20
        visible: root.iconSource.length > 0
        source: root.iconSource
    }

    Text {
        anchors.centerIn: parent
        visible: root.iconSource.length === 0
        text: "󰖯"
        font.family: Theme.fontFamily
        font.pixelSize: 15
        color: Theme.purple
    }
}
