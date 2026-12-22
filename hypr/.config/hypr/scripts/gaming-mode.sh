#!/usr/bin/env bash
# Launch Steam Gaming Mode (Big Picture / Gamepad UI) inside gamescope
# on the primary Quad HD monitor in Hyprland's dedicated `name:gaming` workspace.
#
# Usage:
#   gaming-mode.sh         Start/focus Steam Gaming Mode in gamescope
#   gaming-mode.sh --exit  Close gamescope/Steam Gaming Mode and return to workspace 1

set -euo pipefail

PRIMARY_FALLBACK="DP-3"
WIDTH_FALLBACK=2560
HEIGHT_FALLBACK=1440
REFRESH_FALLBACK=240
GAMING_WS="name:gaming"

notify() {
    if command -v notify-send >/dev/null 2>&1; then
        notify-send -a "Gaming Mode" "$1" "${2:-}" 2>/dev/null || true
    fi
}

if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    cat <<EOF
Usage: $(basename "$0") [--exit]

Starts Steam Gaming Mode (steam -gamepadui) inside gamescope at native
resolution and refresh rate on the primary Quad HD monitor (${PRIMARY_FALLBACK}).
EOF
    exit 0
fi

if [[ "${1:-}" == "--exit" ]]; then
    if pgrep -x steam >/dev/null 2>&1; then
        steam -shutdown >/dev/null 2>&1 || true
    fi
    if pgrep -x gamescope >/dev/null 2>&1; then
        pkill -TERM -x gamescope || true
    fi
    hyprctl dispatch "hl.dsp.focus({ workspace = 1 })" >/dev/null 2>&1 || true
    notify "Gaming Mode encerrado" "Voltando para o workspace 1."
    exit 0
fi

if ! command -v gamescope >/dev/null 2>&1; then
    notify "Erro" "gamescope não encontrado. Instale o pacote 'gamescope'."
    echo "[ERROR] gamescope not found." >&2
    exit 1
fi

if ! command -v steam >/dev/null 2>&1; then
    notify "Erro" "steam não encontrado."
    echo "[ERROR] steam not found." >&2
    exit 1
fi

# Always focus the gaming workspace on the primary Quad HD monitor
# (Hyprland Lua v0.57+ expects Lua dispatcher syntax in `hyprctl dispatch`)
hyprctl dispatch "hl.dsp.focus({ workspace = \"${GAMING_WS}\" })" >/dev/null 2>&1 || true

# If gamescope is already running, just focus its workspace
if pgrep -x gamescope >/dev/null 2>&1; then
    notify "Gaming Mode ativo" "Alternado para o workspace gaming."
    exit 0
fi

# Read primary monitor resolution & refresh rate dynamically from Hyprland
MONITOR="$PRIMARY_FALLBACK"
WIDTH="$WIDTH_FALLBACK"
HEIGHT="$HEIGHT_FALLBACK"
REFRESH="$REFRESH_FALLBACK"

if command -v hyprctl >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
    MON_JSON="$(hyprctl monitors -j 2>/dev/null || true)"
    if [[ -n "$MON_JSON" ]]; then
        PARSED="$(printf '%s' "$MON_JSON" | jq -r --arg pref "$PRIMARY_FALLBACK" '
            (map(select(.name == $pref)) + sort_by(-(.width * .height)))[0]
            | select(. != null)
            | "\(.name) \(.width) \(.height) \((.refreshRate // 240) | round)"
        ' 2>/dev/null || true)"
        if [[ -n "$PARSED" ]]; then
            read -r MONITOR WIDTH HEIGHT REFRESH <<< "$PARSED"
        fi
    fi
fi

# If Steam is already running outside gamescope, shut it down cleanly first
# so `steam -gamepadui` actually starts inside the nested gamescope session.
if pgrep -x steam >/dev/null 2>&1; then
    notify "Gaming Mode" "Reiniciando o Steam dentro do gamescope..."
    steam -shutdown >/dev/null 2>&1 || true
    for _ in $(seq 1 20); do
        if ! pgrep -x steam >/dev/null 2>&1; then
            break
        fi
        sleep 0.5
    done
    # Fallback if Steam is still lingering
    if pgrep -x steam >/dev/null 2>&1; then
        pkill -TERM -x steam || true
        sleep 1
    fi
fi

notify "Gaming Mode" "Iniciando em ${MONITOR} (${WIDTH}x${HEIGHT}@${REFRESH}Hz)..."

# Use Goverlay's MangoHud config (includes Shift_L+F1 toggle_hud) in mangoapp
if [[ -f "$HOME/.config/MangoHud/MangoHud.conf" ]]; then
    export MANGOHUD_CONFIGFILE="$HOME/.config/MangoHud/MangoHud.conf"
fi

# Pin the gamescope window to the gaming workspace and start Steam Gamepad UI
# -e: Steam integration
# -f: fullscreen inside Hyprland
# --force-windows-fullscreen: prevent tiling/sizing quirks for nested games & launchers
# --adaptive-sync: allow VRR when supported
# --mangoapp: enable MangoHud performance overlay integrated with gamescope/Steam UI
exec gamescope \
    -W "$WIDTH" -H "$HEIGHT" \
    -w "$WIDTH" -h "$HEIGHT" \
    -r "$REFRESH" \
    -f -e \
    --force-windows-fullscreen \
    --adaptive-sync \
    --mangoapp \
    -- steam -gamepadui
