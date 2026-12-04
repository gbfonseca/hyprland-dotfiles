import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
    id: root

    Launcher {
        id: launcher
    }

    ThemePicker {
        id: themePicker
        onOpened: launcher.close()
    }

    Connections {
        target: launcher
        function onIsOpenChanged() {
            if (launcher.isOpen) themePicker.close();
        }
    }

    IpcHandler {
        target: "launcher"

        function toggle(): void {
            launcher.toggle();
        }

        function open(): void {
            launcher.open();
        }

        function close(): void {
            launcher.close();
        }
    }

    IpcHandler {
        target: "theme"

        function toggle(): void {
            themePicker.toggle();
        }

        function open(): void {
            themePicker.open();
        }

        function close(): void {
            themePicker.close();
        }

        function set(id: string): void {
            Theme.setTheme(id);
        }

        function next(): void {
            Theme.nextTheme();
        }

        function current(): string {
            return Theme.currentId;
        }
    }

    Variants {
        model: Quickshell.screens

        Bar {
            required property var modelData
            screen: modelData
            launcherController: launcher
            themePickerController: themePicker
        }
    }
}
