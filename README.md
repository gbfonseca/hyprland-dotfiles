# Dotfiles — Hyprland + Quickshell (Tokyo Night)

Configuração minimalista e modular para **Hyprland (Lua API — v0.57+)** e **Quickshell**, gerenciada com **GNU Stow** no CachyOS / Arch Linux.

## Estrutura

```text
dotfiles/
├── hypr/        # ~/.config/hypr/ (Hyprland Lua modular, tema Tokyo Night)
├── quickshell/  # ~/.config/quickshell/ (barra vertical + app launcher estilo Caelestia em QML)
└── fuzzel/      # ~/.config/fuzzel/ (launcher alternativo opcional em Tokyo Night)
```

## Dependências

```bash
sudo pacman -S quickshell stow fuzzel grim slurp wl-clipboard hyprpicker wireplumber networkmanager brightnessctl
```

## Instalação (GNU Stow)

```bash
git clone <seu-repo-github> ~/dotfiles
cd ~/dotfiles
stow hypr quickshell fuzzel
```

Para remover os symlinks:

```bash
cd ~/dotfiles
stow -D hypr quickshell fuzzel
```

## Atalhos Principais

| Atalho | Ação |
| --- | --- |
| `Super + Enter` | Terminal (`kitty`) |
| `Super + Space` | App Launcher estilo Caelestia (`quickshell ipc call launcher toggle`) |
| `Super + I` / `Super + ,` | Interface de Configurações (`quickshell ipc call settings toggle`) |
| `Super + Shift + T` | Seletor rápido de temas (`quickshell ipc call theme toggle`) |
| `Super + Q` | Fechar janela |
| `Super + F` / `Super + M` | Fullscreen / Maximizar |
| `Super + V` | Alternar floating |
| `Super + 1..0` | Trocar workspace (`1–5` DP-3, `6–10` HDMI-A-1) |
| `Super + Shift + 1..0` | Mover janela para workspace |
| `Super + S` / `Super + Shift + S` | Scratchpad (special workspace) |
| `Print` / `Super + Print` | Screenshot região / tela inteira (clipboard) |
| `Super + P` | Color picker (`hyprpicker`) |
