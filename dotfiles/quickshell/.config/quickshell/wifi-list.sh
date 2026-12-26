#!/bin/sh
# Wi-Fi state for WifiPicker.qml. Pass "rescan" to ask NetworkManager for a fresh
# scan first (takes a few seconds; harmless if NM refuses because it just scanned).
# Prints tab-separated lines:
#   RADIO   <on|off>
#   ACTIVE  <uuid of the active wifi connection, or empty>
#   AP      <1|0 in use>  <1|0 saved profile>  <signal 0-100>  <security>  <bssid>  <freq MHz>  <channel>  <ssid>
# One AP line per radio (BSSID); the picker shows one row per radio when an SSID has several.

[ "$1" = rescan ] && nmcli device wifi rescan >/dev/null 2>&1

printf 'RADIO\t%s\n' "$(nmcli radio wifi 2>/dev/null | sed 's/enabled/on/;s/disabled/off/')"

active=""
saved=""
# NAME may contain ':', so ask for UUID/TYPE/ACTIVE only and look SSIDs up by UUID
for line in $(nmcli -t -f UUID,TYPE,ACTIVE connection show 2>/dev/null); do
    uuid=${line%%:*}; rest=${line#*:}; type=${rest%%:*}; act=${rest#*:}
    [ "$type" = 802-11-wireless ] || continue
    [ "$act" = yes ] && active=$uuid
    ssid=$(nmcli -g 802-11-wireless.ssid connection show "$uuid" 2>/dev/null | sed 's/\\\(.\)/\1/g')
    saved="$saved$ssid
"
done
printf 'ACTIVE\t%s\n' "$active"

# -e no: no escaping. BSSID is the only field with ':' before SSID and is always 17
# chars (six hex pairs), so peel it off by count; SSID is last, so it keeps the rest.
nmcli -t -e no -f IN-USE,BSSID,FREQ,CHAN,SIGNAL,SECURITY,SSID device wifi list --rescan no 2>/dev/null |
while IFS= read -r line; do
    inuse=${line%%:*}; line=${line#*:}
    bssid=$(printf '%s' "$line" | cut -c1-17); line=$(printf '%s' "$line" | cut -c19-)
    freq=${line%%:*};   line=${line#*:}; freq=${freq%% *}
    chan=${line%%:*};   line=${line#*:}
    signal=${line%%:*}; line=${line#*:}
    sec=${line%%:*};    ssid=${line#*:}
    [ -n "$ssid" ] || continue            # hidden network
    [ "$inuse" = "*" ] && inuse=1 || inuse=0
    printf '%s\n' "$saved" | grep -qxF -- "$ssid" && known=1 || known=0
    printf 'AP\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$inuse" "$known" "$signal" "$sec" "$bssid" "$freq" "$chan" "$ssid"
done
