pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    readonly property string stateDir: Quickshell.env("HOME") + "/.local/state/dotfiles-theme"
    readonly property string settingsPath: stateDir + "/settings.json"
    readonly property string posterScript: Quickshell.env("HOME") + "/.config/quickshell/scripts/wallpaper-scan.py"

    property bool ready: false

    // --- Wallpaper (Static + Live Video / GIF) ---
    property string wallpaperPath: Quickshell.env("HOME") + "/.local/share/wallpapers/macos-catalina.jpg"
    property string wallpaperPosterPath: ""
    property bool autoThemeFromWallpaper: false
    property string wallpaperScheme: "tonal"   // "tonal" | "vibrant" | "neutral"
    property bool liveWallpaperPaused: false
    property bool liveWallpaperPauseFullscreen: true
    property bool liveWallpaperMuted: true
    property real liveWallpaperVolume: 0.35

    function isVideoWallpaper(path) {
        return /\.(mp4|webm|mkv|mov|m4v)$/i.test(path || "");
    }

    function isGifWallpaper(path) {
        return /\.gif$/i.test(path || "");
    }

    function isLiveWallpaper(path) {
        return isVideoWallpaper(path) || isGifWallpaper(path);
    }

    function toFileUrl(path) {
        if (!path || path.length === 0) return "";
        return "file://" + path.split("/").map(encodeURIComponent).join("/");
    }

    function refreshWallpaperPoster() {
        if (!wallpaperPath || wallpaperPath.length === 0) {
            wallpaperPosterPath = "";
            return;
        }
        if (!isVideoWallpaper(wallpaperPath)) {
            wallpaperPosterPath = wallpaperPath;
            return;
        }
        posterProc.command = ["python3", posterScript, "--poster", wallpaperPath];
        posterProc.running = false;
        posterProc.running = true;
    }

    onWallpaperPathChanged: refreshWallpaperPoster()

    // --- Bar settings (3 selectable variants) ---
    property string barVariant: "floating"     // "floating" | "unified" | "vertical"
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
    property bool showBattery: true
    property bool clockShowDate: true
    property bool clockShowSeconds: false
    property bool showNotifications: true
    property bool showOsd: true

    // --- Launcher settings ---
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

    // --- Power & Idle settings (powerprofilesctl + hypridle) ---
    property string powerProfile: "balanced"   // "power-saver" | "balanced" | "performance"
    property bool idleEnabled: true
    property int idleLockMinutes: 5            // 0 = disabled
    property int idleDpmsMinutes: 10           // 0 = disabled
    property int idleSuspendMinutes: 30        // 0 = disabled

    function applyObject(obj) {
        if (!obj || typeof obj !== "object") return;
        if (typeof obj.wallpaperPath === "string") wallpaperPath = obj.wallpaperPath;
        if (typeof obj.autoThemeFromWallpaper === "boolean") autoThemeFromWallpaper = obj.autoThemeFromWallpaper;
        if (typeof obj.wallpaperScheme === "string") wallpaperScheme = obj.wallpaperScheme;
        if (typeof obj.liveWallpaperPaused === "boolean") liveWallpaperPaused = obj.liveWallpaperPaused;
        if (typeof obj.liveWallpaperPauseFullscreen === "boolean") liveWallpaperPauseFullscreen = obj.liveWallpaperPauseFullscreen;
        if (typeof obj.liveWallpaperMuted === "boolean") liveWallpaperMuted = obj.liveWallpaperMuted;
        if (typeof obj.liveWallpaperVolume === "number") liveWallpaperVolume = Math.max(0.05, Math.min(1.0, obj.liveWallpaperVolume));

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
        if (typeof obj.showBattery === "boolean") showBattery = obj.showBattery;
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

        if (typeof obj.powerProfile === "string" && (obj.powerProfile === "power-saver" || obj.powerProfile === "balanced" || obj.powerProfile === "performance")) {
            powerProfile = obj.powerProfile;
        }
        if (typeof obj.idleEnabled === "boolean") idleEnabled = obj.idleEnabled;
        if (typeof obj.idleLockMinutes === "number") idleLockMinutes = Math.max(0, Math.min(60, Math.round(obj.idleLockMinutes)));
        if (typeof obj.idleDpmsMinutes === "number") idleDpmsMinutes = Math.max(0, Math.min(90, Math.round(obj.idleDpmsMinutes)));
        if (typeof obj.idleSuspendMinutes === "number") idleSuspendMinutes = Math.max(0, Math.min(120, Math.round(obj.idleSuspendMinutes)));
    }

    function toPlainObject() {
        return {
            wallpaperPath: wallpaperPath,
            autoThemeFromWallpaper: autoThemeFromWallpaper,
            wallpaperScheme: wallpaperScheme,
            liveWallpaperPaused: liveWallpaperPaused,
            liveWallpaperPauseFullscreen: liveWallpaperPauseFullscreen,
            liveWallpaperMuted: liveWallpaperMuted,
            liveWallpaperVolume: Number(liveWallpaperVolume.toFixed(2)),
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
            showBattery: showBattery,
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
            hyprAnimationsEnabled: hyprAnimationsEnabled,
            powerProfile: powerProfile,
            idleEnabled: idleEnabled,
            idleLockMinutes: idleLockMinutes,
            idleDpmsMinutes: idleDpmsMinutes,
            idleSuspendMinutes: idleSuspendMinutes
        };
    }

    function buildHypridleConf() {
        const lines = [
            "# Auto-generated by Quickshell Settings UI",
            "general {",
            "    lock_cmd = pidof hyprlock || hyprlock",
            "    before_sleep_cmd = loginctl lock-session",
            "    after_sleep_cmd = hyprctl dispatch \"hl.dsp.dpms('on')\"",
            "}",
            ""
        ];

        if (idleLockMinutes > 0) {
            lines.push("listener {");
            lines.push("    timeout = " + (idleLockMinutes * 60));
            lines.push("    on-timeout = loginctl lock-session");
            lines.push("}");
            lines.push("");
        }

        if (idleDpmsMinutes > 0) {
            lines.push("listener {");
            lines.push("    timeout = " + (idleDpmsMinutes * 60));
            lines.push("    on-timeout = hyprctl dispatch \"hl.dsp.dpms('off')\"");
            lines.push("    on-resume = hyprctl dispatch \"hl.dsp.dpms('on')\"");
            lines.push("}");
            lines.push("");
        }

        if (idleSuspendMinutes > 0) {
            lines.push("listener {");
            lines.push("    timeout = " + (idleSuspendMinutes * 60));
            lines.push("    on-timeout = systemctl suspend");
            lines.push("}");
            lines.push("");
        }

        return lines.join("\n");
    }

    function setPowerProfile(prof) {
        if (prof !== "power-saver" && prof !== "balanced" && prof !== "performance") return;
        powerProfile = prof;
        powerProc.command = ["powerprofilesctl", "set", prof];
        powerProc.running = false;
        powerProc.running = true;
        scheduleSave();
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
            showBattery: true,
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
            hyprAnimationsEnabled: true,
            powerProfile: "balanced",
            idleEnabled: true,
            idleLockMinutes: 5,
            idleDpmsMinutes: 10,
            idleSuspendMinutes: 30,
            liveWallpaperPaused: false,
            liveWallpaperPauseFullscreen: true,
            liveWallpaperMuted: true,
            liveWallpaperVolume: 0.35
        });
        setPowerProfile("balanced");
    }

    function flushToDiskAndHyprland() {
        const jsonStr = JSON.stringify(toPlainObject(), null, 2) + "\n";
        const opacityVal = Number(hyprInactiveOpacity.toFixed(2));
        const hypridleStr = buildHypridleConf();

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

        const idleFlag = idleEnabled ? "1" : "0";

        saveProc.command = [
            "sh", "-c",
            "mkdir -p \"$1\" && " +
            "printf '%s' \"$2\" > \"$1/settings.json\" && " +
            "printf '%s' \"$3\" > \"$1/hypr-settings.lua\" && " +
            "printf '%s' \"$4\" > \"$1/hypridle.conf\" && " +
            "hyprctl --batch \"$5\" >/dev/null 2>&1 || true; " +
            "pkill -x hypridle >/dev/null 2>&1 || true; " +
            "if [ \"$6\" = '1' ] && command -v hypridle >/dev/null 2>&1; then nohup hypridle -c \"$1/hypridle.conf\" >/dev/null 2>&1 & fi",
            "sh",
            stateDir,
            jsonStr,
            hyprLua,
            hypridleStr,
            batchCmd,
            idleFlag
        ];
        saveProc.running = false;
        saveProc.running = true;
    }

    Timer {
        id: saveDebounce
        interval: 150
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

    Process {
        id: powerProc
        running: false
    }

    Process {
        id: posterProc
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                const resolved = text.trim();
                root.wallpaperPosterPath = resolved;
            }
        }
    }

    Component.onCompleted: {
        loadFromDisk();
        refreshWallpaperPoster();
    }
}
