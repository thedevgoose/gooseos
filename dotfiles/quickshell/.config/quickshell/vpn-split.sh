#!/bin/sh
# Default new NetworkManager VPN profiles to split tunneling, so connecting one
# doesn't hijack the default route (and every other app's traffic).
# Run alongside vpn-list.sh from shell.qml's VPN poll.
#
# Each profile is handled once, tracked by UUID in $seen. To make a profile full
# tunnel on purpose afterwards, just set it back; this won't touch it again:
#   nmcli connection modify "<name>" ipv4.never-default no ipv6.never-default no

state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/quickshell"
seen="$state_dir/vpn-split-seen"
mkdir -p "$state_dir" && touch "$seen" || exit 0

nmcli -t -f UUID,TYPE,NAME connection show 2>/dev/null | while IFS=: read -r uuid type name; do
    case "$type" in
        vpn|wireguard) ;;
        *) continue ;;
    esac
    grep -qxF "$uuid" "$seen" && continue
    if nmcli connection modify "$uuid" ipv4.never-default yes ipv6.never-default yes 2>/dev/null; then
        echo "$uuid" >> "$seen"
        command -v notify-send >/dev/null &&
            notify-send -a "Network" "VPN set to split tunnel" "$name: only its own routes go over the VPN."
    fi
done
exit 0
