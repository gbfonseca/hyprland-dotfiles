import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Pipewire
import ".."

Rectangle {
    id: root

    property var settingsController: null

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property bool hasAudio: sink !== null && sink.audio !== null
    readonly property bool muted: hasAudio ? sink.audio.muted : false
    readonly property int volumePct: hasAudio ? Math.round(sink.audio.volume * 100) : 0

    PwObjectTracker {
        objects: root.sink ? [root.sink] : []
    }

    implicitWidth: contentRow.implicitWidth + 14
    implicitHeight: 26
    radius: 8
    color: mouseArea.containsMouse ? Theme.surfaceHi : Theme.bgAlt

    Behavior on color { ColorAnimation { duration: 120 } }

    RowLayout {
        id: contentRow
        anchors.centerIn: parent
        spacing: 5

        Text {
            font.family: Theme.fontFamily
            font.pixelSize: 14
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
            font.pixelSize: 11
            font.bold: true
            color: root.muted ? Theme.fgDim : Theme.fg
            text: root.hasAudio ? (root.muted ? "Mute" : root.volumePct + "%") : "--"
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton

        onClicked: (mouse) => {
            if (mouse.button === Qt.RightButton) {
                if (root.settingsController) root.settingsController.open("audio");
            } else if (root.hasAudio) {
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
