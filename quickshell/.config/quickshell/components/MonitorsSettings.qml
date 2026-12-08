import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import ".."

ColumnLayout {
    id: root

    Layout.fillWidth: true
    spacing: 10

    readonly property string stateDir: Quickshell.env("HOME") + "/.local/state/dotfiles-theme"
    readonly property string monitorsLuaPath: stateDir + "/monitors.lua"
    readonly property string monitorsMetaPath: stateDir + "/monitors.json"

    property var monitors: []
    property var savedMeta: ({})
    property int selectedIdx: 0
    property bool dirty: false
    property int draggingIdx: -1
    readonly property bool isDragging: draggingIdx >= 0
    // Reassigning `monitors` mid-drag makes the Repeater recreate the tile being
    // dragged and kills its MouseArea, so the live position lives here until release.
    property int dragX: 0
    property int dragY: 0

    property string statusMessage: ""
    property bool statusOk: true

    // Stable viewport transform for the drag canvas (recomputed when not dragging)
    property real canvasOriginX: 0
    property real canvasOriginY: 0
    property real canvasScale: 0.07

    // Snap guide hairlines (logical coordinates; NaN when inactive)
    property bool showSnapX: false
    property real snapLogicalX: 0
    property bool showSnapY: false
    property real snapLogicalY: 0

    readonly property var selectedMonitor: (selectedIdx >= 0 && selectedIdx < monitors.length)
        ? monitors[selectedIdx]
        : null

    readonly property int enabledCount: {
        let c = 0;
        for (let i = 0; i < monitors.length; i++) {
            if (!monitors[i].disabled) c++;
        }
        return c;
    }

    readonly property var scaleOptions: [
        { val: 1.0,  label: "100%" },
        { val: 1.25, label: "125%" },
        { val: 1.5,  label: "150%" },
        { val: 1.75, label: "175%" },
        { val: 2.0,  label: "200%" }
    ]

    readonly property var transformOptions: [
        { val: 0, icon: "󰍹", label: "0° Normal" },
        { val: 1, icon: "󰶡", label: "90°" },
        { val: 2, icon: "󰶣", label: "180°" },
        { val: 3, icon: "󰶢", label: "270°" }
    ]

    readonly property var vrrOptions: [
        { val: 0, label: "Desligado" },
        { val: 1, label: "Ligado" },
        { val: 2, label: "Tela cheia" }
    ]

    readonly property var cmOptions: [
        { val: "srgb",    label: "SDR (sRGB)",   hdr: false },
        { val: "hdr",     label: "HDR10",        hdr: true  },
        { val: "hdredid", label: "HDR (EDID)",   hdr: true  },
        { val: "wide",    label: "Wide BT.2020", hdr: false },
        { val: "dcip3",   label: "DCI-P3",       hdr: false }
    ]

    readonly property var bitdepthOptions: [
        { val: 8,  label: "8-bit (SDR)" },
        { val: 10, label: "10-bit (HDR / Wide)" }
    ]

    function isHdrPreset(cmVal) {
        return cmVal === "hdr" || cmVal === "hdredid";
    }

    function logicalWidth(m) {
        if (!m) return 1920;
        const rawW = (m.transform % 2 === 1) ? m.height : m.width;
        return Math.max(320, Math.round(rawW / (m.scale || 1.0)));
    }

    function logicalHeight(m) {
        if (!m) return 1080;
        const rawH = (m.transform % 2 === 1) ? m.width : m.height;
        return Math.max(240, Math.round(rawH / (m.scale || 1.0)));
    }

    function formatHz(rateStr) {
        const n = parseFloat(rateStr);
        if (isNaN(n)) return rateStr + " Hz";
        const rounded = Math.round(n);
        if (Math.abs(n - rounded) < 0.06) return rounded + " Hz";
        return n.toFixed(2) + " Hz";
    }

    function formatScaleLua(s) {
        const n = Number(s || 1);
        if (Math.abs(n - Math.round(n)) < 0.001) return String(Math.round(n));
        return String(Number(n.toFixed(2)));
    }

    function parseModes(availableModes, fallbackW, fallbackH, fallbackHz) {
        const map = {};
        const list = Array.isArray(availableModes) ? availableModes : [];
        const rx = /^(\d+)x(\d+)@([0-9.]+)(?:Hz)?$/i;

        for (let i = 0; i < list.length; i++) {
            const m = rx.exec(String(list[i]).trim());
            if (!m) continue;
            const w = parseInt(m[1], 10);
            const h = parseInt(m[2], 10);
            const rateNum = parseFloat(m[3]);
            if (!w || !h || isNaN(rateNum)) continue;
            const rateStr = rateNum.toFixed(2);
            const key = w + "x" + h;
            if (!map[key]) {
                map[key] = { key: key, w: w, h: h, rates: [] };
            }
            let exists = false;
            for (let j = 0; j < map[key].rates.length; j++) {
                if (Math.abs(parseFloat(map[key].rates[j]) - rateNum) < 0.03) {
                    exists = true;
                    break;
                }
            }
            if (!exists) map[key].rates.push(rateStr);
        }

        const out = Object.keys(map).map(k => {
            const entry = map[k];
            entry.rates.sort((a, b) => parseFloat(b) - parseFloat(a));
            return entry;
        });

        out.sort((a, b) => {
            const areaDiff = (b.w * b.h) - (a.w * a.h);
            return areaDiff !== 0 ? areaDiff : (b.w - a.w);
        });

        if (out.length === 0) {
            const fw = fallbackW || 1920;
            const fh = fallbackH || 1080;
            const fhz = Number(fallbackHz || 60).toFixed(2);
            out.push({ key: fw + "x" + fh, w: fw, h: fh, rates: [fhz] });
        }

        return out;
    }

    function pickBestRate(rates, targetHz) {
        if (!rates || rates.length === 0) return Number(targetHz || 60).toFixed(2);
        const t = Number(targetHz || 60);
        let best = rates[0];
        let bestDiff = Math.abs(parseFloat(best) - t);
        for (let i = 1; i < rates.length; i++) {
            const d = Math.abs(parseFloat(rates[i]) - t);
            if (d < bestDiff) {
                bestDiff = d;
                best = rates[i];
            }
        }
        return best;
    }

    function currentRatesFor(m) {
        if (!m || !m.resolutions) return [];
        const key = m.width + "x" + m.height;
        for (let i = 0; i < m.resolutions.length; i++) {
            if (m.resolutions[i].key === key) return m.resolutions[i].rates;
        }
        return m.resolutions.length > 0 ? m.resolutions[0].rates : [];
    }

    function recomputeCanvasViewport() {
        if (canvasArea.width <= 10 || canvasArea.height <= 10 || monitors.length === 0) return;

        let minX = Infinity;
        let minY = Infinity;
        let maxX = -Infinity;
        let maxY = -Infinity;
        let maxW = 0;
        let maxH = 0;
        let count = 0;

        for (let i = 0; i < monitors.length; i++) {
            const m = monitors[i];
            if (m.disabled) continue;
            const w = logicalWidth(m);
            const h = logicalHeight(m);
            if (m.x < minX) minX = m.x;
            if (m.y < minY) minY = m.y;
            if (m.x + w > maxX) maxX = m.x + w;
            if (m.y + h > maxY) maxY = m.y + h;
            if (w > maxW) maxW = w;
            if (h > maxH) maxH = h;
            count++;
        }

        if (count === 0) {
            minX = 0;
            minY = 0;
            maxX = 1920;
            maxY = 1080;
            maxW = 1920;
            maxH = 1080;
        }

        // The viewport freezes while dragging, so it must already fit a monitor
        // dropped on any side, otherwise it gets clipped out of the canvas.
        const marginW = count > 1 ? maxW : maxW * 0.15;
        const marginH = count > 1 ? maxH : maxH * 0.15;
        minX -= marginW;
        maxX += marginW;
        minY -= marginH;
        maxY += marginH;

        const spanW = maxX - minX;
        const spanH = maxY - minY;

        const availW = Math.max(120, canvasArea.width - 28);
        const availH = Math.max(80, canvasArea.height - 28);

        const sc = Math.min(availW / spanW, availH / spanH);
        canvasScale = Math.max(0.015, Math.min(0.18, sc));

        const centerLogicalX = (minX + maxX) / 2.0;
        const centerLogicalY = (minY + maxY) / 2.0;

        canvasOriginX = (canvasArea.width / 2.0) - (centerLogicalX * canvasScale);
        canvasOriginY = (canvasArea.height / 2.0) - (centerLogicalY * canvasScale);
    }

    function cloneMonitors() {
        return monitors.map(m => Object.assign({}, m));
    }

    function normalizeList(list) {
        let minX = Infinity;
        let minY = Infinity;
        for (let i = 0; i < list.length; i++) {
            if (list[i].disabled) continue;
            if (list[i].x < minX) minX = list[i].x;
            if (list[i].y < minY) minY = list[i].y;
        }
        if (minX === Infinity || minY === Infinity) return;
        for (let i = 0; i < list.length; i++) {
            if (list[i].disabled) continue;
            list[i].x = Math.round(list[i].x - minX);
            list[i].y = Math.round(list[i].y - minY);
        }
    }

    function snapPosition(idx, candX, candY) {
        const m = monitors[idx];
        if (!m) return { x: candX, y: candY };

        const w1 = logicalWidth(m);
        const h1 = logicalHeight(m);
        const threshold = Math.max(60, Math.round(14 / canvasScale));

        let bestX = candX;
        let bestDistX = threshold + 1;
        let guideX = NaN;

        let bestY = candY;
        let bestDistY = threshold + 1;
        let guideY = NaN;

        for (let j = 0; j < monitors.length; j++) {
            if (j === idx || monitors[j].disabled) continue;
            const o = monitors[j];
            const x2 = o.x;
            const y2 = o.y;
            const w2 = logicalWidth(o);
            const h2 = logicalHeight(o);

            const xTargets = [
                { pos: x2 - w1, guide: x2 },
                { pos: x2 + w2, guide: x2 + w2 },
                { pos: x2,      guide: x2 },
                { pos: x2 + w2 - w1, guide: x2 + w2 },
                { pos: x2 + Math.round((w2 - w1) / 2), guide: x2 + Math.round(w2 / 2) }
            ];

            for (let k = 0; k < xTargets.length; k++) {
                const d = Math.abs(candX - xTargets[k].pos);
                if (d < bestDistX) {
                    bestDistX = d;
                    bestX = xTargets[k].pos;
                    guideX = xTargets[k].guide;
                }
            }

            const yTargets = [
                { pos: y2 - h1, guide: y2 },
                { pos: y2 + h2, guide: y2 + h2 },
                { pos: y2,      guide: y2 },
                { pos: y2 + h2 - h1, guide: y2 + h2 },
                { pos: y2 + Math.round((h2 - h1) / 2), guide: y2 + Math.round(h2 / 2) }
            ];

            for (let k = 0; k < yTargets.length; k++) {
                const d = Math.abs(candY - yTargets[k].pos);
                if (d < bestDistY) {
                    bestDistY = d;
                    bestY = yTargets[k].pos;
                    guideY = yTargets[k].guide;
                }
            }
        }

        showSnapX = !isNaN(guideX);
        snapLogicalX = isNaN(guideX) ? 0 : guideX;
        showSnapY = !isNaN(guideY);
        snapLogicalY = isNaN(guideY) ? 0 : guideY;

        return { x: Math.round(bestX), y: Math.round(bestY) };
    }

    function settleMonitorInList(list, idx) {
        const m = list[idx];
        if (!m || m.disabled) return;

        const w1 = logicalWidth(m);
        const h1 = logicalHeight(m);

        // 1. Resolve overlaps with any other enabled monitor
        for (let j = 0; j < list.length; j++) {
            if (j === idx || list[j].disabled) continue;
            const o = list[j];
            const w2 = logicalWidth(o);
            const h2 = logicalHeight(o);

            const ovX = Math.min(m.x + w1, o.x + w2) - Math.max(m.x, o.x);
            const ovY = Math.min(m.y + h1, o.y + h2) - Math.max(m.y, o.y);

            if (ovX > 0 && ovY > 0) {
                const pushLeft  = Math.abs(m.x - (o.x - w1));
                const pushRight = Math.abs((o.x + w2) - m.x);
                const pushUp    = Math.abs(m.y - (o.y - h1));
                const pushDown  = Math.abs((o.y + h2) - m.y);
                const minPush   = Math.min(pushLeft, pushRight, pushUp, pushDown);

                if (minPush === pushLeft) m.x = o.x - w1;
                else if (minPush === pushRight) m.x = o.x + w2;
                else if (minPush === pushUp) m.y = o.y - h1;
                else m.y = o.y + h2;
            }
        }

        // 2. Close dead gaps if monitor is floating away from all neighbors
        let others = [];
        for (let j = 0; j < list.length; j++) {
            if (j !== idx && !list[j].disabled) others.push(list[j]);
        }
        if (others.length > 0) {
            let nearest = others[0];
            let bestGap = Infinity;
            for (let j = 0; j < others.length; j++) {
                const o = others[j];
                const w2 = logicalWidth(o);
                const h2 = logicalHeight(o);
                const gx = Math.max(0, Math.max(m.x - (o.x + w2), o.x - (m.x + w1)));
                const gy = Math.max(0, Math.max(m.y - (o.y + h2), o.y - (m.y + h1)));
                const g = gx + gy;
                if (g < bestGap) {
                    bestGap = g;
                    nearest = o;
                }
            }
            if (bestGap > 0) {
                const nw = logicalWidth(nearest);
                const nh = logicalHeight(nearest);
                if (m.x > nearest.x + nw) m.x = nearest.x + nw;
                else if (m.x + w1 < nearest.x) m.x = nearest.x - w1;

                if (m.y > nearest.y + nh) m.y = nearest.y + nh;
                else if (m.y + h1 < nearest.y) m.y = nearest.y - h1;
            }
        }

        normalizeList(list);
    }

    function updateSelectedMonitor(mutator, adjustNeighbors) {
        if (selectedIdx < 0 || selectedIdx >= monitors.length) return;
        const next = cloneMonitors();
        const cur = next[selectedIdx];
        const oldW = logicalWidth(cur);
        const oldH = logicalHeight(cur);
        const oldRight = cur.x + oldW;
        const oldBottom = cur.y + oldH;

        mutator(cur);

        if (adjustNeighbors && !cur.disabled) {
            const newW = logicalWidth(cur);
            const newH = logicalHeight(cur);
            for (let j = 0; j < next.length; j++) {
                if (j === selectedIdx || next[j].disabled) continue;
                if (Math.abs(next[j].x - oldRight) <= 2) {
                    next[j].x = cur.x + newW;
                }
                if (Math.abs(next[j].y - oldBottom) <= 2) {
                    next[j].y = cur.y + newH;
                }
            }
            settleMonitorInList(next, selectedIdx);
        } else {
            normalizeList(next);
        }

        monitors = next;
        dirty = true;
        statusMessage = "";
        recomputeCanvasViewport();
    }

    function alignHorizontal(mode) {
        // mode: "top" | "center" | "bottom" | "swap"
        const next = cloneMonitors();
        const active = [];
        for (let i = 0; i < next.length; i++) {
            if (!next[i].disabled) active.push(next[i]);
        }
        if (active.length < 2) return;

        active.sort((a, b) => (a.x !== b.x) ? (a.x - b.x) : (a.y - b.y));
        if (mode === "swap") {
            active.reverse();
        }

        let maxH = 0;
        for (let i = 0; i < active.length; i++) {
            const h = logicalHeight(active[i]);
            if (h > maxH) maxH = h;
        }

        let cursorX = 0;
        for (let i = 0; i < active.length; i++) {
            const m = active[i];
            const w = logicalWidth(m);
            const h = logicalHeight(m);
            m.x = cursorX;
            if (mode === "top") {
                m.y = 0;
            } else if (mode === "center") {
                m.y = Math.round((maxH - h) / 2);
            } else if (mode === "bottom") {
                m.y = maxH - h;
            }
            cursorX += w;
        }

        normalizeList(next);
        monitors = next;
        dirty = true;
        statusMessage = "";
        recomputeCanvasViewport();
    }

    function stackVertical() {
        const next = cloneMonitors();
        const active = [];
        for (let i = 0; i < next.length; i++) {
            if (!next[i].disabled) active.push(next[i]);
        }
        if (active.length < 2) return;

        active.sort((a, b) => (a.y !== b.y) ? (a.y - b.y) : (a.x - b.x));

        let maxW = 0;
        for (let i = 0; i < active.length; i++) {
            const w = logicalWidth(active[i]);
            if (w > maxW) maxW = w;
        }

        let cursorY = 0;
        for (let i = 0; i < active.length; i++) {
            const m = active[i];
            m.x = Math.round((maxW - logicalWidth(m)) / 2);
            m.y = cursorY;
            cursorY += logicalHeight(m);
        }

        normalizeList(next);
        monitors = next;
        dirty = true;
        statusMessage = "";
        recomputeCanvasViewport();
    }

    function refreshMonitors() {
        if (!fetchProc.running) {
            fetchProc.running = true;
        }
    }

    function buildMonitorsLuaAndMeta() {
        const luaLines = [
            "-- Auto-generated by Quickshell Settings UI (Monitors)",
            "return {"
        ];
        const meta = {};

        for (let i = 0; i < monitors.length; i++) {
            const m = monitors[i];
            meta[m.name] = {
                width: m.width,
                height: m.height,
                refresh: m.refresh,
                x: m.x,
                y: m.y,
                scale: m.scale,
                transform: m.transform,
                vrr: m.vrr,
                cm: m.cm || "srgb",
                bitdepth: m.bitdepth || 8,
                sdrBrightness: Number((m.sdrBrightness || 1.0).toFixed(2)),
                sdrSaturation: Number((m.sdrSaturation || 1.0).toFixed(2)),
                disabled: m.disabled
            };

            if (m.disabled) {
                luaLines.push("    {");
                luaLines.push("        output = " + JSON.stringify(m.name) + ",");
                luaLines.push("        disabled = true,");
                luaLines.push("    },");
            } else {
                const modeStr = m.width + "x" + m.height + "@" + m.refresh;
                const posStr = Math.round(m.x) + "x" + Math.round(m.y);
                const scaleStr = formatScaleLua(m.scale);
                const cmVal = m.cm || "srgb";
                const bitsVal = isHdrPreset(cmVal) ? 10 : (m.bitdepth || 8);
                const sdrBri = Number((m.sdrBrightness || 1.0).toFixed(2));
                const sdrSat = Number((m.sdrSaturation || 1.0).toFixed(2));
                luaLines.push("    {");
                luaLines.push("        output = " + JSON.stringify(m.name) + ",");
                luaLines.push("        mode = " + JSON.stringify(modeStr) + ",");
                luaLines.push("        position = " + JSON.stringify(posStr) + ",");
                luaLines.push("        scale = " + JSON.stringify(scaleStr) + ",");
                luaLines.push("        transform = " + (m.transform || 0) + ",");
                luaLines.push("        vrr = " + (m.vrr || 0) + ",");
                if (m.hdrCapable || cmVal !== "srgb" || bitsVal === 10) {
                    luaLines.push("        bitdepth = " + bitsVal + ",");
                    luaLines.push("        cm = " + JSON.stringify(cmVal) + ",");
                    luaLines.push("        sdrbrightness = " + sdrBri + ",");
                    luaLines.push("        sdrsaturation = " + sdrSat + ",");
                }
                luaLines.push("    },");
            }
        }

        luaLines.push("}");
        return {
            lua: luaLines.join("\n") + "\n",
            metaJson: JSON.stringify(meta, null, 2) + "\n",
            metaObj: meta
        };
    }

    function applyChanges() {
        if (monitors.length === 0 || applyProc.running) return;
        const payload = buildMonitorsLuaAndMeta();
        savedMeta = payload.metaObj;

        applyProc.command = [
            "sh", "-c",
            "mkdir -p \"$1\" && printf '%s' \"$2\" > \"$1/monitors.lua\" && printf '%s' \"$3\" > \"$1/monitors.json\" && hyprctl reload",
            "sh",
            stateDir,
            payload.lua,
            payload.metaJson
        ];
        applyProc.running = true;
    }

    function resetMonitorDefaults() {
        if (applyProc.running) return;
        savedMeta = {};
        applyProc.command = [
            "sh", "-c",
            "rm -f \"$1/monitors.lua\" \"$1/monitors.json\" && hyprctl reload",
            "sh",
            stateDir
        ];
        applyProc.running = true;
    }

    Process {
        id: fetchProc
        running: false
        command: [
            "sh", "-c",
            "if [ -f \"$1\" ]; then cat \"$1\"; else echo '{}'; fi; echo '---MONSPLIT---'; hyprctl monitors all -j",
            "sh",
            root.monitorsMetaPath
        ]

        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.split("---MONSPLIT---");
                let meta = {};
                let rawList = [];
                try {
                    meta = JSON.parse((parts[0] || "{}").trim());
                } catch (e) {
                    meta = {};
                }
                try {
                    rawList = JSON.parse((parts[1] || "[]").trim());
                } catch (e) {
                    console.warn("MonitorsSettings: failed to parse hyprctl monitors all -j:", e);
                    return;
                }

                root.savedMeta = meta || {};
                const parsed = [];
                let focusedIdx = 0;

                const prevSelectedName = (root.selectedMonitor && root.selectedMonitor.name) ? root.selectedMonitor.name : "";

                for (let i = 0; i < rawList.length; i++) {
                    const r = rawList[i];
                    const name = r.name || ("Monitor-" + i);
                    const saved = (meta && meta[name]) ? meta[name] : null;
                    const isDis = Boolean(r.disabled);

                    const w = (isDis && saved && saved.width) ? saved.width : (r.width || 1920);
                    const h = (isDis && saved && saved.height) ? saved.height : (r.height || 1080);
                    const hz = (isDis && saved && saved.refresh) ? parseFloat(saved.refresh) : (r.refreshRate || 60);

                    const resolutions = root.parseModes(r.availableModes, w, h, hz);
                    let resObj = resolutions[0];
                    for (let k = 0; k < resolutions.length; k++) {
                        if (resolutions[k].w === w && resolutions[k].h === h) {
                            resObj = resolutions[k];
                            break;
                        }
                    }

                    const bestRate = root.pickBestRate(resObj.rates, hz);
                    const vrrVal = (saved && typeof saved.vrr === "number")
                        ? saved.vrr
                        : (typeof r.vrr === "number" ? r.vrr : (r.vrr ? 1 : 0));

                    const hdrCap = Boolean(r.hardwareDetails && r.hardwareDetails.hdr);
                    const bt2020Cap = Boolean(r.hardwareDetails && r.hardwareDetails.bt2020);
                    const cmPreset = (isDis && saved && saved.cm)
                        ? saved.cm
                        : (r.colorManagementPreset || "srgb");
                    const fmtStr = String(r.currentFormat || "");
                    const liveBits = (fmtStr.includes("2101010") || fmtStr.includes("16161616") || root.isHdrPreset(cmPreset)) ? 10 : 8;
                    const bitsVal = (isDis && saved && (saved.bitdepth === 8 || saved.bitdepth === 10))
                        ? saved.bitdepth
                        : liveBits;
                    const sdrBriVal = Number(((isDis && saved && typeof saved.sdrBrightness === "number")
                        ? saved.sdrBrightness
                        : (typeof r.sdrBrightness === "number" ? r.sdrBrightness : 1.0)).toFixed(2));
                    const sdrSatVal = Number(((isDis && saved && typeof saved.sdrSaturation === "number")
                        ? saved.sdrSaturation
                        : (typeof r.sdrSaturation === "number" ? r.sdrSaturation : 1.0)).toFixed(2));

                    if (r.focused) focusedIdx = i;

                    parsed.push({
                        name: name,
                        model: r.model || r.description || name,
                        make: r.make || "",
                        disabled: isDis,
                        width: resObj.w,
                        height: resObj.h,
                        refresh: bestRate,
                        x: (isDis && saved && typeof saved.x === "number") ? saved.x : (r.x || 0),
                        y: (isDis && saved && typeof saved.y === "number") ? saved.y : (r.y || 0),
                        scale: (isDis && saved && saved.scale) ? Number(saved.scale) : Number((r.scale || 1).toFixed(2)),
                        transform: (isDis && saved && typeof saved.transform === "number") ? saved.transform : (r.transform || 0),
                        vrr: vrrVal,
                        vrrCapable: Boolean(r.hardwareDetails && r.hardwareDetails.vrrCapable),
                        hdrCapable: hdrCap,
                        bt2020Capable: bt2020Cap,
                        cm: cmPreset,
                        bitdepth: bitsVal,
                        sdrBrightness: sdrBriVal,
                        sdrSaturation: sdrSatVal,
                        focused: Boolean(r.focused),
                        resolutions: resolutions
                    });
                }

                // Preserve previously selected monitor by name if present
                let nextSel = focusedIdx;
                if (prevSelectedName.length > 0) {
                    for (let i = 0; i < parsed.length; i++) {
                        if (parsed[i].name === prevSelectedName) {
                            nextSel = i;
                            break;
                        }
                    }
                }

                root.monitors = parsed;
                root.selectedIdx = Math.max(0, Math.min(parsed.length - 1, nextSel));
                root.dirty = false;
                root.recomputeCanvasViewport();
            }
        }
    }

    Process {
        id: applyProc
        running: false
        onExited: (exitCode) => {
            if (exitCode === 0) {
                root.dirty = false;
                root.statusOk = true;
                root.statusMessage = "󰄬 Layout aplicado";
                postApplyRefresh.restart();
            } else {
                root.statusOk = false;
                root.statusMessage = "󰅙 Falha ao aplicar";
            }
        }
    }

    Timer {
        id: postApplyRefresh
        interval: 400
        repeat: false
        onTriggered: root.refreshMonitors()
    }

    Component.onCompleted: refreshMonitors()

    // --- HEADER + POSITION HINT ---
    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Text {
            text: "Disposição das telas (arraste para posicionar)"
            font.family: Theme.fontFamily
            font.pixelSize: 11
            font.bold: true
            color: Theme.fgDim
        }

        Item { Layout.fillWidth: true }

        Rectangle {
            visible: root.selectedMonitor !== null && !root.selectedMonitor.disabled
            radius: 6
            color: Theme.bgAlt
            border.color: Theme.border
            border.width: 1
            implicitWidth: posBadgeTxt.implicitWidth + 12
            implicitHeight: 20

            Text {
                id: posBadgeTxt
                anchors.centerIn: parent
                text: root.selectedMonitor
                    ? (root.selectedMonitor.name + ": "
                        + (root.isDragging ? root.dragX : root.selectedMonitor.x) + " × "
                        + (root.isDragging ? root.dragY : root.selectedMonitor.y))
                    : ""
                font.family: Theme.fontFamily
                font.pixelSize: 10
                font.bold: true
                color: Theme.cyan
            }
        }
    }

    // --- INTERACTIVE DRAG-AND-DROP CANVAS ---
    Rectangle {
        id: canvasArea
        Layout.fillWidth: true
        implicitHeight: 280
        radius: 14
        color: Theme.bgDark
        border.color: root.isDragging ? Theme.blue : Theme.border
        border.width: 1
        clip: true

        onWidthChanged: {
            if (!root.isDragging) root.recomputeCanvasViewport();
        }
        onHeightChanged: {
            if (!root.isDragging) root.recomputeCanvasViewport();
        }

        // Subtle coordinate crosshair grid lines
        Repeater {
            model: 5
            delegate: Rectangle {
                required property int index
                x: 0
                y: Math.round((canvasArea.height / 6) * (index + 1))
                width: canvasArea.width
                height: 1
                color: Theme.border
                opacity: 0.22
            }
        }

        Repeater {
            model: 7
            delegate: Rectangle {
                required property int index
                x: Math.round((canvasArea.width / 8) * (index + 1))
                y: 0
                width: 1
                height: canvasArea.height
                color: Theme.border
                opacity: 0.22
            }
        }

        // Magnetic snap hairline X
        Rectangle {
            visible: root.isDragging && root.showSnapX
            x: Math.round(root.canvasOriginX + root.snapLogicalX * root.canvasScale)
            y: 0
            width: 1
            height: canvasArea.height
            color: Theme.cyan
            opacity: 0.85
        }

        // Magnetic snap hairline Y
        Rectangle {
            visible: root.isDragging && root.showSnapY
            x: 0
            y: Math.round(root.canvasOriginY + root.snapLogicalY * root.canvasScale)
            width: canvasArea.width
            height: 1
            color: Theme.cyan
            opacity: 0.85
        }

        // Draggable Monitor Tiles (enabled monitors)
        Repeater {
            model: root.monitors

            delegate: Rectangle {
                id: monTile
                required property var modelData
                required property int index

                visible: !modelData.disabled

                readonly property bool isSelected: root.selectedIdx === index
                readonly property bool isBeingDragged: root.draggingIdx === index
                readonly property int logW: root.logicalWidth(modelData)
                readonly property int logH: root.logicalHeight(modelData)

                readonly property int logX: isBeingDragged ? root.dragX : modelData.x
                readonly property int logY: isBeingDragged ? root.dragY : modelData.y

                x: Math.round(root.canvasOriginX + logX * root.canvasScale)
                y: Math.round(root.canvasOriginY + logY * root.canvasScale)
                width: Math.max(64, Math.round(logW * root.canvasScale))
                height: Math.max(44, Math.round(logH * root.canvasScale))
                z: isBeingDragged ? 20 : (isSelected ? 10 : index)

                radius: 10
                color: isBeingDragged
                    ? Theme.surfaceHi
                    : (isSelected ? Theme.surface : (tileDragArea.containsMouse ? Theme.bgAlt : Theme.bg))
                border.color: isBeingDragged
                    ? Theme.cyan
                    : (isSelected ? Theme.blue : Theme.border)
                border.width: (isSelected || isBeingDragged) ? 2 : 1

                Behavior on color { ColorAnimation { duration: 100 } }

                // Top bezel accent bar inside monitor preview
                Rectangle {
                    anchors.top: parent.top
                    anchors.topMargin: 5
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(28, parent.width * 0.3)
                    height: 3
                    radius: 1.5
                    color: monTile.isSelected ? Theme.blue : Theme.fgDim
                    opacity: 0.75
                }

                ColumnLayout {
                    anchors.centerIn: parent
                    width: parent.width - 10
                    spacing: 2

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: monTile.modelData.name
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.bold: true
                        color: monTile.isSelected ? Theme.blue : Theme.fg
                        elide: Text.ElideRight
                    }

                    Text {
                        visible: monTile.height >= 64
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: monTile.modelData.model
                        font.family: Theme.fontFamily
                        font.pixelSize: 9
                        color: Theme.fgMuted
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: monTile.modelData.width + "×" + monTile.modelData.height + " · " + Math.round(parseFloat(monTile.modelData.refresh)) + "Hz"
                            + (root.isHdrPreset(monTile.modelData.cm) ? " · HDR" : "")
                        font.family: Theme.fontFamily
                        font.pixelSize: 9
                        font.bold: true
                        color: root.isHdrPreset(monTile.modelData.cm) ? Theme.yellow : Theme.fgDim
                        elide: Text.ElideRight
                    }
                }

                MouseArea {
                    id: tileDragArea
                    anchors.fill: parent
                    hoverEnabled: true
                    preventStealing: true
                    cursorShape: pressed
                        ? Qt.ClosedHandCursor
                        : (root.enabledCount > 1 ? Qt.OpenHandCursor : Qt.PointingHandCursor)

                    property real startCanvasX: 0
                    property real startCanvasY: 0
                    property int startMonX: 0
                    property int startMonY: 0

                    onPressed: (mouse) => {
                        root.selectedIdx = monTile.index;
                        if (root.enabledCount <= 1) return;
                        const pt = tileDragArea.mapToItem(canvasArea, mouse.x, mouse.y);
                        startCanvasX = pt.x;
                        startCanvasY = pt.y;
                        startMonX = monTile.modelData.x;
                        startMonY = monTile.modelData.y;
                        root.dragX = startMonX;
                        root.dragY = startMonY;
                        root.draggingIdx = monTile.index;
                    }

                    onPositionChanged: (mouse) => {
                        if (!pressed || root.draggingIdx !== monTile.index) return;
                        const pt = tileDragArea.mapToItem(canvasArea, mouse.x, mouse.y);
                        const dx = (pt.x - startCanvasX) / root.canvasScale;
                        const dy = (pt.y - startCanvasY) / root.canvasScale;
                        const rawX = Math.max(-12000, Math.min(16000, Math.round(startMonX + dx)));
                        const rawY = Math.max(-8000, Math.min(12000, Math.round(startMonY + dy)));

                        const snapped = root.snapPosition(monTile.index, rawX, rawY);
                        root.dragX = snapped.x;
                        root.dragY = snapped.y;
                    }

                    onReleased: {
                        if (root.draggingIdx === monTile.index) {
                            const idx = monTile.index;
                            root.draggingIdx = -1;
                            root.showSnapX = false;
                            root.showSnapY = false;

                            const next = root.cloneMonitors();
                            if (next[idx].x !== root.dragX || next[idx].y !== root.dragY) {
                                next[idx].x = root.dragX;
                                next[idx].y = root.dragY;
                                root.settleMonitorInList(next, idx);
                                root.monitors = next;
                                root.dirty = true;
                                root.statusMessage = "";
                            }
                            root.recomputeCanvasViewport();
                        }
                    }

                    onCanceled: {
                        root.draggingIdx = -1;
                        root.showSnapX = false;
                        root.showSnapY = false;
                        root.recomputeCanvasViewport();
                    }
                }
            }
        }
    }

    // --- QUICK ALIGNMENT ROW (for multi-monitor setups) ---
    RowLayout {
        visible: root.enabledCount > 1
        Layout.fillWidth: true
        spacing: 6

        Repeater {
            model: [
                { id: "swap",   icon: "󰓡", label: "Inverter lados" },
                { id: "top",    icon: "󰘞", label: "Alinhar topo" },
                { id: "center", icon: "󰘠", label: "Centralizar Y" },
                { id: "bottom", icon: "󰘟", label: "Alinhar base" },
                { id: "stack",  icon: "󰘢", label: "Empilhar" }
            ]

            delegate: Rectangle {
                id: alignPill
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: 28
                radius: 8
                color: alignMouse.containsMouse ? Theme.surfaceHi : Theme.bgDark
                border.color: Theme.border
                border.width: 1

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 5

                    Text {
                        text: alignPill.modelData.icon
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        color: Theme.blue
                    }

                    Text {
                        text: alignPill.modelData.label
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        font.bold: true
                        color: Theme.fgMuted
                    }
                }

                MouseArea {
                    id: alignMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: alignPill.modelData.id === "stack"
                        ? root.stackVertical()
                        : root.alignHorizontal(alignPill.modelData.id)
                }
            }
        }
    }

    // --- ACTION BAR (Apply / Reload / Default) ---
    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Text {
            visible: root.dirty || root.statusMessage.length > 0
            text: root.dirty ? "󰀦 Alterações não aplicadas" : root.statusMessage
            font.family: Theme.fontFamily
            font.pixelSize: 11
            font.bold: true
            color: root.dirty ? Theme.yellow : (root.statusOk ? Theme.green : Theme.red)
        }

        Item { Layout.fillWidth: true }

        // Reload current state from Hyprland
        Rectangle {
            implicitWidth: reloadRow.implicitWidth + 18
            implicitHeight: 32
            radius: 9
            color: reloadMouse.containsMouse ? Theme.surfaceHi : Theme.bgAlt
            border.color: Theme.border
            border.width: 1

            RowLayout {
                id: reloadRow
                anchors.centerIn: parent
                spacing: 5

                Text {
                    text: "󰑐 Atualizar"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.fgMuted
                }
            }

            MouseArea {
                id: reloadMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.statusMessage = "";
                    root.refreshMonitors();
                }
            }
        }

        // Restore default monitors.lua
        Rectangle {
            implicitWidth: defRow.implicitWidth + 18
            implicitHeight: 32
            radius: 9
            color: defMouse.containsMouse ? Theme.surfaceHi : Theme.bgAlt
            border.color: Theme.border
            border.width: 1

            RowLayout {
                id: defRow
                anchors.centerIn: parent
                spacing: 5

                Text {
                    text: "󰦛 Padrão"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.fgMuted
                }
            }

            MouseArea {
                id: defMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.resetMonitorDefaults()
            }
        }

        // Apply button
        Rectangle {
            implicitWidth: applyRow.implicitWidth + 22
            implicitHeight: 32
            radius: 9
            color: root.dirty
                ? (applyMouse.containsMouse ? Qt.lighter(Theme.blue, 1.08) : Theme.blue)
                : (applyMouse.containsMouse ? Theme.surfaceHi : Theme.surface)
            border.color: root.dirty ? Theme.blue : Theme.border
            border.width: 1

            Behavior on color { ColorAnimation { duration: 120 } }

            RowLayout {
                id: applyRow
                anchors.centerIn: parent
                spacing: 6

                Text {
                    text: "󰄬 Aplicar monitores"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                    color: root.dirty ? Theme.bgDark : Theme.fg
                }
            }

            MouseArea {
                id: applyMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.applyChanges()
            }
        }
    }

    // --- MONITOR SELECTOR PILLS ---
    RowLayout {
        visible: root.monitors.length > 1
        Layout.fillWidth: true
        spacing: 8

        Repeater {
            model: root.monitors

            delegate: Rectangle {
                id: selTab
                required property var modelData
                required property int index
                readonly property bool active: root.selectedIdx === index

                Layout.fillWidth: true
                implicitHeight: 38
                radius: 10
                color: active ? Theme.surface : (selTabMouse.containsMouse ? Theme.bgAlt : Theme.bgDark)
                border.color: active ? Theme.blue : Theme.border
                border.width: active ? 2 : 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 8

                    Text {
                        text: selTab.modelData.disabled ? "󰶐" : "󰍹"
                        font.family: Theme.fontFamily
                        font.pixelSize: 15
                        color: selTab.modelData.disabled ? Theme.fgDim : (selTab.active ? Theme.blue : Theme.fgMuted)
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        Text {
                            Layout.fillWidth: true
                            text: selTab.modelData.name + " · " + selTab.modelData.model
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.bold: selTab.active
                            color: selTab.modelData.disabled ? Theme.fgDim : Theme.fg
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            text: selTab.modelData.disabled
                                ? "Desativado"
                                : (selTab.modelData.width + "×" + selTab.modelData.height + " @ " + root.formatHz(selTab.modelData.refresh))
                            font.family: Theme.fontFamily
                            font.pixelSize: 9
                            color: Theme.fgDim
                            elide: Text.ElideRight
                        }
                    }
                }

                MouseArea {
                    id: selTabMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.selectedIdx = selTab.index
                }
            }
        }
    }

    // --- SELECTED MONITOR SETTINGS ---
    ColumnLayout {
        visible: root.selectedMonitor !== null
        Layout.fillWidth: true
        spacing: 10

        // Enable / Disable toggle (only when >1 monitor exists)
        Rectangle {
            visible: root.monitors.length > 1
            Layout.fillWidth: true
            implicitHeight: 44
            radius: 10
            color: Theme.bgDark
            border.color: Theme.border
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 10

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    Text {
                        text: "Monitor ativo (" + (root.selectedMonitor ? root.selectedMonitor.name : "") + ")"
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        color: Theme.fg
                    }

                    Text {
                        text: root.selectedMonitor ? root.selectedMonitor.model : ""
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        color: Theme.fgDim
                    }
                }

                Rectangle {
                    id: enTrack
                    readonly property bool isOn: root.selectedMonitor ? !root.selectedMonitor.disabled : true
                    readonly property bool canToggleOff: root.enabledCount > 1 || !isOn

                    implicitWidth: 38
                    implicitHeight: 20
                    radius: 10
                    opacity: canToggleOff ? 1.0 : 0.45
                    color: isOn ? Theme.blue : Theme.surface

                    Rectangle {
                        width: 16
                        height: 16
                        radius: 8
                        y: 2
                        x: enTrack.isOn ? 20 : 2
                        color: enTrack.isOn ? Theme.bgDark : Theme.fgMuted
                        Behavior on x { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: enTrack.canToggleOff ? Qt.PointingHandCursor : Qt.ForbiddenCursor
                        onClicked: {
                            if (!enTrack.canToggleOff || !root.selectedMonitor) return;
                            const turningOn = root.selectedMonitor.disabled;
                            root.updateSelectedMonitor((m) => {
                                m.disabled = !m.disabled;
                                if (turningOn) {
                                    // Place to the right of existing enabled monitors
                                    let maxRight = 0;
                                    for (let i = 0; i < root.monitors.length; i++) {
                                        if (i !== root.selectedIdx && !root.monitors[i].disabled) {
                                            const r = root.monitors[i].x + root.logicalWidth(root.monitors[i]);
                                            if (r > maxRight) maxRight = r;
                                        }
                                    }
                                    m.x = maxRight;
                                    m.y = 0;
                                }
                            }, true);
                        }
                    }
                }
            }
        }

        // Detailed controls when selected monitor is enabled
        ColumnLayout {
            visible: root.selectedMonitor !== null && !root.selectedMonitor.disabled
            Layout.fillWidth: true
            spacing: 10

            // --- RESOLUÇÃO ---
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6

                Text {
                    text: "Resolução"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                    color: Theme.fgDim
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: root.selectedMonitor ? root.selectedMonitor.resolutions : []

                        delegate: Rectangle {
                            id: resChip
                            required property var modelData
                            readonly property bool chosen: root.selectedMonitor !== null
                                && root.selectedMonitor.width === modelData.w
                                && root.selectedMonitor.height === modelData.h

                            implicitWidth: resChipTxt.implicitWidth + 20
                            implicitHeight: 30
                            radius: 8
                            color: chosen ? Theme.blue : (resMouse.containsMouse ? Theme.surfaceHi : Theme.bgDark)
                            border.color: chosen ? Theme.blue : Theme.border
                            border.width: 1

                            Text {
                                id: resChipTxt
                                anchors.centerIn: parent
                                text: resChip.modelData.w + " × " + resChip.modelData.h
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.bold: resChip.chosen
                                color: resChip.chosen ? Theme.bgDark : Theme.fg
                            }

                            MouseArea {
                                id: resMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.updateSelectedMonitor((m) => {
                                        m.width = resChip.modelData.w;
                                        m.height = resChip.modelData.h;
                                        m.refresh = root.pickBestRate(resChip.modelData.rates, parseFloat(m.refresh));
                                    }, true);
                                }
                            }
                        }
                    }
                }
            }

            // --- TAXA DE ATUALIZAÇÃO ---
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6

                Text {
                    text: "Taxa de atualização (Refresh Rate)"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                    color: Theme.fgDim
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: root.currentRatesFor(root.selectedMonitor)

                        delegate: Rectangle {
                            id: hzChip
                            required property string modelData
                            readonly property bool chosen: root.selectedMonitor !== null
                                && Math.abs(parseFloat(root.selectedMonitor.refresh) - parseFloat(modelData)) < 0.03

                            implicitWidth: hzChipTxt.implicitWidth + 20
                            implicitHeight: 30
                            radius: 8
                            color: chosen ? Theme.purple : (hzMouse.containsMouse ? Theme.surfaceHi : Theme.bgDark)
                            border.color: chosen ? Theme.purple : Theme.border
                            border.width: 1

                            Text {
                                id: hzChipTxt
                                anchors.centerIn: parent
                                text: root.formatHz(hzChip.modelData)
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.bold: hzChip.chosen
                                color: hzChip.chosen ? Theme.bgDark : Theme.fg
                            }

                            MouseArea {
                                id: hzMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.updateSelectedMonitor((m) => {
                                        m.refresh = hzChip.modelData;
                                    }, false);
                                }
                            }
                        }
                    }
                }
            }

            // --- ESCALA ---
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6

                Text {
                    text: "Escala de interface"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                    color: Theme.fgDim
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: root.scaleOptions

                        delegate: Rectangle {
                            id: scChip
                            required property var modelData
                            readonly property bool chosen: root.selectedMonitor !== null
                                && Math.abs((root.selectedMonitor.scale || 1.0) - modelData.val) < 0.03

                            Layout.fillWidth: true
                            implicitHeight: 30
                            radius: 8
                            color: chosen ? Theme.blue : (scMouse.containsMouse ? Theme.surfaceHi : Theme.bgDark)
                            border.color: chosen ? Theme.blue : Theme.border
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: scChip.modelData.label
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.bold: scChip.chosen
                                color: scChip.chosen ? Theme.bgDark : Theme.fg
                            }

                            MouseArea {
                                id: scMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.updateSelectedMonitor((m) => {
                                        m.scale = scChip.modelData.val;
                                    }, true);
                                }
                            }
                        }
                    }
                }
            }

            // --- ORIENTAÇÃO / ROTAÇÃO ---
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6

                Text {
                    text: "Rotação"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                    color: Theme.fgDim
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: root.transformOptions

                        delegate: Rectangle {
                            id: trChip
                            required property var modelData
                            readonly property bool chosen: root.selectedMonitor !== null
                                && (root.selectedMonitor.transform || 0) === modelData.val

                            Layout.fillWidth: true
                            implicitHeight: 30
                            radius: 8
                            color: chosen ? Theme.blue : (trMouse.containsMouse ? Theme.surfaceHi : Theme.bgDark)
                            border.color: chosen ? Theme.blue : Theme.border
                            border.width: 1

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 5

                                Text {
                                    text: trChip.modelData.icon
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 12
                                    color: trChip.chosen ? Theme.bgDark : Theme.fgMuted
                                }

                                Text {
                                    text: trChip.modelData.label
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    font.bold: trChip.chosen
                                    color: trChip.chosen ? Theme.bgDark : Theme.fg
                                }
                            }

                            MouseArea {
                                id: trMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.updateSelectedMonitor((m) => {
                                        m.transform = trChip.modelData.val;
                                    }, true);
                                }
                            }
                        }
                    }
                }
            }

            // --- ADAPTIVE SYNC (VRR / FREESYNC) ---
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        text: "Adaptive Sync (VRR / FreeSync)"
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.bold: true
                        color: Theme.fgDim
                    }

                    Text {
                        visible: root.selectedMonitor !== null && root.selectedMonitor.vrrCapable
                        text: "· Compatível"
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        font.bold: true
                        color: Theme.green
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: root.vrrOptions

                        delegate: Rectangle {
                            id: vrrChip
                            required property var modelData
                            readonly property bool chosen: root.selectedMonitor !== null
                                && (root.selectedMonitor.vrr || 0) === modelData.val

                            Layout.fillWidth: true
                            implicitHeight: 30
                            radius: 8
                            color: chosen ? Theme.cyan : (vrrMouse.containsMouse ? Theme.surfaceHi : Theme.bgDark)
                            border.color: chosen ? Theme.cyan : Theme.border
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: vrrChip.modelData.label
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.bold: vrrChip.chosen
                                color: vrrChip.chosen ? Theme.bgDark : Theme.fg
                            }

                            MouseArea {
                                id: vrrMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.updateSelectedMonitor((m) => {
                                        m.vrr = vrrChip.modelData.val;
                                    }, false);
                                }
                            }
                        }
                    }
                }
            }

            // --- HDR & GERENCIAMENTO DE CORES (exibido apenas se o monitor suportar HDR) ---
            Rectangle {
                visible: root.selectedMonitor !== null
                    && (root.selectedMonitor.hdrCapable || root.isHdrPreset(root.selectedMonitor.cm))
                Layout.fillWidth: true
                implicitHeight: hdrCol.implicitHeight + 24
                radius: 12
                color: Theme.bgDark
                border.color: (root.selectedMonitor && root.isHdrPreset(root.selectedMonitor.cm)) ? Theme.yellow : Theme.border
                border.width: 1

                ColumnLayout {
                    id: hdrCol
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        margins: 12
                    }
                    spacing: 10

                    // Top HDR toggle row
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Text {
                            text: "󰃠"
                            font.family: Theme.fontFamily
                            font.pixelSize: 18
                            color: (root.selectedMonitor && root.isHdrPreset(root.selectedMonitor.cm)) ? Theme.yellow : Theme.fgMuted
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            RowLayout {
                                spacing: 6

                                Text {
                                    text: "High Dynamic Range (HDR)"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.fg
                                }

                                Text {
                                    text: (root.selectedMonitor && root.selectedMonitor.bt2020Capable)
                                        ? "· HDR10 / BT.2020"
                                        : "· Suportado"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Theme.green
                                }
                            }

                            Text {
                                text: (root.selectedMonitor && root.isHdrPreset(root.selectedMonitor.cm))
                                    ? "Ativo em 10-bit · ajuste brilho/saturação SDR abaixo"
                                    : "Ativa saída HDR 10-bit e mapeamento de tom para desktop SDR"
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                color: Theme.fgDim
                            }
                        }

                        // Quick HDR master switch
                        Rectangle {
                            id: hdrSwitch
                            readonly property bool isOn: root.selectedMonitor !== null && root.isHdrPreset(root.selectedMonitor.cm)
                            implicitWidth: 38
                            implicitHeight: 20
                            radius: 10
                            color: isOn ? Theme.yellow : Theme.surface

                            Rectangle {
                                width: 16
                                height: 16
                                radius: 8
                                y: 2
                                x: hdrSwitch.isOn ? 20 : 2
                                color: hdrSwitch.isOn ? Theme.bgDark : Theme.fgMuted
                                Behavior on x { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.updateSelectedMonitor((m) => {
                                        if (root.isHdrPreset(m.cm)) {
                                            m.cm = "srgb";
                                            m.bitdepth = 8;
                                        } else {
                                            m.cm = "hdr";
                                            m.bitdepth = 10;
                                        }
                                    }, false);
                                }
                            }
                        }
                    }

                    // Color Management / HDR Mode presets
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 5

                        Text {
                            text: "Perfil de cor / Modo HDR"
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            font.bold: true
                            color: Theme.fgDim
                        }

                        Flow {
                            Layout.fillWidth: true
                            spacing: 6

                            Repeater {
                                model: root.cmOptions

                                delegate: Rectangle {
                                    id: cmChip
                                    required property var modelData
                                    readonly property bool chosen: root.selectedMonitor !== null
                                        && (root.selectedMonitor.cm || "srgb") === modelData.val

                                    implicitWidth: cmChipTxt.implicitWidth + 18
                                    implicitHeight: 28
                                    radius: 8
                                    color: chosen
                                        ? (modelData.hdr ? Theme.yellow : Theme.blue)
                                        : (cmMouse.containsMouse ? Theme.surfaceHi : Theme.bgAlt)
                                    border.color: chosen
                                        ? (modelData.hdr ? Theme.yellow : Theme.blue)
                                        : Theme.border
                                    border.width: 1

                                    Text {
                                        id: cmChipTxt
                                        anchors.centerIn: parent
                                        text: cmChip.modelData.label
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 11
                                        font.bold: cmChip.chosen
                                        color: cmChip.chosen ? Theme.bgDark : Theme.fg
                                    }

                                    MouseArea {
                                        id: cmMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.updateSelectedMonitor((m) => {
                                                m.cm = cmChip.modelData.val;
                                                m.bitdepth = (cmChip.modelData.val === "srgb") ? 8 : 10;
                                            }, false);
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Bitdepth selector (8-bit / 10-bit)
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 5

                        Text {
                            text: "Profundidade de cor (Bitdepth)"
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            font.bold: true
                            color: Theme.fgDim
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Repeater {
                                model: root.bitdepthOptions

                                delegate: Rectangle {
                                    id: bdChip
                                    required property var modelData
                                    readonly property bool hdrForced10: root.selectedMonitor !== null
                                        && root.isHdrPreset(root.selectedMonitor.cm)
                                        && modelData.val === 8
                                    readonly property bool chosen: root.selectedMonitor !== null
                                        && (root.selectedMonitor.bitdepth || 8) === modelData.val

                                    Layout.fillWidth: true
                                    implicitHeight: 28
                                    radius: 8
                                    opacity: hdrForced10 ? 0.45 : 1.0
                                    color: chosen ? Theme.purple : (bdMouse.containsMouse && !hdrForced10 ? Theme.surfaceHi : Theme.bgAlt)
                                    border.color: chosen ? Theme.purple : Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: bdChip.modelData.label
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 11
                                        font.bold: bdChip.chosen
                                        color: bdChip.chosen ? Theme.bgDark : Theme.fg
                                    }

                                    MouseArea {
                                        id: bdMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: bdChip.hdrForced10 ? Qt.ForbiddenCursor : Qt.PointingHandCursor
                                        onClicked: {
                                            if (bdChip.hdrForced10) return;
                                            root.updateSelectedMonitor((m) => {
                                                m.bitdepth = bdChip.modelData.val;
                                            }, false);
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // SDR Brightness & Saturation sliders (active when HDR10 / HDR EDID is selected)
                    ColumnLayout {
                        visible: root.selectedMonitor !== null && root.isHdrPreset(root.selectedMonitor.cm)
                        Layout.fillWidth: true
                        spacing: 8

                        // SDR Brightness (0.50 .. 2.00)
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4

                            RowLayout {
                                Layout.fillWidth: true

                                Text {
                                    text: "Brilho de apps SDR em HDR"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Theme.fgMuted
                                }

                                Item { Layout.fillWidth: true }

                                Text {
                                    text: root.selectedMonitor
                                        ? (Math.round((root.selectedMonitor.sdrBrightness || 1.0) * 100) + "%")
                                        : "100%"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Theme.yellow

                                    MouseArea {
                                        anchors.fill: parent
                                        anchors.margins: -4
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.updateSelectedMonitor((m) => { m.sdrBrightness = 1.0; }, false);
                                        }
                                    }
                                }
                            }

                            Item {
                                id: sdrBriTrack
                                Layout.fillWidth: true
                                implicitHeight: 18

                                function applyX(mx) {
                                    const ratio = Math.max(0, Math.min(1, mx / Math.max(1, width)));
                                    const raw = 0.50 + ratio * 1.50;
                                    const stepped = Math.round(raw * 20) / 20;
                                    root.updateSelectedMonitor((m) => {
                                        m.sdrBrightness = Number(stepped.toFixed(2));
                                    }, false);
                                }

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width
                                    height: 6
                                    radius: 3
                                    color: Theme.bgAlt

                                    Rectangle {
                                        readonly property real frac: root.selectedMonitor
                                            ? Math.max(0, Math.min(1, ((root.selectedMonitor.sdrBrightness || 1.0) - 0.50) / 1.50))
                                            : 0.333
                                        width: parent.width * frac
                                        height: parent.height
                                        radius: 3
                                        color: Theme.yellow
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    preventStealing: true
                                    cursorShape: Qt.PointingHandCursor
                                    onPressed: (ev) => sdrBriTrack.applyX(ev.x)
                                    onPositionChanged: (ev) => { if (pressed) sdrBriTrack.applyX(ev.x); }
                                }
                            }
                        }

                        // SDR Saturation (0.50 .. 1.50)
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4

                            RowLayout {
                                Layout.fillWidth: true

                                Text {
                                    text: "Saturação de apps SDR em HDR"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Theme.fgMuted
                                }

                                Item { Layout.fillWidth: true }

                                Text {
                                    text: root.selectedMonitor
                                        ? (Math.round((root.selectedMonitor.sdrSaturation || 1.0) * 100) + "%")
                                        : "100%"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Theme.cyan

                                    MouseArea {
                                        anchors.fill: parent
                                        anchors.margins: -4
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.updateSelectedMonitor((m) => { m.sdrSaturation = 1.0; }, false);
                                        }
                                    }
                                }
                            }

                            Item {
                                id: sdrSatTrack
                                Layout.fillWidth: true
                                implicitHeight: 18

                                function applyX(mx) {
                                    const ratio = Math.max(0, Math.min(1, mx / Math.max(1, width)));
                                    const raw = 0.50 + ratio * 1.00;
                                    const stepped = Math.round(raw * 20) / 20;
                                    root.updateSelectedMonitor((m) => {
                                        m.sdrSaturation = Number(stepped.toFixed(2));
                                    }, false);
                                }

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width
                                    height: 6
                                    radius: 3
                                    color: Theme.bgAlt

                                    Rectangle {
                                        readonly property real frac: root.selectedMonitor
                                            ? Math.max(0, Math.min(1, ((root.selectedMonitor.sdrSaturation || 1.0) - 0.50) / 1.00))
                                            : 0.5
                                        width: parent.width * frac
                                        height: parent.height
                                        radius: 3
                                        color: Theme.cyan
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    preventStealing: true
                                    cursorShape: Qt.PointingHandCursor
                                    onPressed: (ev) => sdrSatTrack.applyX(ev.x)
                                    onPositionChanged: (ev) => { if (pressed) sdrSatTrack.applyX(ev.x); }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
