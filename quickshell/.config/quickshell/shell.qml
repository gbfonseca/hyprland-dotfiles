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
            powerMenu.close();
        }
    }

    ThemePicker {
        id: themePicker
        onOpened: {
            launcher.close();
            settings.close();
            rightSidebar.close();
            powerMenu.close();
        }
    }

    Settings {
        id: settings
        onOpened: {
            launcher.close();
            themePicker.close();
            rightSidebar.close();
            powerMenu.close();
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
            powerMenu.close();
        }
    }

    PowerMenu {
        id: powerMenu
        onOpened: {
            launcher.close();
            themePicker.close();
            settings.close();
            rightSidebar.close();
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
            Config.scheduleSave();
            if (Config.autoThemeFromWallpaper) {
                Theme.generateFromWallpaper(path, Config.wallpaperScheme);
            }
        }
        function current(): string {
            return Config.wallpaperPath;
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
        }
    }
}
