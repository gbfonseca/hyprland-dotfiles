import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
    id: root

    Launcher {
        id: launcher
        onOpened: {
            themePicker.close();
            settings.close();
            rightSidebar.close();
            mediaPlayer.close();
            systemMonitor.close();
            powerMenu.close();
            clipboard.close();
        }
    }

    ThemePicker {
        id: themePicker
        onOpened: {
            launcher.close();
            settings.close();
            rightSidebar.close();
            mediaPlayer.close();
            systemMonitor.close();
            powerMenu.close();
            clipboard.close();
        }
    }

    Settings {
        id: settings
        onOpened: {
            launcher.close();
            themePicker.close();
            rightSidebar.close();
            mediaPlayer.close();
            systemMonitor.close();
            powerMenu.close();
            clipboard.close();
        }
    }

    Notifications {
        id: notifications
    }

    RightSidebar {
        id: rightSidebar
        notificationsController: notifications
        settingsController: settings
        powerMenuController: powerMenu
        onOpened: {
            launcher.close();
            themePicker.close();
            settings.close();
            mediaPlayer.close();
            systemMonitor.close();
            powerMenu.close();
            clipboard.close();
        }
    }

    MediaPlayer {
        id: mediaPlayer
        onOpened: {
            launcher.close();
            themePicker.close();
            settings.close();
            rightSidebar.close();
            systemMonitor.close();
            powerMenu.close();
            clipboard.close();
        }
    }

    SystemMonitor {
        id: systemMonitor
        onOpened: {
            launcher.close();
            themePicker.close();
            settings.close();
            rightSidebar.close();
            mediaPlayer.close();
            powerMenu.close();
            clipboard.close();
        }
    }

    PowerMenu {
        id: powerMenu
        onOpened: {
            launcher.close();
            themePicker.close();
            settings.close();
            rightSidebar.close();
            mediaPlayer.close();
            systemMonitor.close();
            clipboard.close();
        }
    }

    Clipboard {
        id: clipboard
        onOpened: {
            launcher.close();
            themePicker.close();
            settings.close();
            rightSidebar.close();
            mediaPlayer.close();
            systemMonitor.close();
            powerMenu.close();
        }
    }

    Osd {
        id: osd
    }

    IpcHandler {
        target: "launcher"
        function toggle(): void { launcher.toggle(); }
        function open(): void { launcher.open(); }
        function close(): void { launcher.close(); }
    }

    IpcHandler {
        target: "clipboard"
        function toggle(): void { clipboard.toggle(); }
        function open(): void { clipboard.open(); }
        function close(): void { clipboard.close(); }
    }

    IpcHandler {
        target: "theme"
        function toggle(): void { themePicker.toggle(); }
        function open(): void { themePicker.open(); }
        function close(): void { themePicker.close(); }
        function set(id: string): void { Theme.setTheme(id); }
        function next(): void { Theme.nextTheme(); }
        function current(): string { return Theme.currentId; }
        function generate(scheme: string): void {
            Theme.generateFromWallpaper(Config.wallpaperPath, scheme || Config.wallpaperScheme);
        }
    }

    IpcHandler {
        target: "settings"
        function toggle(): void { settings.toggle(); }
        function open(): void { settings.open(); }
        function audio(): void { settings.open("audio"); }
        function monitors(): void { settings.open("monitors"); }
        function network(): void { settings.open("network"); }
        function bluetooth(): void { settings.open("bluetooth"); }
        function close(): void { settings.close(); }
    }

    IpcHandler {
        target: "sidebar"
        function toggle(): void { rightSidebar.toggle(); }
        function open(): void { rightSidebar.open(); }
        function close(): void { rightSidebar.close(); }
        function calendar(): void { rightSidebar.toggle(0); }
        function todo(): void { rightSidebar.toggle(1); }
        function timer(): void { rightSidebar.toggle(2); }
        function ai(): void { rightSidebar.toggleAi(); }
    }

    IpcHandler {
        target: "media"
        function toggle(): void { mediaPlayer.toggle(); }
        function open(): void { mediaPlayer.open(); }
        function close(): void { mediaPlayer.close(); }
    }

    // Hardware media keys (see MediaKeys.qml)
    MediaKeys {}

    AudioJack {}

    IpcHandler {
        target: "sysmon"
        function toggle(): void { systemMonitor.toggleAt(null, -1); }
        function open(): void { systemMonitor.openAt(null, -1); }
        function close(): void { systemMonitor.close(); }
    }

    IpcHandler {
        target: "bar"
        function variant(v: string): void {
            if (v === "floating" || v === "unified" || v === "vertical") {
                Config.barVariant = v;
                Config.barFloating = (v === "floating");
                Config.scheduleSave();
            }
        }
    }

    IpcHandler {
        target: "notifications"
        function toggle(): void { rightSidebar.toggle(); }
        function open(): void { rightSidebar.open(); }
        function close(): void { rightSidebar.close(); }
        function dnd(): void { notifications.toggleDnd(); }
        function clear(): void { notifications.clearAll(); }
    }

    IpcHandler {
        target: "power"
        function toggle(): void { powerMenu.toggle(); }
        function open(): void { powerMenu.open(); }
        function close(): void { powerMenu.close(); }
    }

    IpcHandler {
        target: "wallpaper"
        function set(path: string): void {
            Config.wallpaperPath = path;
            Config.liveWallpaperPaused = false;
            Config.scheduleSave();
            if (Config.autoThemeFromWallpaper) {
                Theme.generateFromWallpaper(path, Config.wallpaperScheme);
            }
        }
        function current(): string {
            return Config.wallpaperPath;
        }
        function pause(): void {
            Config.liveWallpaperPaused = true;
            Config.scheduleSave();
        }
        function resume(): void {
            Config.liveWallpaperPaused = false;
            Config.scheduleSave();
        }
        function togglePause(): void {
            Config.liveWallpaperPaused = !Config.liveWallpaperPaused;
            Config.scheduleSave();
        }
        function toggleMute(): void {
            Config.liveWallpaperMuted = !Config.liveWallpaperMuted;
            Config.scheduleSave();
        }
    }

    Variants {
        model: Quickshell.screens

        Wallpaper {
            required property var modelData
            screen: modelData
        }
    }

    Variants {
        model: Quickshell.screens

        Bar {
            required property var modelData
            screen: modelData
            launcherController: launcher
            themePickerController: themePicker
            settingsController: settings
            notificationsController: notifications
            powerMenuController: powerMenu
            rightSidebarController: rightSidebar
            mediaPlayerController: mediaPlayer
            systemMonitorController: systemMonitor
            clipboardController: clipboard
        }
    }
}
