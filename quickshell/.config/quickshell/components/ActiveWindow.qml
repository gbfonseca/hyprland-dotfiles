import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import ".."

Item {
    id: root

    required property var monitor

    readonly property var activeTop: ToplevelManager.activeToplevel
    readonly property bool isFocusedMonitor: monitor ? monitor.focused : true
    readonly property string windowTitle: (isFocusedMonitor && activeTop && activeTop.title)
        ? activeTop.title
        : ""
    readonly property string appId: (isFocusedMonitor && activeTop && activeTop.appId)
        ? activeTop.appId
        : ""
    readonly property bool hasWindow: windowTitle.length > 0 || appId.length > 0

    readonly property string iconSource: {
        if (!appId) return "";
        const entry = DesktopEntries.heuristicLookup(appId);
        if (entry && entry.icon) {
            return Quickshell.iconPath(entry.icon, true);
        }
        return Quickshell.iconPath(appId, true);
    }

    implicitWidth: row.implicitWidth
    implicitHeight: 24

    RowLayout {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: 7

        IconImage {
            Layout.preferredWidth: 16
            Layout.preferredHeight: 16
            visible: root.iconSource.length > 0
            source: root.iconSource
        }

        Text {
            text: root.windowTitle || root.appId
            elide: Text.ElideRight
            Layout.maximumWidth: 260
            font.family: Theme.fontFamily
            font.pixelSize: 12
            font.bold: true
            color: Theme.fg
        }
    }
}
