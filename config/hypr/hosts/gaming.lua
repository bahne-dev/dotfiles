-- ── Gaming PC (AMD CPU + AMD GPU) ────────────────────────────────────────────

local mod     = "SUPER"
local display = os.getenv("HOME") .. "/dotfiles/scripts/sh/display.sh"
local status  = os.getenv("HOME") .. "/dotfiles/scripts/sh/hypr-status.sh"

-- Floor: whatever display.sh doesn't set still comes up usable. The named modes
-- below override this; this only matters if the autostart fails or an output the
-- script doesn't manage gets plugged in.
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })

-- Pin the output display.sh drives. Autodetect matches on model (XG32UCWMG),
-- but setting this explicitly removes the guesswork — check `hyprctl monitors`.
-- hl.env("DISPLAY_MONITOR", "DP-1")

-- VRR is set per-monitor in the display.sh modes (comp/cinema use 2, desktop
-- uses 0), so there's no global misc.vrr here — two sources of truth for the
-- same setting is how the old hdr.sh drifted out of sync.

-- let all games bypass the compositor frame queue (lower latency,
-- tearing allowed because general.allow_tearing is on)
hl.window_rule({ match = { class = "^(steam_app_.*)$" }, immediate = true })
-- except this one — FIXME: name the game, 1903340 is unreadable in six months
hl.window_rule({ match = { class = "^(steam_app_1903340)$" }, immediate = false })

-- jump to the running game
hl.bind(mod .. " + G", hl.dsp.focus({ window = "class:^(steam_app_.*)$" }))

-- For in-game HDR use Steam launch options:
--   gamescope --hdr-enabled -f -- %command%

-- gaming    — 1080p @ 480Hz, SDR
hl.bind(mod .. " + F1", hl.dsp.exec_cmd(display .. " comp"))

-- 4K SDR    — 3840x2160 @ 240Hz, sRGB
hl.bind(mod .. " + F2", hl.dsp.exec_cmd(display .. " desktop"))

-- 4K HDR    — 3840x2160 @ 240Hz, HDR, VRR (games)
hl.bind(mod .. " + F3", hl.dsp.exec_cmd(display .. " cinema"))

-- 4K HDR    — 3840x2160 @ 240Hz, HDR, no VRR (film — VRR flickers the OLED)
hl.bind(mod .. " + F4", hl.dsp.exec_cmd(display .. " film"))

hl.on("hyprland.start", function()
    -- Log in at 4K, not 1080p — mod+F1 is one keypress when you sit down to play.
    hl.exec_cmd(display .. " desktop")

    -- Direct scanout / VRR / tearing state for MangoHud's HUD + a change log in
    -- ~/mangohud-logs. See the header of hypr-status.sh.
    hl.exec_cmd(status)
end)
