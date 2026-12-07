# Dotfiles — Hyprland + Quickshell

> **Language:** English | [Português (BR)](README.pt-BR.md)

Modular, lightweight, custom desktop setup for **Hyprland (Lua API — v0.57+)** and **Quickshell**, managed with **GNU Stow** on CachyOS / Arch Linux.

## Features

- **Modular Hyprland Lua config** with live synchronization of colors, gaps, borders, blur, and animations.
- **3 switchable bar layouts** (`Floating`, `Unified`, and `Vertical`), toggled live from the Settings UI.
- **Multi-theme system + dynamic Wallpaper palette generator** (6 curated palettes + automatic color extraction in 3 modes: `Tonal`, `Vibrant`, and `Neutral`), synced live across Quickshell, Hyprland, Kitty (`SIGUSR1` live reload), Qt6/KDE (Dolphin), and GTK3/GTK4.
- **Native App Launcher** with smooth animations, ranked search, and app icons via `DesktopEntries`.
- **Unified Right Sidebar** with two tabs:
  - **Panel:** PipeWire volume slider, Quick Toggles (Wi-Fi, Bluetooth, Power Profile, DND, Blur, Animations), notification history, Calendar, persistent To-Do list, and Timer.
  - **AI Chat:** real-time token streaming with **Antigravity CLI (`agy`)** (no API key required) and local **Ollama**, cross-provider context preservation, Markdown rendering, and multi-language code syntax highlighting with line numbers and one-click copy.
- **MPRIS Media Player + Synced Lyrics** (`lrclib.net` with local cache).
- **Native toast notifications**, **floating volume OSD**, **Power/Session menu**, **`hyprlock`**, and **`greetd` + `regreet`** login.
- **Live Settings GUI (`Super + I`)** covering Themes, Wallpaper, Bar, Hyprland, Launcher, Power/Idle, PipeWire Audio switching, and interactive drag-and-drop Monitor layout (resolution, refresh rate, scale, rotation, VRR, and HDR10 / 10-bit color management) — persisted under `~/.local/state/dotfiles-theme/` so the Git repository stays clean.

## Structure

```text
dotfiles/
├── hypr/        # ~/.config/hypr/ (modular Hyprland Lua config + hyprlock)
├── quickshell/  # ~/.config/quickshell/ (complete modular QML desktop shell)
├── kitty/       # ~/.config/kitty/ (terminal config with live theme sync)
├── fuzzel/      # ~/.config/fuzzel/ (optional fallback launcher)
└── system/
    └── greetd/  # Templates for /etc/greetd/ (greetd + regreet on Hyprland)
```

## Dependencies

```bash
sudo pacman -S quickshell kitty stow hyprlock hypridle greetd greetd-regreet grim slurp wl-clipboard hyprpicker wireplumber networkmanager brightnessctl python-pillow zenity power-profiles-daemon
```

Optional (for the AI Chat tab):
- **Antigravity CLI (`agy`)** and/or **Ollama** (`ollama`)

## Installation (GNU Stow)

```bash
git clone https://github.com/gbfonseca/hyprland-dotfiles.git ~/dotfiles
cd ~/dotfiles
stow hypr quickshell kitty fuzzel
```

To remove the symlinks:

```bash
cd ~/dotfiles
stow -D hypr quickshell kitty fuzzel
```

### Login Manager (`greetd` + `regreet`)

```bash
sudo cp ~/dotfiles/system/greetd/config.toml /etc/greetd/config.toml
sudo cp ~/dotfiles/system/greetd/hyprland.lua /etc/greetd/hyprland.lua
sudo cp ~/dotfiles/system/greetd/regreet.toml /etc/greetd/regreet.toml
sudo systemctl enable greetd.service
```

## Keybindings

| Shortcut | Action |
| --- | --- |
| `Super + Enter` | Terminal (`kitty`) |
| `Super + Space` | App Launcher (`quickshell ipc call launcher toggle`) |
| `Super + I` / `Super + ,` | Settings UI (`quickshell ipc call settings toggle`) |
| `Super + Shift + T` | Quick Theme Picker (`quickshell ipc call theme toggle`) |
| `Super + N` | Right Sidebar (Quick Toggles, Notifications, Calendar, To-Do, Timer) |
| `Super + A` | Right Sidebar on AI Chat tab (`agy` / Ollama) |
| `Super + Shift + M` | Media Player (MPRIS) + Synced Lyrics |
| `Super + X` | Session / Power Menu (`quickshell ipc call power toggle`) |
| `Super + L` | Lock screen (`hyprlock`) |
| `Super + Q` | Close active window |
| `Super + F` / `Super + M` | Fullscreen / Maximize |
| `Super + V` | Toggle floating |
| `Super + 1..0` | Switch workspace (`1–5` primary, `6–10` secondary) |
| `Ctrl + Alt + Left / Right` | Previous / Next workspace on current monitor |
| `Super + Shift + 1..0` | Move window to workspace |
| `Super + S` / `Super + Shift + S` | Scratchpad (special workspace) |
| `Print` / `Super + Print` | Region / Fullscreen screenshot to clipboard |
| `Super + P` | Color picker (`hyprpicker`) |
| `Super + Shift + R` | Reload Quickshell |
