pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    readonly property string stateDir: Quickshell.env("HOME") + "/.local/state/dotfiles-theme"
    readonly property string settingsPath: stateDir + "/settings.json"

    property bool ready: false

    // --- Wallpaper ---
    property string wallpaperPath: Quickshell.env("HOME") + "/.local/share/wallpapers/macos-catalina.jpg"
    property bool autoThemeFromWallpaper: false
    property string wallpaperScheme: "tonal"   // "tonal" | "vibrant" | "neutral"

    // --- Bar settings (end-4 / Caelestia variants) ---
    property string barVariant: "floating"   // "floating" | "unified" | "vertical"
    property bool barFloating: true
    property int barHeight: 38
    property real barOpacity: 0.92
    property int barRadius: 14
    property bool showActiveWindow: true
    property bool showResources: true
    property bool showMedia: true
    property bool showTray: true
    property bool showNetwork: true
    property bool showAudio: true
    property bool clockShowDate: true
    property bool clockShowSeconds: false
    property bool showNotifications: true
    property bool showOsd: true

    // --- Launcher settings (Caelestia drawer) ---
    property int launcherWidth: 540
    property int launcherMaxRows: 7
    property bool launcherShowDescriptions: true

    // --- Hyprland visual settings (live-synced) ---
    property int hyprGapsIn: 4
    property int hyprGapsOut: 8
    property int hyprBorderSize: 2
    property int hyprRounding: 10
    property bool hyprBlurEnabled: true
    property int hyprBlurPasses: 2
    property real hyprInactiveOpacity: 0.96
    property bool hyprAnimationsEnabled: true

    function applyObject(obj) {
        if (!obj || typeof obj !== "object") return;
        if (typeof obj.wallpaperPath === "string") wallpaperPath = obj.wallpaperPath;
        if (typeof obj.autoThemeFromWallpaper === "boolean") autoThemeFromWallpaper = obj.autoThemeFromWallpaper;
        if (typeof obj.wallpaperScheme === "string") wallpaperScheme = obj.wallpaperScheme;
        if (typeof obj.barVariant === "string" && (obj.barVariant === "floating" || obj.barVariant === "unified" || obj.barVariant === "vertical")) {
            barVariant = obj.barVariant;
        }
        if (typeof obj.barFloating === "boolean") barFloating = obj.barFloating;
        if (typeof obj.barHeight === "number") barHeight = Math.max(30, Math.min(48, Math.round(obj.barHeight)));
        if (typeof obj.barOpacity === "number") barOpacity = Math.max(0.65, Math.min(1.0, obj.barOpacity));
        if (typeof obj.barRadius === "number") barRadius = Math.max(0, Math.min(22, Math.round(obj.barRadius)));
        if (typeof obj.showActiveWindow === "boolean") showActiveWindow = obj.showActiveWindow;
        if (typeof obj.showResources === "boolean") showResources = obj.showResources;
        if (typeof obj.showMedia === "boolean") showMedia = obj.showMedia;
        if (typeof obj.showTray === "boolean") showTray = obj.showTray;
        if (typeof obj.showNetwork === "boolean") showNetwork = obj.showNetwork;
        if (typeof obj.showAudio === "boolean") showAudio = obj.showAudio;
        if (typeof obj.clockShowDate === "boolean") clockShowDate = obj.clockShowDate;
        if (typeof obj.clockShowSeconds === "boolean") clockShowSeconds = obj.clockShowSeconds;
        if (typeof obj.showNotifications === "boolean") showNotifications = obj.showNotifications;
        if (typeof obj.showOsd === "boolean") showOsd = obj.showOsd;

        if (typeof obj.launcherWidth === "number") launcherWidth = Math.max(440, Math.min(680, Math.round(obj.launcherWidth)));
        if (typeof obj.launcherMaxRows === "number") launcherMaxRows = Math.max(4, Math.min(10, Math.round(obj.launcherMaxRows)));
        if (typeof obj.launcherShowDescriptions === "boolean") launcherShowDescriptions = obj.launcherShowDescriptions;

        if (typeof obj.hyprGapsIn === "number") hyprGapsIn = Math.max(0, Math.min(16, Math.round(obj.hyprGapsIn)));
        if (typeof obj.hyprGapsOut === "number") hyprGapsOut = Math.max(0, Math.min(24, Math.round(obj.hyprGapsOut)));
        if (typeof obj.hyprBorderSize === "number") hyprBorderSize = Math.max(0, Math.min(5, Math.round(obj.hyprBorderSize)));
        if (typeof obj.hyprRounding === "number") hyprRounding = Math.max(0, Math.min(20, Math.round(obj.hyprRounding)));
        if (typeof obj.hyprBlurEnabled === "boolean") hyprBlurEnabled = obj.hyprBlurEnabled;
        if (typeof obj.hyprBlurPasses === "number") hyprBlurPasses = Math.max(1, Math.min(4, Math.round(obj.hyprBlurPasses)));
        if (typeof obj.hyprInactiveOpacity === "number") hyprInactiveOpacity = Math.max(0.75, Math.min(1.0, obj.hyprInactiveOpacity));
        if (typeof obj.hyprAnimationsEnabled === "boolean") hyprAnimationsEnabled = obj.hyprAnimationsEnabled;
    }

    function toPlainObject() {
        return {
            wallpaperPath: wallpaperPath,
            autoThemeFromWallpaper: autoThemeFromWallpaper,
            wallpaperScheme: wallpaperScheme,
            barVariant: barVariant,
            barFloating: barFloating,
            barHeight: barHeight,
            barOpacity: Number(barOpacity.toFixed(2)),
            barRadius: barRadius,
            showActiveWindow: showActiveWindow,
            showResources: showResources,
            showMedia: showMedia,
            showTray: showTray,
            showNetwork: showNetwork,
            showAudio: showAudio,
            clockShowDate: clockShowDate,
            clockShowSeconds: clockShowSeconds,
            showNotifications: showNotifications,
            showOsd: showOsd,
            launcherWidth: launcherWidth,
            launcherMaxRows: launcherMaxRows,
            launcherShowDescriptions: launcherShowDescriptions,
            hyprGapsIn: hyprGapsIn,
            hyprGapsOut: hyprGapsOut,
            hyprBorderSize: hyprBorderSize,
            hyprRounding: hyprRounding,
            hyprBlurEnabled: hyprBlurEnabled,
            hyprBlurPasses: hyprBlurPasses,
            hyprInactiveOpacity: Number(hyprInactiveOpacity.toFixed(2)),
            hyprAnimationsEnabled: hyprAnimationsEnabled
        };
    }

    function loadFromDisk() {
        try {
            const raw = settingsFile.text();
            if (raw && raw.trim().length > 0) {
                applyObject(JSON.parse(raw));
            }
        } catch (e) {
            console.warn("Config: failed to parse settings.json:", e);
        }
        ready = true;
    }

    function scheduleSave() {
        if (!ready) return;
        saveDebounce.restart();
    }

    function resetDefaults() {
        applyObject({
            barVariant: "floating",
            barFloating: true,
            barHeight: 38,
            barOpacity: 0.92,
            barRadius: 14,
            showActiveWindow: true,
            showResources: true,
            showMedia: true,
            showTray: true,
            showNetwork: true,
            showAudio: true,
            clockShowDate: true,
            clockShowSeconds: false,
            showNotifications: true,
            showOsd: true,
            launcherWidth: 540,
            launcherMaxRows: 7,
            launcherShowDescriptions: true,
            hyprGapsIn: 4,
            hyprGapsOut: 8,
            hyprBorderSize: 2,
            hyprRounding: 10,
            hyprBlurEnabled: true,
            hyprBlurPasses: 2,
            hyprInactiveOpacity: 0.96,
            hyprAnimationsEnabled: true
        });
        scheduleSave();
    }

    function flushToDiskAndHyprland() {
        const jsonStr = JSON.stringify(toPlainObject(), null, 2) + "\n";
        const opacityVal = Number(hyprInactiveOpacity.toFixed(2));

        const hyprLua = [
            "-- Auto-generated by Quickshell Settings UI",
            "return {",
            "    gaps_in = " + hyprGapsIn + ",",
            "    gaps_out = " + hyprGapsOut + ",",
            "    border_size = " + hyprBorderSize + ",",
            "    rounding = " + hyprRounding + ",",
            "    blur_enabled = " + (hyprBlurEnabled ? "true" : "false") + ",",
            "    blur_passes = " + hyprBlurPasses + ",",
            "    inactive_opacity = " + opacityVal + ",",
            "    animations_enabled = " + (hyprAnimationsEnabled ? "true" : "false") + ",",
            "}"
        ].join("\n") + "\n";

        const batchCmd = [
            "keyword general:gaps_in " + hyprGapsIn,
            "keyword general:gaps_out " + hyprGapsOut,
            "keyword general:border_size " + hyprBorderSize,
            "keyword decoration:rounding " + hyprRounding,
            "keyword decoration:blur:enabled " + (hyprBlurEnabled ? "true" : "false"),
            "keyword decoration:blur:passes " + hyprBlurPasses,
            "keyword decoration:inactive_opacity " + opacityVal,
            "keyword animations:enabled " + (hyprAnimationsEnabled ? "true" : "false")
        ].join(" ; ");

        saveProc.command = [
            "sh", "-c",
            "mkdir -p \"$1\" && printf '%s' \"$2\" > \"$1/settings.json\" && printf '%s' \"$3\" > \"$1/hypr-settings.lua\" && hyprctl --batch \"$4\" >/dev/null 2>&1 || true",
            "sh",
            stateDir,
            jsonStr,
            hyprLua,
            batchCmd
        ];
        saveProc.running = false;
        saveProc.running = true;
    }

    Timer {
        id: saveDebounce
        interval: 120
        repeat: false
        onTriggered: root.flushToDiskAndHyprland()
    }

    FileView {
        id: settingsFile
        path: root.settingsPath
        blockLoading: true
        onLoaded: root.loadFromDisk()
    }

    Process {
        id: saveProc
        running: false
    }

    Component.onCompleted: loadFromDisk()
}
