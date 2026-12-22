import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: wallWindow

    WlrLayershell.namespace: "quickshell:wallpaper"
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: Theme.bgDark

    readonly property bool isVideo: Config.isVideoWallpaper(Config.wallpaperPath)
    readonly property bool isGif: Config.isGifWallpaper(Config.wallpaperPath)
    readonly property bool isPrimaryScreen: Quickshell.screens.length > 0 && wallWindow.screen === Quickshell.screens[0]

    readonly property var hyprMonitor: Hyprland.monitorFor(wallWindow.screen)
    readonly property var activeWs: hyprMonitor ? hyprMonitor.activeWorkspace : null
    readonly property bool fullscreenOccluded: Boolean(
        Config.liveWallpaperPauseFullscreen &&
        activeWs &&
        (activeWs.hasFullscreen || activeWs.name === "gaming")
    )
    readonly property bool shouldPlay: !Config.liveWallpaperPaused && !fullscreenOccluded

    // Static wallpaper OR cached poster frame underneath video (prevents black flash while buffering)
    Image {
        id: baseImage
        anchors.fill: parent
        visible: !wallWindow.isGif
        source: wallWindow.isVideo
            ? Config.toFileUrl(Config.wallpaperPosterPath)
            : Config.toFileUrl(Config.wallpaperPath)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        smooth: true
        mipmap: true
        cache: true
        opacity: status === Image.Ready ? 1.0 : 0.0

        Behavior on opacity {
            NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
        }
    }

    // Animated GIF live wallpaper
    Loader {
        anchors.fill: parent
        active: wallWindow.isGif

        sourceComponent: AnimatedImage {
            anchors.fill: parent
            source: Config.toFileUrl(Config.wallpaperPath)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            smooth: true
            playing: wallWindow.shouldPlay
            opacity: status === Image.Ready ? 1.0 : 0.0

            Behavior on opacity {
                NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
            }
        }
    }

    // Hardware-accelerated video live wallpaper (.mp4 / .webm / .mkv / .mov)
    Loader {
        anchors.fill: parent
        active: wallWindow.isVideo

        sourceComponent: Item {
            id: videoContainer
            anchors.fill: parent

            VideoOutput {
                id: videoOut
                anchors.fill: parent
                fillMode: VideoOutput.PreserveAspectCrop
                endOfStreamPolicy: VideoOutput.KeepLastFrame
                opacity: player.hasVideo ? 1.0 : 0.0

                Behavior on opacity {
                    NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
                }
            }

            AudioOutput {
                id: wallAudio
                muted: false
                volume: Config.liveWallpaperVolume
            }

            MediaPlayer {
                id: player
                source: Config.toFileUrl(Config.wallpaperPath)
                loops: MediaPlayer.Infinite
                videoOutput: videoOut
                // Only attach AudioOutput on the primary monitor when unmuted so zero PipeWire
                // stream is created while muted and multi-monitor setups never echo.
                audioOutput: (wallWindow.isPrimaryScreen && !Config.liveWallpaperMuted) ? wallAudio : null

                function syncPlayback() {
                    if (!wallWindow.isVideo || !Config.wallpaperPath) return;
                    if (wallWindow.shouldPlay) {
                        if (player.playbackState !== MediaPlayer.PlayingState) {
                            player.play();
                        }
                    } else if (player.playbackState === MediaPlayer.PlayingState) {
                        player.pause();
                    }
                }

                onSourceChanged: syncPlayback()
                onMediaStatusChanged: {
                    if (mediaStatus === MediaPlayer.LoadedMedia || mediaStatus === MediaPlayer.BufferedMedia) {
                        syncPlayback();
                    }
                }
                Component.onCompleted: syncPlayback()
            }

            Connections {
                target: wallWindow
                function onShouldPlayChanged() {
                    player.syncPlayback();
                }
            }
        }
    }
}
