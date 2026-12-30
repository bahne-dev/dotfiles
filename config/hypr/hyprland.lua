-- ── Common Hyprland config ───────────────────────────────────────────────────
-- Host-specific things (monitors, workspace pinning, scaling, gaming/HDR
-- binds) live in hosts/{work,gaming}.lua. scripts/sh/setup/config.sh
-- symlinks the right one to ~/.config/hypr/host.lua, which is required at
-- the bottom of this file so it can override anything here.
--
-- API reference: share/hypr/stubs/hl.meta.lua in the hyprland package.
-- Check with:    Hyprland --verify-config -c ~/.config/hypr/hyprland.lua

local mod     = "SUPER"
local home    = os.getenv("HOME")
local scripts = home .. "/dotfiles/scripts"
local shaders = home .. "/.config/hypr/shaders"

local exec = hl.dsp.exec_cmd

hl.config({
    misc = {
        disable_splash_rendering = true,
        disable_hyprland_logo    = true,
        vrr                      = 0, -- gaming host sets this per monitor
        focus_on_activate        = true,
    },

    general = {
        layout = "dwindle",
        col = {
            active_border = "rgba(000000ff)",
            -- inactive_border = "rgba(000000ff)",
        },
        allow_tearing = true, -- only tears for windows with `immediate` set
    },

    render = {
        direct_scanout = true,
        non_shader_cm  = 3,
        -- non_shader_cm_interop = 1,
    },

    decoration = {
        rounding = 8,
    },

    cursor = {
        no_hardware_cursors = false,
        use_cpu_buffer      = true,
    },

    input = {
        kb_layout = "us",
        kb_model  = "pc105",

        accel_profile = "flat",
        sensitivity   = 0,

        follow_mouse  = 1,
        mouse_refocus = false,
    },

    xwayland = {
        force_zero_scaling = true,
    },
})

hl.env("XCURSOR_THEME", "Bibata-Modern-Classic")
hl.env("XCURSOR_SIZE", "24")
hl.env("ANKI_WAYLAND", "1")

hl.window_rule({
    name   = "tridactyl-editor",
    match  = { title = "^(tridactyl-editor)$" },
    float  = true,
    size   = { "monitor_w*0.6", "monitor_h*0.6" },
    center = true,
})

hl.window_rule({
    name   = "satty",
    match  = { class = "^(com.gabm.satty)$" },
    float  = true,
    size   = { "monitor_w*0.8", "monitor_h*0.8" },
    center = true,
})

-- ── Autostart ────────────────────────────────────────────────────────────────
-- NOTE: wlsunset is a systemd user service (nixos/modules/profiles/desktop.nix)
-- — don't also start it here.
hl.on("hyprland.start", function()
    hl.exec_cmd("awww-daemon")
    -- wait (max 5s) for the daemon's socket instead of guessing a delay
    hl.exec_cmd("for i in $(seq 50); do awww query >/dev/null 2>&1 && break; sleep 0.1; done; awww img ~/dotfiles/wallpapers/gods-in-his-heaven-oled.png")
    hl.exec_cmd("ironbar")
    hl.exec_cmd("mako")
end)

-- ── Binds ────────────────────────────────────────────────────────────────────
-- hl.bind(keys, dispatcher or function, opts). Useful opts:
-- locked (works on the lockscreen), repeating, release, non_consuming, mouse,
-- transparent, ignore_mods, dont_inhibit, description

-- full-screen shaders (red tint / dim); hardware cursors bypass the shader, so
-- they're turned off while one is active
local function set_shader(path)
    return function()
        hl.config({
            decoration = { screen_shader = path },
            cursor     = { no_hardware_cursors = path ~= "" },
        })
    end
end

hl.bind(mod .. " + M",         set_shader(shaders .. "/red.glsl"))
hl.bind(mod .. " + L",         set_shader(shaders .. "/dim.glsl"))
hl.bind(mod .. " + SHIFT + M", set_shader(""))

-- notifications (mako): dismiss
hl.bind(mod .. " + Escape", exec("makoctl dismiss"))

-- TODO: add <C-o> to go back to previous workspace if possible
hl.bind(mod .. " + T",                exec("ghostty"))
hl.bind(mod .. " + D",                exec("pkill -x rofi || rofi -show drun"))
hl.bind(mod .. " + F",                exec("firefox"))
hl.bind(mod .. " + SHIFT + F",        exec("firefox-personal"))
hl.bind(mod .. " + Tab",              exec("pkill -x rofi || rofi -show window"))
hl.bind(mod .. " + SHIFT + E",        exec("pkill -x rofi || rofi -show filebrowser"))
hl.bind(mod .. " + P",                exec(scripts .. "/sh/screenshot.sh p"))  -- partial
hl.bind(mod .. " + mouse:276",        exec(scripts .. "/sh/screenshot.sh p"))  -- partial (mouse5 / forward)
hl.bind(mod .. " + CTRL + P",         exec(scripts .. "/sh/screenshot.sh m"))  -- monitor
hl.bind(mod .. " + SHIFT + P",        exec(scripts .. "/sh/screenshot.sh pa")) -- partial + annotate
hl.bind(mod .. " + CTRL + SHIFT + P", exec(scripts .. "/sh/screenshot.sh ma")) -- monitor + annotate
hl.bind("CTRL + SHIFT + Escape",      exec("btm"))

hl.bind(mod .. " + S",  hl.dsp.window.float({ action = "toggle" }))
hl.bind(mod .. " + Q",  hl.dsp.window.close())
hl.bind("ALT + Return", hl.dsp.window.fullscreen())
hl.bind("CTRL + 1",     exec([[sh -c 'echo \"Teodor Đurić\" | wl-copy']]))
hl.bind("CTRL + 2",     exec([[sh -c 'echo \"djuric.teodor25@gmail.com\" | wl-copy']]))

-- hjkl: focus / move window / resize
local directions = {
    h = { dir = "left",  x = -30, y = 0 },
    j = { dir = "down",  x = 0,   y = 30 },
    k = { dir = "up",    x = 0,   y = -30 },
    l = { dir = "right", x = 30,  y = 0 },
}
for key, d in pairs(directions) do
    hl.bind(mod .. " + CTRL + " .. key,         hl.dsp.focus({ direction = d.dir }))
    hl.bind(mod .. " + CTRL + SHIFT + " .. key, hl.dsp.window.move({ direction = d.dir }))
    hl.bind(mod .. " + ALT + " .. key,          hl.dsp.window.resize({ x = d.x, y = d.y, relative = true }), { repeating = true })
end

hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })
hl.bind(mod .. " + Z",         hl.dsp.window.drag(),   { mouse = true })
hl.bind(mod .. " + X",         hl.dsp.window.resize(), { mouse = true })

-- media / volume (pipewire)
hl.bind("XF86AudioMute",        exec("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),          { locked = true })
hl.bind("XF86AudioMicMute",     exec("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),        { locked = true })
hl.bind("XF86AudioPlay",        exec("playerctl play-pause"),                                { locked = true })
hl.bind("XF86AudioPause",       exec("playerctl play-pause"),                                { locked = true })
hl.bind("XF86AudioNext",        exec("playerctl next"),                                      { locked = true })
hl.bind("XF86AudioPrev",        exec("playerctl previous"),                                  { locked = true })
hl.bind("XF86AudioLowerVolume", exec("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),           { locked = true, repeating = true })
hl.bind("XF86AudioRaiseVolume", exec("wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+"),    { locked = true, repeating = true })

-- workspaces: index = workspace number, value = key
-- mod: switch   mod+shift: move window and follow   mod+alt: move window silently
for ws, key in ipairs({ "1", "2", "3", "4", "5", "6", "n", "h", "k", "j" }) do
    hl.bind(mod .. " + " .. key,         hl.dsp.focus({ workspace = ws }))
    hl.bind(mod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = ws }))
    -- mod+alt+hjk also resize (above); both fire, same as in the old config
    hl.bind(mod .. " + ALT + " .. key,   hl.dsp.window.move({ workspace = ws, follow = false }))
end

-- ── Host-specific config (must stay last so it can override) ─────────────────
require("host")
