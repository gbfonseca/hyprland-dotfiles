import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris
import ".."

Rectangle {
    id: root

    property var mediaPlayerController: null
    property bool compact: false

    readonly property var players: Mpris.players ? Mpris.players.values : []
    readonly property var player: {
        for (let i = 0; i < players.length; i++) {
            if (players[i] && players[i].playbackState === MprisPlaybackState.Playing) {
                return players[i];
            }
        }
        return players.length > 0 ? players[0] : null;
    }
    readonly property bool isPlaying: player !== null && player.playbackState === MprisPlaybackState.Playing
    readonly property string label: {
        if (!player || !player.trackTitle) return "No media";
        const artist = player.trackArtist ? (" · " + player.trackArtist) : "";
        return player.trackTitle + artist;
    }

    implicitWidth: Math.min(compact ? 190 : 230, row.implicitWidth + 16)
    implicitHeight: 26
    radius: 8
    color: (mouseArea.containsMouse || (mediaPlayerController && mediaPlayerController.isOpen))
        ? Theme.surfaceHi
        : Theme.bgAlt

    Behavior on color { ColorAnimation { duration: 120 } }

    RowLayout {
        id: row
        anchors {
            verticalCenter: parent.verticalCenter
            left: parent.left
            right: parent.right
            leftMargin: 8
            rightMargin: 8
        }
        spacing: 6

        Text {
            font.family: Theme.fontFamily
            font.pixelSize: 13
            color: root.isPlaying ? Theme.blue : Theme.fgDim
            text: root.player ? (root.isPlaying ? "󰎈" : "󰏤") : "󰝛"
        }

        Text {
            Layout.fillWidth: true
            text: root.label
            elide: Text.ElideRight
            font.family: Theme.fontFamily
            font.pixelSize: 11
            font.bold: root.isPlaying
            color: root.player ? Theme.fg : Theme.fgDim
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

        onClicked: (mouse) => {
            if (mouse.button === Qt.RightButton || mouse.button === Qt.MiddleButton) {
                if (root.player) root.player.togglePlaying();
            } else if (root.mediaPlayerController) {
                root.mediaPlayerController.toggle();
            }
        }

        onWheel: (wheel) => {
            if (!root.player) return;
            if (wheel.angleDelta.y > 0) root.player.previous();
            else if (wheel.angleDelta.y < 0) root.player.next();
        }
    }
}
