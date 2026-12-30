-- ── Work laptop (Dell Precision, Intel + Nvidia PRIME, hidpi) ────────────────

hl.config({
    input = {
        tablet = {
            output = "current",
        },
    },
})

hl.bind("SUPER + backslash", hl.dsp.exec_cmd("systemctl --user is-active -q touchpad-abs && systemctl --user stop touchpad-abs || systemctl --user start touchpad-abs"))

hl.monitor({ output = "DP-3",  mode = "3840x2160@60", position = "0x0",    scale = 1.5 })
hl.monitor({ output = "DP-2",  mode = "3840x2160@60", position = "2560x0", scale = 1.5 })
hl.monitor({ output = "eDP-1", mode = "3840x2400@60", position = "5120x0", scale = 2 })

-- hl.monitor({ output = "DP-3",  mode = "3840x2160@120", position = "0x0",    scale = 1.5 })
-- hl.monitor({ output = "DP-2",  mode = "3840x2160@60",  position = "2560x0", scale = 1 })
-- hl.monitor({ output = "eDP-1", disabled = true })

-- hl.monitor({ output = "DP-3",  mode = "1920x1080@240", position = "0x0", scale = 1 })
-- hl.monitor({ output = "DP-2",  disabled = true })
-- hl.monitor({ output = "eDP-1", disabled = true })

hl.workspace_rule({ workspace = "1",  monitor = "DP-3" })
hl.workspace_rule({ workspace = "2",  monitor = "DP-3" })
hl.workspace_rule({ workspace = "3",  monitor = "DP-3" })
hl.workspace_rule({ workspace = "7",  monitor = "DP-3" })
hl.workspace_rule({ workspace = "8",  monitor = "eDP-1" })
hl.workspace_rule({ workspace = "9",  monitor = "DP-2" })
hl.workspace_rule({ workspace = "10", monitor = "DP-2" })

hl.window_rule({
    name      = "work-ff",
    match     = { class = "^(firefox)$" },
    workspace = "9",
})

hl.window_rule({
    name      = "personal-ff",
    match     = { class = "^(firefox-personal)$" },
    workspace = "8",
})

-- hidpi scaling for X/GTK/Qt apps
hl.env("GDK_SCALE", "2")
hl.env("QT_AUTO_SCREEN_SCALE_FACTOR", "1")
hl.env("QT_SCALE_FACTOR", "1.5")

-- laptop brightness keys
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl set 5%+"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl set 5%-"), { locked = true, repeating = true })

-- don't auto-connect warp on boot
hl.on("hyprland.start", function()
    hl.exec_cmd("warp-cli disconnect")
end)
