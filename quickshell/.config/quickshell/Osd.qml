import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Pipewire

Scope {
    id: root

    property bool armed: false
    property bool showing: false
    property real progress: 0.0
    property var targetScreen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property bool hasAudio: sink !== null && sink.audio !== null
    readonly property bool muted: hasAudio ? sink.audio.muted : false
    readonly property real volume: hasAudio ? sink.audio.volume : 0
    readonly property int volumePct: Math.round(volume * 100)

    PwObjectTracker {
        objects: root.sink ? [root.sink] : []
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

    function trigger() {
        if (!armed || !Config.showOsd) return;
        targetScreen = resolveFocusedScreen();
        showing = true;
        hideAnim.stop();
        showAnim.restart();
        hideTimer.restart();
    }

    onVolumeChanged: trigger()
    onMutedChanged: trigger()

    Timer {
        interval: 600
        running: true
        repeat: false
        onTriggered: root.armed = true
    }

    Timer {
        id: hideTimer
        interval: 1600
        repeat: false
        onTriggered: {
            root.showing = false;
            showAnim.stop();
            hideAnim.restart();
        }
    }

    NumberAnimation {
        id: showAnim
        target: root
        property: "progress"
        to: 1.0
        duration: 200
        easing.type: Easing.OutExpo
    }

    NumberAnimation {
        id: hideAnim
        target: root
        property: "progress"
        to: 0.0
        duration: 180
        easing.type: Easing.InCubic
    }

    PanelWindow {
        id: osdWin
        screen: root.targetScreen
        visible: root.showing || root.progress > 0.001

        WlrLayershell.namespace: "quickshell:osd"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore

        anchors {
            bottom: true
        }

        margins {
            bottom: 36
        }

        implicitWidth: 260
        implicitHeight: 54
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            radius: 27
            color: Theme.bgDrawer
            border.color: root.muted ? Theme.red : Theme.border
            border.width: 1

            opacity: Math.min(1.0, root.progress * 1.35)
            scale: 0.92 + 0.08 * root.progress

            transform: Translate {
                y: (1.0 - root.progress) * 24
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 18
                anchors.rightMargin: 18
                spacing: 12

                Text {
                    font.family: Theme.fontFamily
                    font.pixelSize: 18
                    color: root.muted ? Theme.red : Theme.blue
                    text: {
                        if (root.muted || root.volumePct === 0) return "󰝟";
                        if (root.volumePct < 35) return "󰕿";
                        if (root.volumePct < 70) return "󰖀";
                        return "󰕾";
                    }
                }

                // Animated progress bar
                Rectangle {
                    Layout.fillWidth: true
                    height: 7
                    radius: 4
                    color: Theme.surface
                    clip: true

                    Rectangle {
                        readonly property real frac: root.muted ? 0 : Math.max(0, Math.min(1, root.volumePct / 100.0))
                        width: parent.width * frac
                        height: parent.height
                        radius: 4
                        color: root.volumePct > 100 ? Theme.yellow : Theme.blue

                        Behavior on width {
                            NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
                        }
                    }
                }

                Text {
                    Layout.preferredWidth: 40
                    horizontalAlignment: Text.AlignRight
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.bold: true
                    color: root.muted ? Theme.red : Theme.fg
                    text: root.muted ? "Mute" : root.volumePct + "%"
                }
            }
        }
    }
}
