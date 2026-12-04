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
        }
    }

    ThemePicker {
        id: themePicker
        onOpened: {
            launcher.close();
            settings.close();
        }
    }

    Settings {
        id: settings
        onOpened: {
            launcher.close();
            themePicker.close();
        }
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
    }

    IpcHandler {
        target: "settings"

        function toggle(): void { settings.toggle(); }
        function open(): void { settings.open(); }
        function close(): void { settings.close(); }
    }

    Variants {
        model: Quickshell.screens

        Bar {
            required property var modelData
            screen: modelData
            launcherController: launcher
            themePickerController: themePicker
            settingsController: settings
        }
    }
}
