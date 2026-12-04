import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Pipewire
import ".."

Rectangle {
    id: root

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property bool hasAudio: sink !== null && sink.audio !== null
    readonly property bool muted: hasAudio ? sink.audio.muted : false
    readonly property int volumePct: hasAudio ? Math.round(sink.audio.volume * 100) : 0

    PwObjectTracker {
        objects: root.sink ? [root.sink] : []
    }

    implicitWidth: contentRow.implicitWidth + 16
    implicitHeight: 24
    radius: Theme.pillRadius
    color: mouseArea.containsMouse ? Theme.border : Theme.surface

    Behavior on color {
        ColorAnimation { duration: 120 }
    }

    RowLayout {
        id: contentRow
        anchors.centerIn: parent
        spacing: 6

        Text {
            font.family: Theme.fontFamily
            font.pixelSize: Theme.iconSize
            color: root.muted ? Theme.red : Theme.blue
            text: {
                if (root.muted || root.volumePct === 0) return "󰝟";
                if (root.volumePct < 35) return "󰕿";
                if (root.volumePct < 70) return "󰖀";
                return "󰕾";
            }
        }

        Text {
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 1
            color: root.muted ? Theme.fgDim : Theme.fg
            text: root.hasAudio ? (root.muted ? "Mute" : root.volumePct + "%") : "--"
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor

        onClicked: {
            if (root.hasAudio) {
                root.sink.audio.muted = !root.sink.audio.muted;
            }
        }

        onWheel: (wheel) => {
            if (!root.hasAudio) return;
            const delta = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
            const next = Math.max(0.0, Math.min(1.5, root.sink.audio.volume + delta));
            root.sink.audio.volume = next;
            if (root.sink.audio.muted && next > 0) {
                root.sink.audio.muted = false;
            }
        }
    }
}
