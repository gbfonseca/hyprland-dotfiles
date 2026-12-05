pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    readonly property string stateDir: Quickshell.env("HOME") + "/.local/state/dotfiles-theme"
    readonly property string stateFile: stateDir + "/current"
    readonly property string dynamicThemeFile: stateDir + "/wallpaper-theme.json"
    readonly property string extractorScript: Quickshell.env("HOME") + "/.config/quickshell/scripts/extract-theme.py"
    readonly property string applyScript: Quickshell.env("HOME") + "/.config/quickshell/scripts/apply-theme.py"

    property string currentId: "tokyo-night"
    property var staticThemes: [defaultTheme]
    property var dynamicTheme: null
    property bool extracting: false

    readonly property var themes: {
        const list = [];
        if (dynamicTheme) list.push(dynamicTheme);
        for (let i = 0; i < staticThemes.length; i++) {
            list.push(staticThemes[i]);
        }
        return list;
    }

    readonly property var defaultTheme: ({
        id: "tokyo-night",
        name: "Tokyo Night",
        description: "Índigo noturno com acentos azul e roxo",
        bg: "#1a1b26",
        bgDark: "#16161e",
        bgAlt: "#24283b",
        surface: "#292e42",
        surfaceHi: "#343b58",
        border: "#414868",
        fg: "#c0caf5",
        fgMuted: "#a9b1d6",
        fgDim: "#565f89",
        blue: "#7aa2f7",
        cyan: "#7dcfff",
        purple: "#bb9af7",
        green: "#9ece6a",
        yellow: "#e0af68",
        red: "#f7768e"
    })

    readonly property var palette: {
        for (let i = 0; i < themes.length; i++) {
            if (themes[i].id === currentId) return themes[i];
        }
        return themes.length > 0 ? themes[0] : defaultTheme;
    }

    function withAlpha(hex, alphaHex) {
        if (!hex || hex.length !== 7) return "#ee1a1b26";
        return "#" + alphaHex + hex.slice(1);
    }

    function toHyprRgba(hex) {
        return "rgba(" + hex.slice(1) + "ff)";
    }

    function loadCatalog() {
        try {
            const raw = catalogFile.text();
            if (!raw || raw.trim().length === 0) return;
            const parsed = JSON.parse(raw);
            if (Array.isArray(parsed) && parsed.length > 0) {
                staticThemes = parsed;
            }
        } catch (e) {
            console.warn("Theme: failed to parse themes.json:", e);
        }
    }

    function loadDynamicTheme() {
        try {
            const raw = wallThemeFile.text();
            if (!raw || raw.trim().length === 0) return;
            const parsed = JSON.parse(raw);
            if (parsed && parsed.id === "wallpaper" && parsed.bg) {
                dynamicTheme = parsed;
            }
        } catch (e) {
            // Optional file, ignore if not yet generated
        }
    }

    function loadSavedId() {
        const saved = currentThemeFile.text().trim();
        if (saved.length > 0 && findTheme(saved)) {
            currentId = saved;
        }
    }

    function findTheme(id) {
        for (let i = 0; i < themes.length; i++) {
            if (themes[i].id === id) return themes[i];
        }
        return null;
    }

    function setTheme(id) {
        const t = findTheme(id);
        if (!t) return false;

        currentId = t.id;
        syncProc.command = ["python3", applyScript, JSON.stringify(t)];
        syncProc.running = false;
        syncProc.running = true;
        return true;
    }

    function generateFromWallpaper(imgPath, scheme) {
        if (!imgPath || imgPath.length === 0) return;
        const mode = scheme || "tonal";
        extracting = true;
        extractProc.command = ["python3", extractorScript, imgPath, mode];
        extractProc.running = false;
        extractProc.running = true;
    }

    function nextTheme() {
        if (themes.length === 0) return;
        let idx = 0;
        for (let i = 0; i < themes.length; i++) {
            if (themes[i].id === currentId) {
                idx = (i + 1) % themes.length;
                break;
            }
        }
        setTheme(themes[idx].id);
    }

    FileView {
        id: catalogFile
        path: Qt.resolvedUrl("themes.json")
        blockLoading: true
        watchChanges: true
        onLoaded: root.loadCatalog()
        onFileChanged: reload()
    }

    FileView {
        id: wallThemeFile
        path: root.dynamicThemeFile
        blockLoading: true
        watchChanges: true
        onLoaded: root.loadDynamicTheme()
        onFileChanged: reload()
    }

    FileView {
        id: currentThemeFile
        path: root.stateFile
        blockLoading: true
        watchChanges: true
        onLoaded: root.loadSavedId()
        onFileChanged: reload()
    }

    Process {
        id: syncProc
        running: false
    }

    Process {
        id: extractProc
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                root.extracting = false;
                try {
                    const parsed = JSON.parse(text.trim());
                    if (parsed && parsed.id === "wallpaper" && parsed.bg) {
                        root.dynamicTheme = parsed;
                        root.currentId = "wallpaper";
                    }
                } catch (e) {
                    console.warn("Theme: failed to parse extracted wallpaper palette:", e);
                }
            }
        }
    }

    Component.onCompleted: {
        loadCatalog();
        loadDynamicTheme();
        loadSavedId();
    }

    // Reactive Palette Colors
    readonly property color bg:        palette.bg
    readonly property color bgAlpha:   withAlpha(palette.bg, "ee")
    readonly property color bgDrawer:  withAlpha(palette.bg, "f5")
    readonly property color bgDark:    palette.bgDark
    readonly property color bgAlt:     palette.bgAlt
    readonly property color surface:   palette.surface
    readonly property color surfaceHi: palette.surfaceHi
    readonly property color border:    palette.border

    readonly property color fg:        palette.fg
    readonly property color fgMuted:   palette.fgMuted
    readonly property color fgDim:     palette.fgDim

    readonly property color blue:      palette.blue
    readonly property color cyan:      palette.cyan
    readonly property color purple:    palette.purple
    readonly property color green:     palette.green
    readonly property color yellow:    palette.yellow
    readonly property color red:       palette.red

    // Typography
    readonly property string fontFamily: "MesloLGS Nerd Font"
    readonly property int fontSize:      13
    readonly property int iconSize:      16

    // Bar geometry defaults
    readonly property int barWidth:      44
    readonly property int barMargin:     8
    readonly property int barRadius:     16
    readonly property int pillRadius:    14
    readonly property int innerWidth:    32
    readonly property int spacing:       8
}
