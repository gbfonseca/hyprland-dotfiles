import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import Quickshell.Io

Scope {
    id: root

    property bool isOpen: false
    property real openProgress: 0.0
    property bool showLyrics: true
    property int selectedPlayerIndex: 0
    property var targetScreen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null

    property string loadedTrackKey: ""
    property bool loadingLyrics: false
    property bool lyricsSynced: false
    property real lyricsDuration: 0.0
    property var lyricsLines: []

    // Timing state (supports real MPRIS position + local clock fallback for Firefox)
    property real currentPosSec: 0.0
    property real totalLenSec: 0.0
    property real lastMprisPos: -1.0
    property real lyricOffsetSec: 0.0
    property bool usingLocalClock: false

    signal opened()

    readonly property string lyricsScript: Quickshell.env("HOME") + "/.config/quickshell/scripts/fetch-lyrics.py"
    readonly property var players: Mpris.players ? Mpris.players.values : []
    readonly property var player: {
        if (players.length === 0) return null;
        if (selectedPlayerIndex >= 0 && selectedPlayerIndex < players.length && players[selectedPlayerIndex]) {
            return players[selectedPlayerIndex];
        }
        for (let i = 0; i < players.length; i++) {
            if (players[i] && players[i].playbackState === MprisPlaybackState.Playing) {
                return players[i];
            }
        }
        return players[0];
    }
    readonly property bool isPlaying: player !== null && player.playbackState === MprisPlaybackState.Playing
    readonly property string trackTitle: player && player.trackTitle ? player.trackTitle : ""
    readonly property string trackArtist: player && player.trackArtist ? player.trackArtist : ""
    readonly property string trackKey: trackTitle + "::" + trackArtist

    readonly property int activeLyricIndex: {
        if (!lyricsSynced || lyricsLines.length === 0) return -1;
        let idx = -1;
        const pos = currentPosSec + lyricOffsetSec + 0.25;
        for (let i = 0; i < lyricsLines.length; i++) {
            if (lyricsLines[i].t <= pos) idx = i;
            else break;
        }
        return idx;
    }

    function normalizeSeconds(val) {
        if (!val || isNaN(val) || val < 0) return 0;
        return val > 100000 ? (val / 1000000.0) : val;
    }

    function formatTime(secs) {
        const s = Math.max(0, Math.floor(secs || 0));
        const m = Math.floor(s / 60);
        const r = s % 60;
        return m + ":" + (r < 10 ? "0" : "") + r;
    }

    function syncPosition(dtSec) {
        if (!player) {
            currentPosSec = 0;
            totalLenSec = 0;
            usingLocalClock = false;
            return;
        }

        const rawLen = normalizeSeconds(player.length);
        totalLenSec = rawLen > 0 ? rawLen : lyricsDuration;

        const mprisPos = normalizeSeconds(player.position);
        const hasRealMprisPos = (rawLen > 0) || (mprisPos > 0.05);

        if (hasRealMprisPos) {
            usingLocalClock = false;
            if (Math.abs(mprisPos - lastMprisPos) > 0.01) {
                // MPRIS pushed a fresh timestamp
                lastMprisPos = mprisPos;
                currentPosSec = mprisPos;
            } else if (isPlaying && dtSec > 0) {
                // Smooth local interpolation between MPRIS updates
                currentPosSec = totalLenSec > 0
                    ? Math.min(totalLenSec, currentPosSec + dtSec)
                    : (currentPosSec + dtSec);
            }
        } else {
            // Firefox MPRIS fallback (reports Position=0 and no length): advance local clock
            usingLocalClock = true;
            if (isPlaying && dtSec > 0) {
                currentPosSec = totalLenSec > 0
                    ? Math.min(totalLenSec, currentPosSec + dtSec)
                    : (currentPosSec + dtSec);
            }
        }
    }

    function seekToSeconds(targetSec) {
        const clamped = totalLenSec > 0
            ? Math.max(0, Math.min(totalLenSec, targetSec))
            : Math.max(0, targetSec);
        currentPosSec = clamped;
        if (player && player.canSeek && !usingLocalClock) {
            player.position = (player.length > 100000) ? (clamped * 1000000) : clamped;
            lastMprisPos = clamped;
        }
    }

    function maybeFetchLyrics() {
        if (!showLyrics || trackTitle.length === 0) {
            lyricsLines = [];
            lyricsSynced = false;
            lyricsDuration = 0;
            loadedTrackKey = "";
            return;
        }
        if (trackKey === loadedTrackKey) return;
        loadedTrackKey = trackKey;
        loadingLyrics = true;
        lyricsLines = [];
        lyricsSynced = false;
        lyricsDuration = 0;
        const mprisLen = player ? normalizeSeconds(player.length) : 0;
        const durArg = mprisLen > 0 ? String(Math.round(mprisLen)) : "";
        lyricsProc.command = ["python3", lyricsScript, trackTitle, trackArtist, durArg];
        lyricsProc.running = false;
        lyricsProc.running = true;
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

    function open() {
        targetScreen = resolveFocusedScreen();
        opened();
        isOpen = true;
        closeAnim.stop();
        openAnim.restart();
        syncPosition(0);
        maybeFetchLyrics();
        focusTimer.restart();
    }

    function close() {
        if (!isOpen) return;
        isOpen = false;
        openAnim.stop();
        closeAnim.restart();
    }

    function toggle() {
        if (isOpen) close();
        else open();
    }

    // Reset clock immediately whenever a new track starts (even if popup is closed!)
    onTrackKeyChanged: {
        currentPosSec = 0;
        lastMprisPos = -1;
        lyricOffsetSec = 0;
        lyricsDuration = 0;
        syncPosition(0);
        if (isOpen) maybeFetchLyrics();
    }

    onActiveLyricIndexChanged: {
        if (activeLyricIndex >= 0 && lyricsView.count > activeLyricIndex) {
            lyricsView.positionViewAtIndex(activeLyricIndex, ListView.Center);
        }
    }

    // Keep ticking whenever a player is actively playing so local clock stays synced across track changes
    Timer {
        interval: 250
        running: root.player !== null && (root.isPlaying || root.isOpen)
        repeat: true
        onTriggered: {
            if (root.player && root.isPlaying && !root.usingLocalClock) {
                root.player.positionChanged();
            }
            root.syncPosition(0.25);
        }
    }

    Process {
        id: lyricsProc
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                root.loadingLyrics = false;
                try {
                    const parsed = JSON.parse(text.trim());
                    if (parsed && Array.isArray(parsed.lines)) {
                        root.lyricsSynced = !!parsed.synced;
                        root.lyricsDuration = Number(parsed.duration || 0);
                        root.lyricsLines = parsed.lines;
                        root.syncPosition(0);
                    }
                } catch (e) {
                    root.lyricsLines = [];
                    root.lyricsSynced = false;
                    root.lyricsDuration = 0;
                }
            }
        }
    }

    NumberAnimation {
        id: openAnim
        target: root
        property: "openProgress"
        to: 1.0
        duration: 260
        easing.type: Easing.OutExpo
    }

    NumberAnimation {
        id: closeAnim
        target: root
        property: "openProgress"
        to: 0.0
        duration: 170
        easing.type: Easing.InCubic
    }

    Timer {
        id: focusTimer
        interval: 25
        repeat: false
        onTriggered: keyHost.forceActiveFocus()
    }

    PanelWindow {
        id: overlay
        screen: root.targetScreen
        visible: root.isOpen || root.openProgress > 0.001

        WlrLayershell.namespace: "quickshell:media"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        color: "transparent"

        Rectangle {
            anchors.fill: parent
            color: "#1a000000"
            opacity: root.openProgress

            MouseArea {
                anchors.fill: parent
                onClicked: root.close()
            }
        }

        Rectangle {
            id: card
            width: 430
            height: root.player
                ? (root.showLyrics ? 430 : 168)
                : 120

            anchors {
                top: parent.top
                topMargin: Config.barVariant === "vertical" ? 12 : (Config.barHeight + (Config.barVariant === "floating" ? 14 : 8))
                horizontalCenter: parent.horizontalCenter
            }

            radius: 20
            color: Theme.bg
            border.color: Theme.border
            border.width: 1
            clip: true

            opacity: Math.min(1.0, root.openProgress * 1.4)
            scale: 0.94 + 0.06 * root.openProgress
            transformOrigin: Item.Top

            transform: Translate {
                y: (1.0 - root.openProgress) * -22
            }

            Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutExpo } }
            Behavior on color { ColorAnimation { duration: 160 } }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
            }

            Item {
                id: keyHost
                anchors.fill: parent
                focus: true
                Keys.onEscapePressed: root.close()
                Keys.onSpacePressed: { if (root.player) root.player.togglePlaying(); }
            }

            // Empty state
            ColumnLayout {
                anchors.centerIn: parent
                visible: root.player === null
                spacing: 6

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "󰝛"
                    font.family: Theme.fontFamily
                    font.pixelSize: 28
                    color: Theme.fgDim
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "Nenhuma mídia tocando"
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    color: Theme.fgDim
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10
                visible: root.player !== null

                // Multi-player selector bar
                RowLayout {
                    Layout.fillWidth: true
                    visible: root.players.length > 1
                    spacing: 6

                    Repeater {
                        model: root.players

                        delegate: Rectangle {
                            id: pChip
                            required property var modelData
                            required property int index
                            readonly property bool isCurrent: root.player === modelData

                            implicitWidth: chipTxt.implicitWidth + 14
                            implicitHeight: 22
                            radius: 8
                            color: isCurrent ? Theme.blue : Theme.bgAlt

                            Text {
                                id: chipTxt
                                anchors.centerIn: parent
                                text: pChip.modelData ? (pChip.modelData.identity || "Player") : "Player"
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                font.bold: pChip.isCurrent
                                color: pChip.isCurrent ? Theme.bgDark : Theme.fgMuted
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectedPlayerIndex = pChip.index
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }
                }

                // --- TOP PLAYER HEADER ---
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 14

                    Rectangle {
                        Layout.preferredWidth: 90
                        Layout.preferredHeight: 90
                        radius: 14
                        color: Theme.bgDark
                        border.color: Theme.border
                        border.width: 1
                        clip: true

                        Image {
                            id: artImg
                            anchors.fill: parent
                            source: root.player && root.player.trackArtUrl ? root.player.trackArtUrl : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            smooth: true
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: artImg.status !== Image.Ready
                            text: "󰎈"
                            font.family: Theme.fontFamily
                            font.pixelSize: 32
                            color: Theme.blue
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    Layout.fillWidth: true
                                    text: root.trackTitle || "Sem título"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 14
                                    font.bold: true
                                    color: Theme.fg
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: root.trackArtist || (root.player ? (root.player.identity || "") : "")
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    color: Theme.fgMuted
                                    elide: Text.ElideRight
                                }
                            }

                            Rectangle {
                                implicitWidth: 40
                                implicitHeight: 40
                                radius: 14
                                color: ppMouse.containsMouse ? Theme.purple : Theme.blue

                                Behavior on color { ColorAnimation { duration: 120 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: root.isPlaying ? "󰏤" : "󰐊"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 20
                                    color: Theme.bgDark
                                }

                                MouseArea {
                                    id: ppMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { if (root.player) root.player.togglePlaying(); }
                                }
                            }
                        }

                        Text {
                            text: root.formatTime(root.currentPosSec) + (root.totalLenSec > 0 ? (" / " + root.formatTime(root.totalLenSec)) : "")
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            color: Theme.fgDim
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                text: "󰒮"
                                font.family: Theme.fontFamily
                                font.pixelSize: 16
                                color: prevM.containsMouse ? Theme.fg : Theme.fgMuted

                                MouseArea {
                                    id: prevM
                                    anchors.fill: parent
                                    anchors.margins: -4
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { if (root.player) root.player.previous(); }
                                }
                            }

                            Item {
                                id: progTrack
                                Layout.fillWidth: true
                                implicitHeight: 16

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width
                                    height: 5
                                    radius: 3
                                    color: Theme.surface

                                    Rectangle {
                                        readonly property real frac: root.totalLenSec > 0
                                            ? Math.max(0, Math.min(1, root.currentPosSec / root.totalLenSec))
                                            : 0
                                        width: parent.width * frac
                                        height: parent.height
                                        radius: 3
                                        color: Theme.blue

                                        Behavior on width { NumberAnimation { duration: 150 } }
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: (m) => {
                                        if (root.totalLenSec <= 0) return;
                                        const targetSec = Math.max(0, Math.min(root.totalLenSec, (m.x / progTrack.width) * root.totalLenSec));
                                        root.seekToSeconds(targetSec);
                                    }
                                }
                            }

                            Text {
                                text: "󰒭"
                                font.family: Theme.fontFamily
                                font.pixelSize: 16
                                color: nextM.containsMouse ? Theme.fg : Theme.fgMuted

                                MouseArea {
                                    id: nextM
                                    anchors.fill: parent
                                    anchors.margins: -4
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { if (root.player) root.player.next(); }
                                }
                            }

                            Rectangle {
                                implicitWidth: 26
                                implicitHeight: 24
                                radius: 7
                                color: root.showLyrics ? Theme.surfaceHi : (lyrBtnM.containsMouse ? Theme.surface : Theme.bgAlt)

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰲸"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 14
                                    color: root.showLyrics ? Theme.blue : Theme.fgDim
                                }

                                MouseArea {
                                    id: lyrBtnM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.showLyrics = !root.showLyrics;
                                        if (root.showLyrics) root.maybeFetchLyrics();
                                    }
                                }
                            }
                        }
                    }
                }

                // --- SYNCED LYRICS PANEL ---
                Rectangle {
                    visible: root.showLyrics
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 14
                    color: Theme.bgDark
                    border.color: Theme.border
                    border.width: 1
                    clip: true

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 6

                        // Sync helper bar (nudge offset or click-to-sync hint for Firefox)
                        RowLayout {
                            Layout.fillWidth: true
                            visible: root.lyricsSynced && root.lyricsLines.length > 0
                            spacing: 6

                            Text {
                                Layout.fillWidth: true
                                text: root.usingLocalClock
                                    ? "Clique num verso para sincronizar"
                                    : (root.lyricOffsetSec !== 0
                                        ? ("Offset: " + (root.lyricOffsetSec > 0 ? "+" : "") + root.lyricOffsetSec.toFixed(1) + "s")
                                        : "Letra sincronizada")
                                font.family: Theme.fontFamily
                                font.pixelSize: 9
                                color: root.usingLocalClock ? Theme.yellow : Theme.fgDim
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                implicitWidth: 28
                                implicitHeight: 20
                                radius: 6
                                color: minusM.containsMouse ? Theme.surfaceHi : Theme.bgAlt

                                Text {
                                    anchors.centerIn: parent
                                    text: "-1s"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 9
                                    color: Theme.fgMuted
                                }

                                MouseArea {
                                    id: minusM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root.usingLocalClock) root.seekToSeconds(root.currentPosSec - 1.0);
                                        else root.lyricOffsetSec -= 1.0;
                                    }
                                }
                            }

                            Rectangle {
                                implicitWidth: 28
                                implicitHeight: 20
                                radius: 6
                                color: plusM.containsMouse ? Theme.surfaceHi : Theme.bgAlt

                                Text {
                                    anchors.centerIn: parent
                                    text: "+1s"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 9
                                    color: Theme.fgMuted
                                }

                                MouseArea {
                                    id: plusM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root.usingLocalClock) root.seekToSeconds(root.currentPosSec + 1.0);
                                        else root.lyricOffsetSec += 1.0;
                                    }
                                }
                            }
                        }

                        ListView {
                            id: lyricsView
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 8
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            model: root.lyricsLines

                            delegate: Text {
                                id: lineTxt
                                required property var modelData
                                required property int index
                                readonly property bool isActive: root.lyricsSynced && index === root.activeLyricIndex
                                readonly property bool isPast: root.lyricsSynced && root.activeLyricIndex >= 0 && index < root.activeLyricIndex

                                width: lyricsView.width
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.Wrap
                                text: modelData.text
                                font.family: Theme.fontFamily
                                font.pixelSize: isActive ? 14 : 12
                                font.bold: isActive
                                color: isActive ? Theme.blue : (isPast ? Theme.fgDim : Theme.fgMuted)
                                opacity: isActive ? 1.0 : (isPast ? 0.55 : 0.85)

                                Behavior on color { ColorAnimation { duration: 160 } }
                                Behavior on opacity { NumberAnimation { duration: 160 } }

                                MouseArea {
                                    anchors.fill: parent
                                    enabled: root.lyricsSynced && lineTxt.modelData.t >= 0
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: root.seekToSeconds(lineTxt.modelData.t)
                                }
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: root.loadingLyrics
                                text: "Buscando letra..."
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                color: Theme.fgDim
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: !root.loadingLyrics && root.lyricsLines.length === 0
                                text: "Letra não encontrada para esta faixa"
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                color: Theme.fgDim
                            }
                        }
                    }
                }
            }
        }
    }
}
