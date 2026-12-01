-- Hyprland config (Lua, Hyprland 0.57+). Converted from the old hyprland.conf.
-- Wiki: https://wiki.hypr.land/configuring/ (source: github.com/hyprwm/hyprland-wiki)
-- API reference for editors: /usr/share/hypr/stubs/hl.meta.lua


-------------------------
---- MACHINE OVERRIDES ----
-------------------------

-- Monitors and GPU-specific settings live in a per-machine file, deployed from hosts/<hostname>/ in the dotfiles
-- repo. pcall keeps the rest of the config working if it's missing.
local hostOk, hostErr = pcall(require, os.getenv("HOME") .. "/.config/hypr-host/host")
if not hostOk then
    hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })
    print("hyprland.lua: no host config loaded: " .. tostring(hostErr))
end


---------------------
---- MY PROGRAMS ----
---------------------

local terminal    = "kitty"
local fileManager = "dolphin"
local menu        = "wofi --show drun"
local lock        = "pidof hyprlock || hyprlock"


-------------------
---- AUTOSTART ----
-------------------

hl.on("hyprland.start", function()
    hl.exec_cmd("wallpaper start")                         -- the last choice: the moving ocean or a picture (~/.local/bin/wallpaper)
    hl.exec_cmd("bar start")                              -- the bars (waybar, via ~/.local/bin/bar; Super+B)
    -- notifications (swaync) start on demand: the bar's bell asks for them at login, and the package's own service
    -- starts swaync then (and restarts it if it crashes). Starting it here too raced with that service.
    hl.exec_cmd("nm-applet --indicator")                   -- Wi-Fi in the tray
    hl.exec_cmd("blueman-applet")                          -- Bluetooth in the tray
    hl.exec_cmd("hypridle")                                -- lock and suspend when idle
    hl.exec_cmd("systemctl --user start hyprpolkitagent")  -- password dialogs for apps that need root
    hl.exec_cmd("swayosd-server")                          -- volume/brightness popup
    hl.exec_cmd("wl-paste --type text --watch cliphist store")  -- clipboard history (Super+V)
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
    hl.exec_cmd("mouse-dpi")  -- the G502 wakes up at its last DPI level: back to 1600 (~/.local/bin/mouse-dpi)
    hl.exec_cmd("kitty-screen-font")  -- terminals' font size by screen (host.lua: KITTY_FONT_BY_SCREEN; ~/.local/bin)

    -- The apps with a home open there at login, silently: each goes to its workspace in the background, while the
    -- screens start on empty workspaces (8 on the laptop, 9 in front, 10 on the right: host.lua). Opened later from
    -- Alt+D, the same apps still switch to their workspace (the home rules further down).
    local login_apps = {
        { cmd = "app-launch work-projects",   workspace = 1 },
        { cmd = "app-launch chrome-work",     workspace = 2 },
        { cmd = "slack --gtk-version=3 -s",   workspace = 3 },
        { cmd = "app-launch work-notes",      workspace = 4 },
        { cmd = "app-launch chrome-personal", workspace = 6 },
        { cmd = "app-launch whatsapp --login", workspace = 7 },  -- waits for personal Chrome (same profile)
    }
    for _, app in ipairs(login_apps) do
        hl.exec_cmd(app.cmd, { workspace = app.workspace .. " silent" })
    end
end)

-- A monitor plugged in later: the front monitor's bar is a separate waybar (~/.local/bin/bar), so the bars are
-- restarted when the front monitor appears or moves to another port (bar sync does nothing otherwise); and the new
-- screen gets its wallpaper (each screen has its own scene: ~/.config/hypr-host/wallpapers.conf).
hl.on("monitor.added", function()
    hl.exec_cmd("bar sync")
    hl.exec_cmd("wallpaper sync")
end)


-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------

hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
-- Electron apps (VS Code, Discord) run natively on Wayland
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")
-- Lets Dolphin and other KDE apps find installed applications (archlinux-xdg-menu)
hl.env("XDG_MENU_PREFIX", "arch-")
-- Qt apps (Dolphin, Okular, Gwenview, Haruna, Kdenlive, the password prompt) take their look from qt6ct:
-- Breeze, the Catppuccin palette, Papirus icons (~/.config/qt6ct). KDE apps also name the scheme in their own
-- settings ([UiSettings] in dolphinrc...), or they reset to light Breeze. Applies to apps started after login.
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")


-----------------------
----- PERMISSIONS -----
-----------------------

-- See https://wiki.hypr.land/configuring/core/advanced-configuration/permissions/
-- hl.config({ ecosystem = { enforce_permissions = true } })
-- hl.permission("/usr/(bin|local/bin)/grim", "screencopy", "allow")
-- hl.permission("/usr/(lib|libexec|lib64)/xdg-desktop-portal-hyprland", "screencopy", "allow")


-----------------------
---- LOOK AND FEEL ----
-----------------------

hl.config({
    general = {
        gaps_in  = 5,
        gaps_out = 10,

        border_size = 2,

        -- Borders (were Hyprland's stock cyan→green): the active window a "golden hour" sunset, gold → peach → coral →
        -- hot pink → magenta → violet, diagonally, fully opaque, at 80% brightness (full brightness was too loud at the
        -- edge of the eye all day); the others a quiet blue-grey. Only neighbouring colours blend: orange straight into
        -- cyan (opposites) had turned grey (#beb6b1) in one corner, and tokyonight's soft blues looked dull next to the
        -- peach. Still, not rotating: motion distracted (and Hyprland 0.57's borderangle "loop" turns only once per
        -- focus anyway). 2 px: with see-through terminals the border is what shows a window's edge.
        col = {
            active_border   = { colors = {"rgba(cc8f38ff)", "rgba(cc7e50ff)", "rgba(cc6161ff)", "rgba(cc496eff)",
                                          "rgba(b344caff)", "rgba(8f6cccff)"}, angle = 45 },
            inactive_border = "rgba(45475aaa)",
        },

        -- Set to true to enable resizing windows by clicking and dragging on borders and gaps
        resize_on_border = false,

        -- See https://wiki.hypr.land/configuring/extra/tearing/
        allow_tearing = true,

        layout = "dwindle",
    },

    decoration = {
        -- Corners: 12 px, and rounding_power 3 = a "squircle" (the smooth continuous curve macOS uses) instead of a
        -- plain circle (2). Was 10 / 2. Past ~14 px corners look bubbly and cut into small windows.
        rounding       = 12,
        rounding_power = 3,

        active_opacity   = 1.0,
        inactive_opacity = 1.0,

        -- A wide, faint shadow: windows seem to float a little above the wallpaper (was 4 px, nearly opaque grey,
        -- which looked like a dark smudge around see-through windows)
        shadow = {
            enabled      = true,
            range        = 15,
            render_power = 3,
            color        = 0x66000000,
        },

        -- Behind see-through windows (kitty at 0.50): a soft frosted look rather than a sharp wallpaper (was 3 / 1)
        blur = {
            enabled  = true,
            size     = 5,
            passes   = 2,
            vibrancy = 0.1696,
        },
    },

    animations = {
        enabled = true,
    },
})

hl.curve("easeOutQuint",   { type = "bezier", points = { {0.23, 1},    {0.32, 1}    } })
hl.curve("easeInOutCubic", { type = "bezier", points = { {0.65, 0.05}, {0.36, 1}    } })
hl.curve("linear",         { type = "bezier", points = { {0, 0},       {1, 1}       } })
hl.curve("almostLinear",   { type = "bezier", points = { {0.5, 0.5},   {0.75, 1}    } })
hl.curve("quick",          { type = "bezier", points = { {0.15, 0},    {0.1, 1}     } })

hl.animation({ leaf = "global",        enabled = true, speed = 10,   bezier = "default" })
hl.animation({ leaf = "border",        enabled = true, speed = 5.39, bezier = "easeOutQuint" })
hl.animation({ leaf = "windows",       enabled = true, speed = 4.79, bezier = "easeOutQuint" })
hl.animation({ leaf = "windowsIn",     enabled = true, speed = 4.1,  bezier = "easeOutQuint", style = "popin 87%" })
hl.animation({ leaf = "windowsOut",    enabled = true, speed = 1.49, bezier = "linear",       style = "popin 87%" })
hl.animation({ leaf = "fadeIn",        enabled = true, speed = 1.73, bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut",       enabled = true, speed = 1.46, bezier = "almostLinear" })
hl.animation({ leaf = "fade",          enabled = true, speed = 3.03, bezier = "quick" })
hl.animation({ leaf = "layers",        enabled = true, speed = 3.81, bezier = "easeOutQuint" })
hl.animation({ leaf = "layersIn",      enabled = true, speed = 4,    bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "layersOut",     enabled = true, speed = 1.5,  bezier = "linear",       style = "fade" })
hl.animation({ leaf = "fadeLayersIn",  enabled = true, speed = 1.79, bezier = "almostLinear" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 1.39, bezier = "almostLinear" })
hl.animation({ leaf = "workspaces",    enabled = true, speed = 1.94, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesIn",  enabled = true, speed = 1.21, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 1.94, bezier = "almostLinear", style = "fade" })

-- "Smart gaps" / "No gaps when only": see https://wiki.hypr.land/configuring/core/rules/workspace-rules/

hl.config({
    dwindle = {
        preserve_split = true,
    },
    master = {
        new_status = "master",
    },
})


----------------
----  MISC  ----
----------------

hl.config({
    misc = {
        vrr                     = 1,
        force_default_wallpaper = 0,    -- no anime mascot wallpapers
        disable_hyprland_logo   = true,
    },
})


---------------
---- INPUT ----
---------------

hl.config({
    input = {
        kb_layout  = "us",
        kb_variant = "",
        kb_model   = "",
        kb_options = "",
        kb_rules   = "",

        follow_mouse = 1,

        sensitivity = 0, -- -1.0 - 1.0, 0 means no modification.

        touchpad = {
            natural_scroll = false,
        },
    },
})


---------------------
---- KEYBINDINGS ----
---------------------

local mainMod = "ALT" -- Alt is the main modifier

-- Office windows get Alt + letter themselves, like on Windows: Excel's key tips (Alt+H, Alt+M, Alt+F...), Alt+Enter
-- (new line in a cell), Alt+Q (search). Office = Microsoft Office through WinApps (window classes "Microsoft Excel",
-- "Microsoft Word"..., "Microsoft Windows" for the full desktop), OnlyOffice and LibreOffice.
-- Workspaces (Alt+number), lock, screenshots and recording stay the desktop's everywhere (dont_inhibit: even when
-- Remote Desktop grabs the keyboard).
-- Remote Desktop (WinApps) keeps an invisible 0x0 "RemoteApp Marker Window" with the app's class. It's never Office
-- for the keys, and it must never keep the keyboard focus: typing and Alt+D would silently go to Windows.
local function is_rdp_marker(window)
    if not window or not window.class or not window.class:find("^Microsoft ") then return false end
    local size = type(window.size) == "table" and window.size or {}
    return window.title == "RemoteApp Marker Window" or (size.x or 0) < 10 or (size.y or 0) < 10
end
local function is_office(window)
    if is_rdp_marker(window) then return false end
    local class = window and window.class and window.class:lower() or ""
    return class:find("^microsoft ") ~= nil or class:find("onlyoffice", 1, true) ~= nil
        or class:find("libreoffice", 1, true) ~= nil or class == "soffice"
end
-- WhatsApp's window (workspace 7; its keys: Alt+J/K below, Super+F/R further down)
local function is_whatsapp(window)
    return window ~= nil and window.class ~= nil and window.class:find("^chrome%-web%.whatsapp%.com__%-") ~= nil
end
-- WhatsApp alone on its workspace: no other tiled window above or below it to move the focus to
local function whatsapp_alone(window)
    if not is_whatsapp(window) or not window.workspace then return false end
    for _, w in ipairs(hl.get_windows()) do
        if w.address ~= window.address and w.mapped and not w.hidden and not w.floating
            and w.workspace and w.workspace.id == window.workspace.id then
            return false
        end
    end
    return true
end
-- When the marker gets the focus, give it back to the most recently used real window.
hl.on("window.active", function()
    if not is_rdp_marker(hl.get_active_window()) then return end
    local best
    for _, w in ipairs(hl.get_windows()) do
        if w.mapped and not w.hidden and not is_rdp_marker(w) and (w.focus_history_id or 0) > 0
            and (not best or w.focus_history_id < best.focus_history_id) then
            best = w
        end
    end
    if best then hl.dispatch(hl.dsp.focus({ window = best })) end
end)
local function desktop_or_office(key, dispatcher) -- Alt+key: the desktop's action, or the key itself in office windows
    return function()
        if is_office(hl.get_active_window()) then
            hl.dispatch(hl.dsp.send_shortcut({ mods = "ALT", key = key }))
        else
            hl.dispatch(dispatcher)
        end
    end
end
local always = { dont_inhibit = true }
-- Alt shortcuts that leave an office window (Alt+1..0, Alt+Tab, Alt+.): Remote Desktop releases Alt when the focus
-- moves away, and Windows reads Alt pressed and released alone as "show the key tips". Excel then waits for a letter
-- and draws each tip as a tiny window on the workspace you went to. An F24 tap first (a key Windows doesn't use)
-- turns it into Alt+F24, which does nothing. With Shift held, Shift already counts as the other key.
local function leave_office(dispatcher)
    return function()
        if is_office(hl.get_active_window()) then
            pcall(hl.dispatch, hl.dsp.send_shortcut({ mods = "ALT", key = "F24" }))
        end
        hl.dispatch(dispatcher)
    end
end

hl.bind(mainMod .. " + RETURN", desktop_or_office("Return", hl.dsp.exec_cmd(terminal)))
hl.bind(mainMod .. " + Q",      desktop_or_office("Q", hl.dsp.window.close()))
-- Quitting the desktop has no single key (Alt+M did, too easy to hit by accident): Ctrl+Alt+Delete opens a menu
-- (Cancel / Lock / Log out / Restart / Shut down: ~/.local/bin/power-menu), also from the Windows desktop.
hl.bind("CTRL + ALT + Delete",  leave_office(hl.dsp.exec_cmd("power-menu")), always)
hl.bind(mainMod .. " + E",      desktop_or_office("E", hl.dsp.exec_cmd(fileManager)))
hl.bind(mainMod .. " + V",      desktop_or_office("V", hl.dsp.window.float({ action = "toggle" })))
hl.bind(mainMod .. " + D",      desktop_or_office("D", hl.dsp.exec_cmd(menu)))
hl.bind(mainMod .. " + P",      desktop_or_office("P", hl.dsp.window.pseudo()))          -- dwindle
hl.bind(mainMod .. " + T",      desktop_or_office("T", hl.dsp.layout("togglesplit")))    -- dwindle
-- Alt+F maximizes (fills the screen, keeps the bar: the one used most), Alt+Shift+F is fullscreen like F11 on Windows
-- (covers the whole screen, bar too). Same key again to go back.
hl.bind(mainMod .. " + F",         desktop_or_office("F", hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" })))
hl.bind(mainMod .. " + SHIFT + F", hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }), always)
-- Wallpaper: Alt+F9 the moving ocean (nothing happens if it's already showing, so an accidental press is harmless),
-- Alt+Shift+F9 a random still from ~/Pictures/wallpapers on all screens
hl.bind(mainMod .. " + F9",         hl.dsp.exec_cmd("wallpaper ocean"))
hl.bind(mainMod .. " + SHIFT + F9", hl.dsp.exec_cmd("wallpaper random"))
hl.bind(mainMod .. " + period", leave_office(hl.dsp.exec_cmd(lock)), always)

-- Move focus with mainMod + h/j/k/l
hl.bind(mainMod .. " + H", desktop_or_office("H", hl.dsp.focus({ direction = "left" })))
hl.bind(mainMod .. " + L", desktop_or_office("L", hl.dsp.focus({ direction = "right" })))
-- In WhatsApp, when it's alone on its workspace (nothing above or below to move to), Alt+K / Alt+J go to the previous /
-- next chat instead (WhatsApp's own keys for that: Ctrl+Alt+Shift+[ / ]); held, they keep going.
local function focus_or_chat(key, direction, bracket)
    local move = desktop_or_office(key, hl.dsp.focus({ direction = direction }))
    return function()
        if whatsapp_alone(hl.get_active_window()) then
            hl.dispatch(hl.dsp.send_shortcut({ mods = "CTRL ALT SHIFT", key = bracket }))
        else
            move()
        end
    end
end
hl.bind(mainMod .. " + K", focus_or_chat("K", "up", "bracketleft"), { repeating = true })
hl.bind(mainMod .. " + J", focus_or_chat("J", "down", "bracketright"), { repeating = true })

-- Move the window itself with mainMod + SHIFT + h/j/k/l: two side by side swap places. At the edge of a screen it goes
-- on to the next screen in that direction (docked).
hl.bind(mainMod .. " + SHIFT + H", hl.dsp.window.move({ direction = "left" }))
hl.bind(mainMod .. " + SHIFT + L", hl.dsp.window.move({ direction = "right" }))
hl.bind(mainMod .. " + SHIFT + K", hl.dsp.window.move({ direction = "up" }))
hl.bind(mainMod .. " + SHIFT + J", hl.dsp.window.move({ direction = "down" }))

-- Switch workspaces with mainMod + [0-9]
-- Move active window to a workspace with mainMod + SHIFT + [0-9]
for i = 1, 10 do
    local key = i % 10 -- 10 maps to key 0
    hl.bind(mainMod .. " + " .. key,         leave_office(hl.dsp.focus({ workspace = i })), always)
    hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }), always)
end

-- Special workspace (scratchpad)
hl.bind(mainMod .. " + S",         desktop_or_office("S", hl.dsp.workspace.toggle_special("magic")))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.window.move({ workspace = "special:magic" }), always)

-- Alt+Tab like on Windows: back to the previous window (any workspace, any screen); again to return.
-- On the full Windows desktop (workspace 10) it's Windows' own Alt+Tab instead (Excel ↔ Word...); Alt+number leaves.
-- Alt+Shift+Tab: cycle through the windows of this workspace.
local back_to_last = leave_office(hl.dsp.focus({ last = true }))
hl.bind(mainMod .. " + TAB", function()
    local w = hl.get_active_window()
    if w and w.class == "Microsoft Windows" then
        hl.dispatch(hl.dsp.send_shortcut({ mods = "ALT", key = "Tab" }))
    else
        back_to_last()
    end
end, always)
hl.bind(mainMod .. " + SHIFT + TAB", hl.dsp.window.cycle_next(), always)

-- Like Windows: Super+V clipboard history (pick an entry, then Ctrl+V), Super+. emoji picker (types it)
-- (--cache-file /dev/null: wofi would otherwise save every picked clip in plain text in ~/.cache/wofi-dmenu and move
-- it above newer ones; the history stays newest first)
hl.bind("SUPER + V",      hl.dsp.exec_cmd("cliphist list | wofi --dmenu --cache-file /dev/null --prompt 'Clipboard' | cliphist decode | wl-copy"), always)
hl.bind("SUPER + period", hl.dsp.exec_cmd("rofimoji --selector wofi --action type --typer wtype --clipboarder wl-copy"), always)
-- Super+key commands that also work on the Windows desktop (workspace 10): Windows never sees the key. In an office
-- window a Super+F24 tap goes first: Remote Desktop sees Super go down and up without the key, and Windows would read
-- that lone Super as "open the Start menu".
local function super_cmd(cmd)
    return function()
        if is_office(hl.get_active_window()) then
            pcall(hl.dispatch, hl.dsp.send_shortcut({ mods = "SUPER", key = "F24" }))
        end
        hl.dispatch(hl.dsp.exec_cmd(cmd))
    end
end
-- Super+L locks the laptop, like Windows+L (Alt+. does the same). On the Windows desktop too, so Windows doesn't lock
-- itself and ask for its own password.
hl.bind("SUPER + L", super_cmd(lock), always)
-- Super+B: the bars (~/.local/bin/bar). If any bar is hidden, show them all; if all show, hide them all (the windows
-- take the space). The front monitor is an OLED: its bar hides itself again 5 minutes after Super+B, unless pinned
-- with Super+Shift+B (the pigeon in the bar gets a ball and chain; again, or a click on the pigeon, unpins).
hl.bind("SUPER + B",         super_cmd("bar toggle"), always)
hl.bind("SUPER + SHIFT + B", super_cmd("bar pin"),    always)
-- Super+A: choose the speaker and microphone (~/.local/bin/audio-switch), e.g. the laptop's speakers while the
-- earbuds are in. Also a right-click on the bar's volume. Headphones take over again when they next connect.
hl.bind("SUPER + A",         super_cmd("audio-switch"), always)
-- WhatsApp (its own window, workspace 7): Super+F finds a chat (WhatsApp's Ctrl+Alt+/), Super+R replies (WhatsApp's
-- Alt+R, without the one-hand stretch); next / previous chat are Alt+J / Alt+K (with the focus keys above). Only while
-- WhatsApp is the focused window; elsewhere these keys do nothing. WhatsApp's own simple keys stay: Enter sends, Esc
-- closes the chat, Ctrl+Up edits your last message. (Its full list: WhatsApp's menu → Settings → Keyboard shortcuts.)
local whatsapp_keys = {
    { key = "F", mods = "CTRL ALT", send = "slash" },  -- find a chat (WhatsApp: Search)
    { key = "R", mods = "ALT",      send = "R" },      -- reply
}
for _, k in ipairs(whatsapp_keys) do
    hl.bind("SUPER + " .. k.key, function()
        if is_whatsapp(hl.get_active_window()) then
            hl.dispatch(hl.dsp.send_shortcut({ mods = k.mods, key = k.send }))
        end
    end)
end

-- Scroll through existing workspaces with mainMod + scroll
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))

-- Move/resize windows with mainMod + LMB/RMB and dragging
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Laptop multimedia keys for volume and LCD brightness, with an on-screen popup (swayosd)
local media = { locked = true, repeating = true, dont_inhibit = true }
hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd("swayosd-client --output-volume raise --max-volume 100"), media)
hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd("swayosd-client --output-volume lower"),       media)
hl.bind("XF86AudioMute",         hl.dsp.exec_cmd("swayosd-client --output-volume mute-toggle"), media)
hl.bind("XF86AudioMicMute",      hl.dsp.exec_cmd("swayosd-client --input-volume mute-toggle"),  media)
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("~/.config/hypr/scripts/brightness.sh up"),    media)
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("~/.config/hypr/scripts/brightness.sh down"),  media)
-- The same volume from the Glove80, which has no volume keys of its own: Super+Left quieter, Super+Right louder
-- (hold to keep going). Like the laptop keys: whatever is playing (earbuds or laptop speakers), also on the lock
-- screen and over the Windows desktop.
hl.bind("SUPER + Left",  super_cmd("swayosd-client --output-volume lower"),                    media)
hl.bind("SUPER + Right", super_cmd("swayosd-client --output-volume raise --max-volume 100"),   media)

-- Media keys (playerctl)
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),       { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),   { locked = true })

-- Screenshots like Windows' Snipping Tool (scripts/screenshot.sh): the screen freezes, drag an area or click a
-- window; it's copied and saved in ~/Pictures/Screenshots, and clicking the notification opens an editor.
local screenshot = "~/.config/hypr/scripts/screenshot.sh"
hl.bind("SUPER + SHIFT + S", hl.dsp.exec_cmd(screenshot), always)
hl.bind("Print",             hl.dsp.exec_cmd(screenshot), always)
hl.bind("SHIFT + Print",     hl.dsp.exec_cmd(screenshot .. " screen"), always)
-- Screen recording, like the Snipping Tool's (scripts/screenrecord.sh): press to pick an area and start,
-- press again to stop (waybar shows ● REC meanwhile). Saved as MP4 in ~/Videos/Recordings.
hl.bind("SUPER + SHIFT + R", hl.dsp.exec_cmd("~/.config/hypr/scripts/screenrecord.sh"), always)


--------------------------------
---- WINDOWS AND WORKSPACES ----
--------------------------------

-- See https://wiki.hypr.land/configuring/core/rules/

-- The bar (waybar, a layer, not a window: decoration.blur doesn't reach it) blurs what shows through its 10%
-- see-through background, like the see-through terminals; ignore_alpha 0 leaves its fully transparent margin alone.
hl.layer_rule({ name = "bar-blur", match = { namespace = "^waybar$" }, blur = true, ignore_alpha = 0 })

hl.window_rule({
    -- The screenshot editor (satty) opens floating and centred, like a dialog, and large: on its own it took the
    -- screenshot's size, so a small capture left no room to zoom in (Ctrl+wheel). Resize: Alt + right-drag;
    -- Alt+Shift+F fills the screen.
    name   = "screenshot-editor",
    match  = { class = "com.gabm.satty" },
    float  = true,
    size   = "monitor_w*0.75 monitor_h*0.75",
    center = true,
})

-- Fixed homes for apps (muscle memory): work on 1-5, personal on 6-10. Which screen each workspace lives on is in
-- host.lua. The windows get these names from ~/.local/bin/app-launch (menu entries "Work projects", "Work notes",
-- "Chrome (work)", "Chrome (personal)", "WhatsApp"). Workspaces 5 (terminal), 8, 9 and 10 are free.
-- Chrome ignores --class for --app windows: WhatsApp's window is named after the site (chrome-web.whatsapp.com__-Default).
local app_homes = {
    { name = "home-work-projects",   class = "^work-projects$",                   workspace = "1" },
    { name = "home-chrome-work",     class = "^chrome-work$",                     workspace = "2" },
    { name = "home-slack",           class = "^[Ss]lack$",                        workspace = "3" },
    { name = "home-work-notes",      class = "^work-notes$",                      workspace = "4" },
    { name = "home-chrome-personal", class = "^chrome-personal$",                 workspace = "6" },
    -- silent: WhatsApp shares personal Chrome's process, so at login its window can't be matched to its own start
    -- command; from the menu, app-launch focuses it itself. At login this rule loses to Hyprland's "open where the
    -- process was launched" (personal Chrome's start, within 10 s), so app-launch --login moves it to 7 itself.
    { name = "home-whatsapp",        class = "^chrome-web\\.whatsapp\\.com__-",    workspace = "7 silent" },
    { name = "home-windows-desktop", class = "^Microsoft Windows$",              workspace = "10" },
}
for _, home in ipairs(app_homes) do
    hl.window_rule({ name = home.name, match = { class = home.class }, workspace = home.workspace })
end

-- The full Windows desktop (Alt+D → Windows: WinApps through the native Wayland Remote Desktop client) gets
-- workspace 10 (on the right monitor when docked), in fullscreen like a real Windows screen (Alt+number still
-- leaves). The client connects at a fixed size, that screen's (winapps.conf RDP_FLAGS_WINDOWS /size:1920x1080,
-- local): it doesn't resize Windows afterwards, and its own /f fullscreen fails here. Static rules (float = false, tile = true) didn't take effect on
-- its window, so this makes it fullscreen as soon as it opens.
hl.on("window.open", function(w)
    if w and w.class == "Microsoft Windows" and (w.fullscreen or 0) == 0 then
        hl.dispatch(hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle", window = w }))
    end
end)
