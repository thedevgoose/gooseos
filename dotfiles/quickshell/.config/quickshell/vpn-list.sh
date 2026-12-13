#!/bin/sh
# VPN connections known to NetworkManager, for the NET panel's "VPN CONNECTIONS" list.
# One line per connection: "<1|0 active>\t<name>"
active=$(nmcli -t -f NAME connection show --active 2>/dev/null)

nmcli -t -f NAME,TYPE connection show 2>/dev/null | while IFS=: read -r name type; do
    case "$type" in
        vpn|wireguard) ;;
        *) continue ;;
    esac
    if printf '%s\n' "$active" | grep -qxF "$name"; then
        printf '1\t%s\n' "$name"
    else
        printf '0\t%s\n' "$name"
    fi
done
