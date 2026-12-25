#!/bin/sh
# Link/VPN status for the bar's NET panel (NetworkPanel.qml), polled by shell.qml.
# Same VPN-interface heuristic as hypr/lock-status.sh: tun/tap/wg/tailscale/proton/nordlynx.
# Prints KEY=VALUE lines; order matters to nothing, each line is parsed independently.

iface=$(ip route show default 2>/dev/null | awk '{print $5; exit}')
if [ -n "$iface" ]; then
    ip4=$(ip -4 -o addr show dev "$iface" 2>/dev/null | awk '{print $4}' | cut -d/ -f1 | head -1)
    echo "LINK_UP=1"
    echo "LINK_IFACE=$iface"
    echo "LINK_IP=${ip4:---}"
else
    echo "LINK_UP=0"
    echo "LINK_IFACE=--"
    echo "LINK_IP=--"
fi

vpn_iface=$(ip -o link show up 2>/dev/null \
    | sed -n 's/^[0-9]*: \([a-zA-Z0-9@._-]*\):.*/\1/p' \
    | grep -E '^(tun|tap|wg|tailscale|proton|nordlynx)' | head -1)
if [ -n "$vpn_iface" ]; then
    vpn_ip=$(ip -4 -o addr show dev "$vpn_iface" 2>/dev/null | awk '{print $4}' | cut -d/ -f1 | head -1)
    echo "VPN_UP=1"
    echo "VPN_IFACE=$vpn_iface"
    echo "VPN_IP=${vpn_ip:---}"
else
    echo "VPN_UP=0"
    echo "VPN_IFACE=--"
    echo "VPN_IP=--"
fi

# Wi-Fi: SSID + signal of the access point we're on (-e no: SSID is last, may contain ':')
wifi=$(nmcli -t -e no -f ACTIVE,SIGNAL,SSID device wifi list --rescan no 2>/dev/null | sed -n 's/^yes://p' | head -1)
if [ -n "$wifi" ]; then
    echo "WIFI_UP=1"
    echo "WIFI_SIGNAL=${wifi%%:*}"
    echo "WIFI_SSID=${wifi#*:}"
else
    echo "WIFI_UP=0"
    echo "WIFI_SIGNAL=0"
    echo "WIFI_SSID=--"
fi
