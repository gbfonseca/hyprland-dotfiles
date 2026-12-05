import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

// Hardware media keys (XF86AudioPlay/Next/Prev/Stop) -> MPRIS.
// Self-contained on purpose: does not depend on MediaPlayer.qml internals.
// Usage: quickshell ipc call mediakeys <playPause|next|previous|stop>
Scope {
    id: root

    readonly property var players: Mpris.players ? Mpris.players.values : []
    readonly property var player: {
        if (players.length === 0) return null;
        for (let i = 0; i < players.length; i++) {
            if (players[i] && players[i].playbackState === MprisPlaybackState.Playing)
                return players[i];
        }
        return players[0];
    }

    IpcHandler {
        target: "mediakeys"
        function playPause(): void { if (root.player && root.player.canTogglePlaying) root.player.togglePlaying(); }
        function next(): void { if (root.player && root.player.canGoNext) root.player.next(); }
        function previous(): void { if (root.player && root.player.canGoPrevious) root.player.previous(); }
        function stop(): void {
            if (!root.player) return;
            if (root.player.canPause) root.player.pause();
            else if (root.player.isPlaying) root.player.togglePlaying();
        }
    }
}
