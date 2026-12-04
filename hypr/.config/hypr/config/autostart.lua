-- Autostart

hl.on("hyprland.start", function()
    hl.exec_cmd("dbus-update-activation-environment --systemd --all")
    hl.exec_cmd("quickshell")
    -- Noctalia disabled while transitioning to custom Quickshell:
    -- hl.exec_cmd("noctalia")
end)
