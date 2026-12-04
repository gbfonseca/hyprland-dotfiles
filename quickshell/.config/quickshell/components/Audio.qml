import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Pipewire
import ".."

Item {
    id: root

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property bool hasAudio: sink !== null && sink.audio !== null
    readonly property bool muted: hasAudio ? sink.audio.muted : false
    readonly property int volumePct: hasAudio ? Math.round(sink.audio.volume * 100) : 0

    PwObjectTracker {
        objects: root.sink ? [root.sink] : []
    }

    implicitWidth: 26
    implicitHeight: col.implicitHeight + 4

    Rectangle {
        anchors.fill: parent
        radius: 8
        color: mouseArea.containsMouse ? Theme.surfaceHi : "transparent"

        Behavior on color {
            ColorAnimation { duration: 120 }
        }
    }

    ColumnLayout {
        id: col
        anchors.centerIn: parent
        spacing: 2

        Text {
            Layout.alignment: Qt.AlignHCenter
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
            Layout.alignment: Qt.AlignHCenter
            font.family: Theme.fontFamily
            font.pixelSize: 9
            font.bold: true
            color: root.muted ? Theme.fgDim : Theme.fgMuted
            text: root.hasAudio ? (root.muted ? "--" : root.volumePct) : "--"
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
