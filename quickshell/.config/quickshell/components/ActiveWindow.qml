import QtQuick
import Quickshell.Wayland
import ".."

Item {
    id: root

    required property var monitor

    readonly property var activeTop: ToplevelManager.activeToplevel
    readonly property bool isFocusedMonitor: monitor ? monitor.focused : true
    readonly property string windowTitle: (isFocusedMonitor && activeTop && activeTop.title)
        ? activeTop.title
        : ""
    readonly property bool hasTitle: windowTitle.length > 0

    visible: hasTitle
    implicitWidth: Math.min(titleText.implicitWidth, 320)
    implicitHeight: titleText.implicitHeight

    Text {
        id: titleText
        anchors.verticalCenter: parent.verticalCenter
        width: parent.implicitWidth
        text: root.windowTitle
        elide: Text.ElideRight
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize - 1
        color: Theme.fgMuted
    }
}
