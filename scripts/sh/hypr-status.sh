#!/usr/bin/env bash
# hypr-status.sh — expose Hyprland's per-monitor render state to MangoHud.
#
# Started on hyprland.start in hosts/gaming.lua (so it inherits
# HYPRLAND_INSTANCE_SIGNATURE — a systemd user unit wouldn't have it).
#
# Writes:
#   ~/.cache/hypr-status               one line, shown by MangoHud's `exec=`
#   ~/mangohud-logs/hyprland-DATE.csv  one row per state CHANGE; join against
#                                      MangoHud's CSVs by timestamp
#
# Why a file and not `exec=hyprctl ...` in MangoHud.conf: Proton games run
# inside Steam's pressure-vessel container, where hyprctl from /nix/store
# isn't reliably visible. $HOME is shared, so the game side just `cat`s.
#
# Fields (focused monitor, from `hyprctl monitors -j`):
#   DS     direct scanout on/off; when off, why (WINDOWED, CANDIDATE, RECORD, …)
#   VRR    adaptive sync currently active
#   tear   actively tearing (needs allow_tearing + `immediate` windowrule +
#          the game presenting in IMMEDIATE mode — see present_mode in the HUD)
#
# Needs: hyprctl, jq (cli-qol.nix).

set -euo pipefail

status="$HOME/.cache/hypr-status"
logdir="$HOME/mangohud-logs"
interval="${HYPR_STATUS_INTERVAL:-0.5}"

mkdir -p "$(dirname "$status")" "$logdir"

# -> two lines: [0] HUD text, [1] CSV row.
# directScanoutTo is a hex pointer string; "0" means nothing is scanned out.
# *BlockedBy are arrays of reasons, or null when nothing blocks.
read -r -d '' JQ <<'EOF' || true # read -d '' returns 1 at EOF
.[] | select(.focused) |
  (if .directScanoutTo != "0" then "on" else "off" end) as $ds |
  ((.directScanoutBlockedBy // []) | join("+")) as $dsb |
  ((.tearingBlockedBy       // []) | join("+")) as $tb  |
  "DS \($ds)\(if $dsb != "" then " (\($dsb))" else "" end) | VRR \(.vrr) | tear \(.activelyTearing)",
  ([$ds, $dsb, .vrr, .activelyTearing, $tb] | @csv)
EOF

prev=""
while sleep "$interval"; do
    mapfile -t r < <(hyprctl monitors -j 2>/dev/null | jq -r "$JQ" 2>/dev/null)
    [[ ${#r[@]} -eq 2 ]] || continue

    # atomic replace, so MangoHud never reads a half-written line
    printf '%s\n' "${r[0]}" >"$status.tmp" && mv -f "$status.tmp" "$status"

    if [[ ${r[1]} != "$prev" ]]; then
        log="$logdir/hyprland-$(date +%F).csv"
        [[ -s $log ]] || echo "time,direct_scanout,ds_blocked_by,vrr,tearing,tearing_blocked_by" >"$log"
        echo "$(date +%FT%T.%3N),${r[1]}" >>"$log"
        prev=${r[1]}
    fi
done
