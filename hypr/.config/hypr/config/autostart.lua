-- Autostart

hl.on("hyprland.start", function()
    hl.exec_cmd("dbus-update-activation-environment --systemd --all")
    hl.exec_cmd("quickshell -d --no-duplicate")
    hl.exec_cmd("sh -c 'command -v cliphist >/dev/null 2>&1 && exec wl-paste --type text --watch cliphist store'")
    hl.exec_cmd("sh -c 'command -v cliphist >/dev/null 2>&1 && exec wl-paste --type image --watch cliphist store'")
    -- Without a registered BlueZ agent, pairing from the Quickshell Bluetooth tab fails silently.
    hl.exec_cmd("sh -c 'command -v bt-agent >/dev/null 2>&1 && exec bt-agent -c NoInputNoOutput'")
    hl.exec_cmd("sh -c 'if command -v hypridle >/dev/null 2>&1; then cfg=\"$HOME/.local/state/dotfiles-theme/hypridle.conf\"; [ -f \"$cfg\" ] && hypridle -c \"$cfg\" || hypridle; fi'")
end)
