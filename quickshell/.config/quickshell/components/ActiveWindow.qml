import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import ".."

Item {
    id: root

    required property var monitor
    property bool twoLine: false
    property int maxTitleWidth: 260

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
    implicitHeight: twoLine ? 30 : 24

    RowLayout {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: 7

        IconImage {
            Layout.preferredWidth: root.twoLine ? 18 : 16
            Layout.preferredHeight: root.twoLine ? 18 : 16
            visible: root.iconSource.length > 0
            source: root.iconSource
        }

        // Single-line mode (floating bar)
        Text {
            visible: !root.twoLine
            text: root.windowTitle || root.appId
            elide: Text.ElideRight
            Layout.maximumWidth: root.maxTitleWidth
            font.family: Theme.fontFamily
            font.pixelSize: 12
            font.bold: true
            color: Theme.fg
        }

        // Two-line mode (end-4 unified orange bar style: appId top, title bottom)
        ColumnLayout {
            visible: root.twoLine
            spacing: -1

            Text {
                text: root.appId || "Desktop"
                elide: Text.ElideRight
                Layout.maximumWidth: root.maxTitleWidth
                font.family: Theme.fontFamily
                font.pixelSize: 9
                color: Theme.fgDim
            }

            Text {
                text: root.windowTitle || root.appId
                elide: Text.ElideRight
                Layout.maximumWidth: root.maxTitleWidth
                font.family: Theme.fontFamily
                font.pixelSize: 11
                font.bold: true
                color: Theme.fg
            }
        }
    }
}
