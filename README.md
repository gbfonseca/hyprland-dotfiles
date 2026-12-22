# Dotfiles — Hyprland + Quickshell

> **Language:** English | [Português (BR)](README.pt-BR.md)

Modular, lightweight, custom desktop setup for **Hyprland (Lua API — v0.57+)** and **Quickshell**, managed with **GNU Stow** on CachyOS / Arch Linux.

## Features

- **Modular Hyprland Lua config** with live synchronization of colors, gaps, borders, blur, and animations.
- **3 switchable bar layouts** (`Floating`, `Unified`, and `Vertical`), toggled live from the Settings UI.
- **Multi-theme system + Static & Live Wallpapers** (`.mp4`, `.webm`, `.mkv`, `.mov`, `.gif`, and static images via hardware-accelerated `QtMultimedia`, with cached video thumbnails, automatic pause during fullscreen apps / Gaming Mode, optional audio, and dynamic Material-You palette extraction in 3 modes: `Tonal`, `Vibrant`, and `Neutral`), synced live across Quickshell, Hyprland, Kitty (`SIGUSR1` live reload), Qt6/KDE (Dolphin), and GTK3/GTK4.
- **Native App Launcher** with smooth animations, ranked search, and app icons via `DesktopEntries`.
- **Unified Right Sidebar** with two tabs:
  - **Panel:** PipeWire volume slider, Quick Toggles (Wi-Fi, Bluetooth, Power Profile, DND, Blur, Animations), notification history, Calendar, persistent To-Do list, and Timer.
  - **AI Chat:** real-time token streaming with **Antigravity CLI (`agy`)** (no API key required) and local **Ollama**, cross-provider context preservation, Markdown rendering, and multi-language code syntax highlighting with line numbers and one-click copy.
- **MPRIS Media Player + Synced Lyrics** (`lrclib.net` with local cache).
- **Native toast notifications**, **floating volume OSD**, **Power/Session menu**, **`hyprlock`**, and **`greetd` + `regreet`** login.
- **Live Settings GUI (`Super + I`)** covering Themes, Wallpaper, Bar, Hyprland, Launcher, Power/Idle, Network (NetworkManager Wi-Fi: scan, connect with password, forget) and Bluetooth (pair, connect, battery) — both tabs only appear when the machine has the hardware —, PipeWire Audio switching, and interactive drag-and-drop Monitor layout (resolution, refresh rate, scale, rotation, VRR, and HDR10 / 10-bit color management) — persisted under `~/.local/state/dotfiles-theme/` so the Git repository stays clean.

## Structure

```text
dotfiles/
├── install.sh   # Automated installer (deps check, conflict backup, stow, theme init)
├── hypr/        # ~/.config/hypr/ (modular Hyprland Lua config + hyprlock)
├── quickshell/  # ~/.config/quickshell/ (complete modular QML desktop shell)
├── kitty/       # ~/.config/kitty/ (terminal config with live theme sync)
├── fuzzel/      # ~/.config/fuzzel/ (optional fallback launcher)
└── system/
    └── greetd/  # Templates for /etc/greetd/ (greetd + regreet on Hyprland)
```

## Dependencies

```bash
sudo pacman -S --needed hyprland uwsm quickshell kitty fuzzel stow hyprlock hypridle greetd greetd-regreet grim slurp wl-clipboard cliphist jq hyprpicker wireplumber networkmanager brightnessctl python-pillow ffmpeg qt6-multimedia qt6-multimedia-ffmpeg zenity power-profiles-daemon ttf-meslo-nerd qt6ct breeze-icons
```

Optional (for the AI Chat tab):
- **Antigravity CLI (`agy`)** and/or **Ollama** (`ollama`)

## Installation

### Quick Install (`install.sh` — Recommended)

Automatically checks missing Arch/CachyOS packages, backs up any conflicting `~/.config/{hypr,quickshell,kitty,fuzzel}` folders to `~/.config-backup/<timestamp>/`, links all packages via GNU Stow into `$HOME` (regardless of where the repo was cloned), and initializes the active theme state:

```bash
git clone https://github.com/gbfonseca/hyprland-dotfiles.git ~/dotfiles
cd ~/dotfiles
./install.sh
```

Options:
- `./install.sh --no-deps` — skip `pacman` dependency installation
- `./install.sh --greetd` — also install and enable `/etc/greetd` (`greetd` + `regreet`)

### Manual GNU Stow

```bash
stow -v -R -d ~/dotfiles -t "$HOME" hypr quickshell kitty fuzzel
```

To remove the symlinks:

```bash
stow -D -d ~/dotfiles -t "$HOME" hypr quickshell kitty fuzzel
```

### Login Manager (`greetd` + `regreet`)

Run `./install.sh --greetd`, or manually:

```bash
sudo cp ~/dotfiles/system/greetd/{config.toml,hyprland.lua,regreet.toml,regreet.css} /etc/greetd/
printf '/usr/bin/start-hyprland\n' | sudo tee /etc/greetd/environments >/dev/null
sudo systemctl enable --force greetd.service
```

## Keybindings

| Shortcut | Action |
| --- | --- |
| `Super + Enter` | Terminal (`kitty`) |
| `Super + Space` | App Launcher (`quickshell ipc call launcher toggle`) |
| `Super + V` | Clipboard history (`quickshell ipc call clipboard toggle`) |
| `Super + I` / `Super + ,` | Settings UI (`quickshell ipc call settings toggle`) |
| `Super + Shift + T` | Quick Theme Picker (`quickshell ipc call theme toggle`) |
| `Super + N` | Right Sidebar (Quick Toggles, Notifications, Calendar, To-Do, Timer) |
| `Super + A` | Right Sidebar on AI Chat tab (`agy` / Ollama) |
| `Super + Shift + M` | Media Player (MPRIS) + Synced Lyrics |
| `Super + X` | Session / Power Menu (`quickshell ipc call power toggle`) |
| `Super + L` | Lock screen (`hyprlock`) |
| `Super + Q` | Close active window |
| `Super + F` / `Super + M` | Fullscreen / Maximize |
| `Super + Shift + V` | Toggle floating |
| `Super + 1..0` | Switch workspace (`1–5` primary, `6–10` secondary) |
| `Ctrl + Alt + Left / Right` | Previous / Next workspace on current monitor |
| `Super + Shift + 1..0` | Move window to workspace |
| `Super + S` / `Super + Shift + S` | Scratchpad (special workspace) |
| `Print` / `Super + Print` | Region / Fullscreen screenshot to clipboard |
| `Super + P` | Color picker (`hyprpicker`) |
| `Super + Shift + R` | Reload Quickshell |
