#!/usr/bin/env bash
# VM ONLY (VMware): keep the Wayland and X11 clipboards in sync.
#
# VMware's clipboard agent (vmware-user) only talks X11 (through XWayland), and
# Hyprland doesn't reliably pass the clipboard between X11 and Wayland apps.
# This copies text both ways so host<->VM copy/paste reaches foot, Quickshell etc.
# Started from hyprland.lua; delete this file once the VM is gone.
#
# Needs: wl-clipboard, xclip, clipnotify. Text only (no images).

export DISPLAY="${DISPLAY:-:0}"
last="${XDG_RUNTIME_DIR:-/tmp}/vm-clipboard-sync.last"   # hash of the last text we synced
# Push stdin to the other side unless it's what we just synced
# (stops the two directions from bouncing the same text back and forth).
sync_to() {
    local text hash
    text=$(cat; printf x); text=${text%x}            # keep trailing newlines
    [ -z "$text" ] && return
    hash=$(printf %s "$text" | sha1sum)
    [ "$hash" = "$(cat "$last")" ] && return
    printf %s "$hash" > "$last"
    if [ "$1" = x11 ]; then
        printf %s "$text" | xclip -selection clipboard -i >/dev/null 2>&1 9>&-
    else
        printf %s "$text" | wl-copy >/dev/null 2>&1 9>&-
    fi
}

case "$1" in
    # wl-paste --watch runs "$0 --to-x11" with the new clipboard on stdin
    --to-x11) sync_to x11; exit ;;
esac

# Only one copy at a time.
exec 9> "${XDG_RUNTIME_DIR:-/tmp}/vm-clipboard-sync.lock"
flock -n 9 || exit 0
: > "$last"

# Wayland -> X11 (VM -> Mac)
wl-paste --type text --watch "$0" --to-x11 &
trap 'kill $! 2>/dev/null' EXIT

# X11 -> Wayland (Mac -> VM): clipnotify returns each time the X11 clipboard changes
while clipnotify -s clipboard; do
    xclip -selection clipboard -o 2>/dev/null | sync_to wayland
done
