#!/bin/sh
# Text for hyprlock labels (Pango markup). Used by hyprlock.conf.
#   lock-status.sh status   -> "[OK] LINK UP · VPN UP          LOCKED SINCE 10:41 PM"
#   lock-status.sh battery  -> "GOOSE-01 · BAT 87% +"
OK='#2ee6c5'; WARN='#ff4fa3'
WIDTH=54   # characters across the access box (monospace)

tag() { # tag <ok:0|1> <text>
    if [ "$1" = 1 ]; then printf "<span foreground='%s'>[OK]</span> %s" "$OK" "$2"
    else printf "<span foreground='%s'>[!!]</span> %s" "$WARN" "$2"; fi
}

case "$1" in
status)
    if ip route show default 2>/dev/null | grep -q .; then l=1; lt="LINK UP"; else l=0; lt="LINK DOWN"; fi
    if ip -o link show up 2>/dev/null | grep -qE '^[0-9]+: (tun|tap|wg|tailscale|proton|nordlynx)'; then v=1; vt="VPN UP"; else v=0; vt="VPN DOWN"; fi
    # time hyprlock started = when the session was locked
    pid=$(pgrep -xo hyprlock)
    # (was formatted as UTC/Zulu to match the bar; now local time, 12h with AM/PM)
    # since=$( [ -n "$pid" ] && date -u -d "@$(date -d "$(ps -o lstart= -p "$pid")" +%s)" +%H:%MZ 2>/dev/null || date -u +%H:%MZ )
    since=$( [ -n "$pid" ] && date -d "@$(date -d "$(ps -o lstart= -p "$pid")" +%s)" +"%I:%M %p" 2>/dev/null || date +"%I:%M %p" )
    left="[..] $lt · [..] $vt"; right="LOCKED SINCE $since"
    pad=$((WIDTH - ${#left} - ${#right})); [ $pad -lt 2 ] && pad=2
    printf "%s · %s%*s%s\n" "$(tag $l "$lt")" "$(tag $v "$vt")" "$pad" "" "$right"
    ;;
battery)
    b=$(ls -d /sys/class/power_supply/BAT* 2>/dev/null | head -1)
    if [ -n "$b" ]; then
        pct=$(cat "$b/capacity"); st=$(cat "$b/status")
        [ "$st" = Charging ] || [ "$st" = Full ] && plus=" +" || plus=""
        echo "GOOSE-01 · BAT ${pct}%${plus}"
    else
        echo "GOOSE-01 · BAT --"
    fi
    ;;
esac
