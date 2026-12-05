# Dotfiles — Hyprland + Quickshell (Tokyo Night)

Configuração minimalista e modular para **Hyprland (Lua API — v0.57+)** e **Quickshell**, gerenciada com **GNU Stow** no CachyOS / Arch Linux.

## Estrutura

```text
dotfiles/
├── hypr/        # ~/.config/hypr/ (Hyprland Lua modular + hyprlock)
├── quickshell/  # ~/.config/quickshell/ (barra end-4, launcher Caelestia, notificações, OSD, power menu, settings e multi-temas)
├── fuzzel/      # ~/.config/fuzzel/ (launcher alternativo opcional)
└── system/
    └── greetd/  # Templates para /etc/greetd/ (greetd + regreet em Hyprland)
```

## Dependências

```bash
sudo pacman -S quickshell stow hyprlock greetd greetd-regreet grim slurp wl-clipboard hyprpicker wireplumber networkmanager brightnessctl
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
| `Super + N` | Sidebar Direita (Quick Toggles, Notificações, Calendário, To-Do, Timer) |
| `Super + Shift + M` | Player de Mídia (MPRIS) + Letras sincronizadas (`lrclib.net`) |
| `Super + X` | Menu de Sessão / Energia (`quickshell ipc call power toggle`) |
| `Super + L` | Bloquear tela (`hyprlock`) |
| `Super + Q` | Fechar janela |
| `Super + F` / `Super + M` | Fullscreen / Maximizar |
| `Super + V` | Alternar floating |
| `Super + 1..0` | Trocar workspace (`1–5` DP-3, `6–10` HDMI-A-1) |
| `Super + Shift + 1..0` | Mover janela para workspace |
| `Super + S` / `Super + Shift + S` | Scratchpad (special workspace) |
| `Print` / `Super + Print` | Screenshot região / tela inteira (clipboard) |
| `Super + P` | Color picker (`hyprpicker`) |
