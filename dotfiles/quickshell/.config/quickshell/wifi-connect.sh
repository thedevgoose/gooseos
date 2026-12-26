#!/bin/sh
# Connect to / forget a Wi-Fi network for WifiPicker.qml.
#   wifi-connect.sh connect <ssid> [bssid]   password (if any) comes from $WIFI_PSK
#       With a BSSID, only that radio is tried for this attempt; the saved profile is
#       left unpinned so it can still roam between radios later.
#   wifi-connect.sh forget  <ssid>
# Prints one result line and exits 0 on success:
#   OK      <message>
#   NEEDPW  <message>    (secured network, no/wrong password)
#   ERR     <message>
# A profile created by a failed first attempt is deleted, so a typo doesn't leave
# a broken saved network behind.

action=$1; ssid=$2; bssid=$3
pw=$WIFI_PSK; unset WIFI_PSK

# UUID of the saved profile whose SSID matches (first one), if any
find_uuid() {
    nmcli -t -f UUID,TYPE connection show 2>/dev/null | while IFS=: read -r uuid type; do
        [ "$type" = 802-11-wireless ] || continue
        s=$(nmcli -g 802-11-wireless.ssid connection show "$uuid" 2>/dev/null | sed 's/\\\(.\)/\1/g')
        [ "$s" = "$ssid" ] && { echo "$uuid"; break; }
    done
}

result() {  # <rc> <nmcli output>
    msg=$(printf '%s\n' "$2" | grep -v '^\s*$' | tail -1 | sed 's/^Error: //')
    if [ "$1" -eq 0 ]; then
        printf 'OK\t%s\n' "Connected to $ssid"; exit 0
    fi
    case "$msg" in
        *[Ss]ecrets*|*[Pp]assword*|*802-11-wireless-security*|*psk*)
            if [ -n "$bssid" ]; then
                printf 'NEEDPW\t%s\n' "Radio $bssid rejected the password. Try another radio? $msg"
            else
                printf 'NEEDPW\t%s\n' "${pw:+Wrong password? }$msg"
            fi ;;
        *) printf 'ERR\t%s\n' "${msg:-connection failed}" ;;
    esac
    exit 1
}

uuid=$(find_uuid)

case "$action" in
forget)
    [ -n "$uuid" ] || { printf 'ERR\tNo saved profile for %s\n' "$ssid"; exit 1; }
    # forget every profile for this SSID, not just the first
    while [ -n "$uuid" ]; do
        nmcli connection delete "$uuid" >/dev/null 2>&1 || break
        uuid=$(find_uuid)
    done
    printf 'OK\tForgot %s\n' "$ssid"
    ;;
connect)
    if [ -n "$uuid" ]; then
        [ -n "$pw" ] && nmcli connection modify "$uuid" wifi-sec.psk "$pw" 2>/dev/null
        if [ -n "$bssid" ]; then
            out=$(nmcli -w 45 connection up "$uuid" ap "$bssid" 2>&1); rc=$?
        else
            out=$(nmcli -w 45 connection up "$uuid" 2>&1); rc=$?
        fi
    else
        set -- device wifi connect "$ssid"
        [ -n "$pw" ] && set -- "$@" password "$pw"
        [ -n "$bssid" ] && set -- "$@" bssid "$bssid"
        out=$(nmcli -w 45 "$@" 2>&1); rc=$?
        new=$(find_uuid)
        if [ $rc -ne 0 ]; then
            [ -n "$new" ] && nmcli connection delete "$new" >/dev/null 2>&1
        elif [ -n "$bssid" ] && [ -n "$new" ]; then
            # "bssid" pins the new profile to that radio; unpin it (the current link stays up)
            nmcli connection modify "$new" 802-11-wireless.bssid "" >/dev/null 2>&1
        fi
    fi
    result $rc "$out"
    ;;
*)
    printf 'ERR\tusage: %s connect|forget <ssid>\n' "$0"; exit 2 ;;
esac
