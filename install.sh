#!/usr/bin/env bash
# Dotfiles Installer — Hyprland (Lua v0.57+) + Quickshell + Kitty + Fuzzel
# Safely backs up existing ~/.config conflicts, stows packages into $HOME,
# initializes theme state, and optionally configures greetd + regreet.

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STOW_PACKAGES=(hypr quickshell kitty fuzzel)

INSTALL_DEPS=true
INSTALL_GREETD=false

usage() {
    cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Options:
  --no-deps   Skip Arch/CachyOS package installation via pacman
  --greetd    Also install /etc/greetd (greetd + regreet) login manager templates
  -h, --help  Show this help message
EOF
}

for arg in "$@"; do
    case "$arg" in
        --no-deps) INSTALL_DEPS=false ;;
        --greetd)  INSTALL_GREETD=true ;;
        -h|--help) usage; exit 0 ;;
        *)
            echo "[!] Unknown option: $arg" >&2
            usage >&2
            exit 1
            ;;
    esac
done

info() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m[OK]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[!]\033[0m %s\n' "$*"; }

# 1. Dependencies (Arch Linux / CachyOS)
REQUIRED_PKGS=(
    hyprland
    uwsm
    quickshell
    kitty
    fuzzel
    stow
    hyprlock
    hypridle
    grim
    slurp
    wl-clipboard
    cliphist
    jq
    hyprpicker
    wireplumber
    bluez
    bluez-utils
    bluez-tools
    networkmanager
    brightnessctl
    python
    python-pillow
    ffmpeg
    qt6-multimedia
    qt6-multimedia-ffmpeg
    zenity
    power-profiles-daemon
    ttf-meslo-nerd
    qt6ct
    breeze-icons
)

if $INSTALL_GREETD; then
    REQUIRED_PKGS+=(greetd greetd-regreet)
fi

if $INSTALL_DEPS; then
    if command -v pacman >/dev/null 2>&1; then
        mapfile -t MISSING_PKGS < <(pacman -T "${REQUIRED_PKGS[@]}" || true)
        if (( ${#MISSING_PKGS[@]} > 0 )); then
            info "Installing missing packages: ${MISSING_PKGS[*]}"
            sudo pacman -S --needed "${MISSING_PKGS[@]}"
        else
            ok "All required packages are already installed."
        fi
    else
        warn "pacman not found — skipping automatic dependency installation."
    fi
fi

if ! command -v stow >/dev/null 2>&1; then
    echo "[ERROR] GNU Stow ('stow') is required but not installed." >&2
    exit 1
fi

# 2. Backup conflicting directories/files in ~/.config before stowing
mkdir -p "$HOME/.config" "$HOME/.local/share/wallpapers" "$HOME/.local/state/dotfiles-theme"

TIMESTAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_DIR="$HOME/.config-backup/$TIMESTAMP"
BACKED_UP=false

for pkg in "${STOW_PACKAGES[@]}"; do
    target="$HOME/.config/$pkg"
    expected_src="$REPO_DIR/$pkg/.config/$pkg"

    if [[ -L "$target" ]]; then
        resolved="$(readlink -f "$target" || true)"
        expected_resolved="$(readlink -f "$expected_src" || true)"
        if [[ -n "$resolved" && "$resolved" == "$expected_resolved" ]]; then
            continue
        fi
    fi

    if [[ -e "$target" || -L "$target" ]]; then
        mkdir -p "$BACKUP_DIR"
        info "Backing up existing $target -> $BACKUP_DIR/$pkg"
        mv "$target" "$BACKUP_DIR/$pkg"
        BACKED_UP=true
    fi
done

if $BACKED_UP; then
    ok "Previous configs backed up at: $BACKUP_DIR"
fi

# 3. Apply symlinks via GNU Stow (explicitly targeting $HOME regardless of clone location)
info "Linking packages (${STOW_PACKAGES[*]}) into $HOME..."
stow -v -R -d "$REPO_DIR" -t "$HOME" "${STOW_PACKAGES[@]}"
ok "Dotfiles symlinked successfully."

# 4. Initialize theme palette state (Hyprland, Kitty, Qt6/Dolphin, GTK3/4)
APPLY_SCRIPT="$REPO_DIR/quickshell/.config/quickshell/scripts/apply-theme.py"
THEMES_JSON="$REPO_DIR/quickshell/.config/quickshell/themes.json"
STATE_DIR="$HOME/.local/state/dotfiles-theme"

if [[ -f "$APPLY_SCRIPT" && -f "$THEMES_JSON" ]]; then
    info "Initializing active theme palette..."
    python3 - "$APPLY_SCRIPT" "$THEMES_JSON" "$STATE_DIR" <<'PY'
import json
import subprocess
import sys
from pathlib import Path

apply_script = Path(sys.argv[1])
themes_json = Path(sys.argv[2])
state_dir = Path(sys.argv[3])

themes = json.loads(themes_json.read_text(encoding="utf-8"))
cur_file = state_dir / "current"
wall_file = state_dir / "wallpaper-theme.json"
cur_id = cur_file.read_text(encoding="utf-8").strip() if cur_file.is_file() else "tokyo-night"

if cur_id == "wallpaper" and wall_file.is_file():
    chosen = json.loads(wall_file.read_text(encoding="utf-8"))
else:
    chosen = next((t for t in themes if t["id"] == cur_id), themes[0])

subprocess.run(["python3", str(apply_script), json.dumps(chosen), "--no-reload"], check=True)
PY
    ok "Theme state initialized in $STATE_DIR."
fi

# 5. Optional greetd + regreet setup
if $INSTALL_GREETD; then
    info "Configuring /etc/greetd (greetd + regreet)..."
    sudo mkdir -p /etc/greetd
    sudo cp -f "$REPO_DIR/system/greetd/config.toml" /etc/greetd/config.toml
    sudo cp -f "$REPO_DIR/system/greetd/hyprland.lua" /etc/greetd/hyprland.lua
    sudo cp -f "$REPO_DIR/system/greetd/regreet.toml" /etc/greetd/regreet.toml
    sudo cp -f "$REPO_DIR/system/greetd/regreet.css" /etc/greetd/regreet.css
    if [[ ! -f /etc/greetd/environments ]]; then
        printf '/usr/bin/start-hyprland\n' | sudo tee /etc/greetd/environments >/dev/null
    fi
    if [[ ! -f /etc/greetd/wallpaper.jpg ]]; then
        for candidate in \
            "$HOME/.local/share/wallpapers/macos-catalina.jpg" \
            "$HOME/.local/share/wallpapers/"*.jpg \
            "$HOME/.local/share/wallpapers/"*.png \
            /usr/share/hypr/wall0.png; do
            if [[ -f "$candidate" ]]; then
                sudo install -m 0644 "$candidate" /etc/greetd/wallpaper.jpg
                break
            fi
        done
    fi
    if [[ -L /etc/systemd/system/display-manager.service ]]; then
        prev_dm="$(basename "$(readlink /etc/systemd/system/display-manager.service)")"
        if [[ "$prev_dm" != "greetd.service" ]]; then
            info "Replacing previous display manager ($prev_dm) with greetd.service..."
        fi
    fi
    sudo systemctl enable --force greetd.service
    ok "greetd + regreet installed and enabled (effective on next reboot/logout)."
fi

# 6. Live reload if running inside an active Hyprland session
if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] && command -v hyprctl >/dev/null 2>&1; then
    info "Active Hyprland session detected — reloading Hyprland and Quickshell..."
    hyprctl reload >/dev/null 2>&1 || true
    if command -v quickshell >/dev/null 2>&1; then
        if pgrep -x noctalia >/dev/null 2>&1; then
            warn "Detected 'noctalia' running — consider stopping/removing it so it does not overlap Quickshell."
        fi
        quickshell kill >/dev/null 2>&1 || true
        sleep 0.3
        quickshell -d --no-duplicate >/dev/null 2>&1 || true
    fi
    ok "Live session reloaded."
fi

printf '\n'
ok "Installation complete!"
printf '  • Open Settings:       Super + I\n'
printf '  • Configure Monitors:  Super + I -> Monitores -> Aplicar monitores\n'
printf '  • Pick Theme/Wallpaper: Super + Shift + T  or  Super + I -> Wallpaper\n'
