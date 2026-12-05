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
    property var lyricsLines: []
    property real currentPosSec: 0.0
    property real totalLenSec: 0.0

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
        const pos = currentPosSec + 0.35;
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

    function syncPosition() {
        if (!player) {
            currentPosSec = 0;
            totalLenSec = 0;
            return;
        }
        currentPosSec = normalizeSeconds(player.position);
        totalLenSec = normalizeSeconds(player.length);
    }

    function maybeFetchLyrics() {
        if (!showLyrics || trackTitle.length === 0) {
            lyricsLines = [];
            lyricsSynced = false;
            loadedTrackKey = "";
            return;
        }
        if (trackKey === loadedTrackKey) return;
        loadedTrackKey = trackKey;
        loadingLyrics = true;
        lyricsLines = [];
        lyricsSynced = false;
        const durArg = totalLenSec > 0 ? String(Math.round(totalLenSec)) : "";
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
        syncPosition();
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

    function playPause() {
        if (player) player.togglePlaying();
    }

    function nextTrack() {
        if (player) player.next();
    }

    function previousTrack() {
        if (player) player.previous();
    }

    function stopPlayback() {
        if (player) {
            if (typeof player.pause === "function") player.pause();
            else if (isPlaying) player.togglePlaying();
        }
    }

    onTrackKeyChanged: {
        syncPosition();
        if (isOpen) maybeFetchLyrics();
    }

    onActiveLyricIndexChanged: {
        if (activeLyricIndex >= 0 && lyricsView.count > activeLyricIndex) {
            lyricsView.positionViewAtIndex(activeLyricIndex, ListView.Center);
        }
    }

    Timer {
        interval: 400
        running: root.isOpen && root.player !== null
        repeat: true
        onTriggered: {
            if (root.player && root.isPlaying) {
                root.player.positionChanged();
            }
            root.syncPosition();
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
                        root.lyricsLines = parsed.lines;
                    }
                } catch (e) {
                    root.lyricsLines = [];
                    root.lyricsSynced = false;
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
            width: 420
            height: root.player
                ? (root.showLyrics ? 410 : 168)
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
                spacing: 12
                visible: root.player !== null

                // Multi-player selector bar (shown only if >1 player active)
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

                // --- TOP PLAYER HEADER (end-4 style) ---
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 14

                    // Rounded Album Art
                    Rectangle {
                        Layout.preferredWidth: 92
                        Layout.preferredHeight: 92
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

                            // Big circular Play/Pause pill (end-4 signature!)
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

                        // Time readout
                        Text {
                            text: root.formatTime(root.currentPosSec) + " / " + root.formatTime(root.totalLenSec)
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            color: Theme.fgDim
                        }

                        // Interactive Progress + Prev / Next / Lyrics row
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

                                        Behavior on width { NumberAnimation { duration: 180 } }
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: (m) => {
                                        if (!root.player || root.totalLenSec <= 0 || !root.player.canSeek) return;
                                        const targetSec = Math.max(0, Math.min(root.totalLenSec, (m.x / progTrack.width) * root.totalLenSec));
                                        root.player.position = (root.player.length > 100000) ? (targetSec * 1000000) : targetSec;
                                        root.currentPosSec = targetSec;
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

                            // Lyrics panel toggle button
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

                    ListView {
                        id: lyricsView
                        anchors.fill: parent
                        anchors.margins: 10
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

                            Behavior on color { ColorAnimation { duration: 180 } }
                            Behavior on opacity { NumberAnimation { duration: 180 } }

                            MouseArea {
                                anchors.fill: parent
                                enabled: root.lyricsSynced && lineTxt.modelData.t >= 0 && root.player && root.player.canSeek
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: {
                                    const targetSec = lineTxt.modelData.t;
                                    root.player.position = (root.player.length > 100000) ? (targetSec * 1000000) : targetSec;
                                    root.currentPosSec = targetSec;
                                }
                            }
                        }

                        // Loading / not found states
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
