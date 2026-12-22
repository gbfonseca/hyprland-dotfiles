-- Keybindings (Clean & Native — No Noctalia Dependency)

local mainMod      = "SUPER"
local launchPrefix = "uwsm app -- "

-- Bind digits by physical keycode so it works across any keyboard layout
local function digitCode(d)
    return "code:" .. (d == 0 and 19 or (9 + d))
end

---------------------------
---- WINDOW MANAGEMENT ----
---------------------------

hl.bind(mainMod .. " + Q",           hl.dsp.window.close())
hl.bind(mainMod .. " + Escape",      hl.dsp.exec_cmd("hyprctl kill"))
hl.bind(mainMod .. " + SHIFT + V",   hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + M",           hl.dsp.window.fullscreen({ mode = 1 }))
hl.bind(mainMod .. " + F",           hl.dsp.window.fullscreen())
hl.bind(mainMod .. " + J",           hl.dsp.layout("togglesplit"))

-- Focus
hl.bind(mainMod .. " + Left",  hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + Right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + Up",    hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + Down",  hl.dsp.focus({ direction = "down" }))
hl.bind("ALT + Tab",           hl.dsp.window.cycle_next())

-- Move active window
hl.bind(mainMod .. " + SHIFT + Left",  hl.dsp.window.move({ direction = "l" }))
hl.bind(mainMod .. " + SHIFT + Right", hl.dsp.window.move({ direction = "r" }))
hl.bind(mainMod .. " + SHIFT + Up",    hl.dsp.window.move({ direction = "u" }))
hl.bind(mainMod .. " + SHIFT + Down",  hl.dsp.window.move({ direction = "d" }))

-- Move & resize with mouse
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag())
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize())

--------------------
---- WORKSPACES ----
--------------------

for i = 1, 10 do
    local key = i % 10
    hl.bind(mainMod .. " + " .. digitCode(key),            hl.dsp.focus({ workspace = i }))
    hl.bind(mainMod .. " + SHIFT + " .. digitCode(key),    hl.dsp.window.move({ workspace = i }))
end

hl.bind("CONTROL + ALT + Right", hl.dsp.focus({ workspace = "m+1" }))
hl.bind("CONTROL + ALT + Left",  hl.dsp.focus({ workspace = "m-1" }))
hl.bind(mainMod .. " + mouse_down",      hl.dsp.focus({ workspace = "m+1" }))
hl.bind(mainMod .. " + mouse_up",        hl.dsp.focus({ workspace = "m-1" }))

-- Scratchpad (special workspace)
hl.bind(mainMod .. " + S",         hl.dsp.workspace.toggle_special())
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.window.move({ workspace = "special" }))

--------------
---- APPS ----
--------------

hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd(launchPrefix .. TERMINAL))
hl.bind(mainMod .. " + Space",  hl.dsp.exec_cmd("quickshell ipc call launcher toggle"))
hl.bind(mainMod .. " + V",      hl.dsp.exec_cmd("quickshell ipc call clipboard toggle"))
hl.bind(mainMod .. " + E",      hl.dsp.exec_cmd(launchPrefix .. FILE_MANAGER))
hl.bind(mainMod .. " + W",      hl.dsp.exec_cmd(launchPrefix .. BROWSER))
hl.bind(mainMod .. " + G",         hl.dsp.exec_cmd(os.getenv("HOME") .. "/.config/hypr/scripts/gaming-mode.sh"))
hl.bind(mainMod .. " + SHIFT + G", hl.dsp.focus({ workspace = "name:gaming" }))
hl.bind("SHIFT + F1",              hl.dsp.exec_cmd(os.getenv("HOME") .. "/.config/hypr/scripts/toggle-mangohud.sh"))

---------------------------
---- HARDWARE CONTROLS ----
---------------------------

-- Audio (WirePlumber)
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1.5 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),        { locked = true, repeating = true })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),       { locked = true })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),     { locked = true })

-- Media (Quickshell MPRIS)
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("quickshell ipc call mediakeys playPause"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("quickshell ipc call mediakeys playPause"), { locked = true })
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("quickshell ipc call mediakeys next"),      { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("quickshell ipc call mediakeys previous"),  { locked = true })
hl.bind("XF86AudioStop",  hl.dsp.exec_cmd("quickshell ipc call mediakeys stop"),      { locked = true })

-- Brightness
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl set 5%+"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl set 5%-"), { locked = true, repeating = true })

-------------------
---- UTILITIES ----
-------------------

-- Screenshots to clipboard (grim + slurp + wl-copy)
hl.bind("Print",               hl.dsp.exec_cmd("sh -c 'grim -g \"$(slurp)\" - | wl-copy'"))
hl.bind(mainMod .. " + Print", hl.dsp.exec_cmd("sh -c 'grim - | wl-copy'"))

-- Color picker
hl.bind(mainMod .. " + P", hl.dsp.exec_cmd("hyprpicker -a -n"))

-- Theme picker, Settings, Notifications, Lock & Power Menu (Quickshell)
hl.bind(mainMod .. " + SHIFT + T", hl.dsp.exec_cmd("quickshell ipc call theme toggle"))
hl.bind(mainMod .. " + I",         hl.dsp.exec_cmd("quickshell ipc call settings toggle"))
hl.bind(mainMod .. " + comma",     hl.dsp.exec_cmd("quickshell ipc call settings toggle"))
hl.bind(mainMod .. " + N",         hl.dsp.exec_cmd("quickshell ipc call notifications toggle"))
hl.bind(mainMod .. " + A",         hl.dsp.exec_cmd("quickshell ipc call sidebar ai"))
hl.bind(mainMod .. " + SHIFT + M", hl.dsp.exec_cmd("quickshell ipc call media toggle"))
hl.bind(mainMod .. " + X",         hl.dsp.exec_cmd("quickshell ipc call power toggle"))
hl.bind(mainMod .. " + L",         hl.dsp.exec_cmd("hyprlock"))

-- Reload Quickshell quickly while customizing
hl.bind(mainMod .. " + SHIFT + R", hl.dsp.exec_cmd("sh -c 'quickshell kill; sleep 0.2; quickshell -d'"))
