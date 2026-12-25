#!/bin/sh
# Wi-Fi state for WifiPicker.qml. Pass "rescan" to ask NetworkManager for a fresh
# scan first (takes a few seconds; harmless if NM refuses because it just scanned).
# Prints tab-separated lines:
#   RADIO   <on|off>
#   ACTIVE  <uuid of the active wifi connection, or empty>
#   AP      <1|0 in use>  <1|0 saved profile>  <signal 0-100>  <security>  <ssid>
# One AP line per access point; the panel merges duplicates (same SSID, several radios).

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

# -e no: no escaping. SSID is last, so everything after the third ':' is the SSID.
nmcli -t -e no -f IN-USE,SIGNAL,SECURITY,SSID device wifi list --rescan no 2>/dev/null |
while IFS= read -r line; do
    inuse=${line%%:*}; line=${line#*:}
    signal=${line%%:*}; line=${line#*:}
    sec=${line%%:*};    ssid=${line#*:}
    [ -n "$ssid" ] || continue            # hidden network
    [ "$inuse" = "*" ] && inuse=1 || inuse=0
    printf '%s\n' "$saved" | grep -qxF -- "$ssid" && known=1 || known=0
    printf 'AP\t%s\t%s\t%s\t%s\t%s\n' "$inuse" "$known" "$signal" "$sec" "$ssid"
done
