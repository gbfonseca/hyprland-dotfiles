# Dotfiles — Hyprland + Quickshell

> **Idioma:** [English](README.md) | Português (BR)

Configuração modular, leve e personalizada para **Hyprland (Lua API — v0.57+)** e **Quickshell**, gerenciada com **GNU Stow** no CachyOS / Arch Linux.

## Recursos

- **Hyprland modular em Lua** com sincronização ao vivo de cores, gaps, bordas, blur e animações.
- **3 variações de barra** trocáveis ao vivo pela interface (`Flutuante`, `Unificada` e `Vertical`).
- **Multi-temas + Wallpapers Estáticos e Live Wallpapers** (suporte nativo a `.mp4`, `.webm`, `.mkv`, `.mov`, `.gif` e imagens via `QtMultimedia` com aceleração de hardware, miniaturas em cache, pausa automática em tela cheia / Gaming Mode, controle opcional de áudio e extração automática de paleta em 3 estilos: `Tonal`, `Vibrante` e `Neutro`), sincronizados ao vivo entre Quickshell, Hyprland, Kitty (live reload via `SIGUSR1`), Qt6/KDE (Dolphin) e GTK3/GTK4.
- **App Launcher nativo** com animações suaves, busca ranqueada e ícones via `DesktopEntries`.
- **Sidebar Direita unificada** com duas abas:
  - **Painel:** slider de volume (PipeWire), Quick Toggles (Wi-Fi, Bluetooth, Perfil de Energia, DND, Blur, Animações), histórico de notificações, Calendário, To-Do persistente e Timer.
  - **AI Chat:** streaming de tokens em tempo real com **Antigravity CLI (`agy`)** (sem API key) e **Ollama** local, preservação de contexto ao alternar provedores, renderização de Markdown e syntax highlighting multi-linguagem com numeração de linhas e cópia em 1 clique.
- **Player de Mídia (MPRIS) + Letras sincronizadas** (`lrclib.net` com cache local).
- **Notificações nativas (toasts)**, **OSD flutuante de volume**, **Menu de Sessão/Energia**, **`hyprlock`** e login via **`greetd` + `regreet`**.
- **Painel visual de Configurações (`Super + I`)** cobrindo Temas, Wallpaper, Barra, Hyprland, Launcher, Energia/Idle, Rede (Wi-Fi via NetworkManager: escanear, conectar com senha, esquecer) e Bluetooth (parear, conectar, bateria) — essas duas abas só aparecem se a máquina tiver o hardware —, troca de saída de Áudio (PipeWire) e layout interativo de Monitores por arrastar e soltar (resolução, refresh rate, escala, rotação, VRR e HDR10 / 10-bit), com persistência em `~/.local/state/dotfiles-theme/` (sem sujar o Git).

## Estrutura

```text
dotfiles/
├── install.sh   # Instalador automático (dependências, backup de conflitos, stow e tema)
├── hypr/        # ~/.config/hypr/ (Hyprland Lua modular + hyprlock)
├── quickshell/  # ~/.config/quickshell/ (shell modular completo em QML)
├── kitty/       # ~/.config/kitty/ (configuração do terminal com tema dinâmico)
├── fuzzel/      # ~/.config/fuzzel/ (launcher alternativo opcional)
└── system/
    └── greetd/  # Templates para /etc/greetd/ (greetd + regreet em Hyprland)
```

## Dependências

```bash
sudo pacman -S --needed hyprland uwsm quickshell kitty fuzzel stow hyprlock hypridle greetd greetd-regreet grim slurp wl-clipboard cliphist jq hyprpicker wireplumber networkmanager brightnessctl python-pillow ffmpeg qt6-multimedia qt6-multimedia-ffmpeg zenity power-profiles-daemon ttf-meslo-nerd qt6ct breeze-icons
```

Opcional (para a aba AI Chat):
- **Antigravity CLI (`agy`)** e/ou **Ollama** (`ollama`)

## Instalação

### Instalação Rápida (`install.sh` — Recomendado)

Verifica e instala pacotes faltantes no Arch/CachyOS, faz backup automático de pastas conflitantes em `~/.config-backup/<timestamp>/`, cria os symlinks via GNU Stow em `$HOME` (independentemente da pasta onde o repo foi clonado) e inicializa o tema ativo:

```bash
git clone https://github.com/gbfonseca/hyprland-dotfiles.git ~/dotfiles
cd ~/dotfiles
./install.sh
```

Opções:
- `./install.sh --no-deps` — pula a instalação de pacotes via `pacman`
- `./install.sh --greetd` — também instala e habilita o login `/etc/greetd` (`greetd` + `regreet`)

### Manual via GNU Stow

```bash
stow -v -R -d ~/dotfiles -t "$HOME" hypr quickshell kitty fuzzel
```

Para remover os symlinks:

```bash
stow -D -d ~/dotfiles -t "$HOME" hypr quickshell kitty fuzzel
```

### Login (`greetd` + `regreet`)

Execute `./install.sh --greetd`, ou manualmente:

```bash
sudo cp ~/dotfiles/system/greetd/{config.toml,hyprland.lua,regreet.toml,regreet.css} /etc/greetd/
printf '/usr/bin/start-hyprland\n' | sudo tee /etc/greetd/environments >/dev/null
sudo systemctl enable --force greetd.service
```

## Atalhos Principais

| Atalho | Ação |
| --- | --- |
| `Super + Enter` | Terminal (`kitty`) |
| `Super + Space` | App Launcher (`quickshell ipc call launcher toggle`) |
| `Super + V` | Histórico do clipboard (`quickshell ipc call clipboard toggle`) |
| `Super + I` / `Super + ,` | Interface de Configurações (`quickshell ipc call settings toggle`) |
| `Super + Shift + T` | Seletor rápido de temas (`quickshell ipc call theme toggle`) |
| `Super + N` | Sidebar Direita (Quick Toggles, Notificações, Calendário, To-Do, Timer) |
| `Super + A` | Sidebar Direita na aba AI Chat (Antigravity CLI `agy` / Ollama) |
| `Super + Shift + M` | Player de Mídia (MPRIS) + Letras sincronizadas |
| `Super + X` | Menu de Sessão / Energia (`quickshell ipc call power toggle`) |
| `Super + L` | Bloquear tela (`hyprlock`) |
| `Super + Q` | Fechar janela |
| `Super + F` / `Super + M` | Fullscreen / Maximizar |
| `Super + Shift + V` | Alternar floating |
| `Super + 1..0` | Trocar workspace (`1–5` DP-3, `6–10` HDMI-A-1) |
| `Ctrl + Alt + Left / Right` | Workspace anterior / seguinte no monitor atual |
| `Super + Shift + 1..0` | Mover janela para workspace |
| `Super + S` / `Super + Shift + S` | Scratchpad (special workspace) |
| `Print` / `Super + Print` | Screenshot região / tela inteira (clipboard) |
| `Super + P` | Color picker (`hyprpicker`) |
| `Super + Shift + R` | Recarregar Quickshell |
