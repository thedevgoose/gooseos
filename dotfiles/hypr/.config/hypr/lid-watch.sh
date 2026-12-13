#!/usr/bin/env bash
# Turn the laptop panel off when the lid is closed AND an external monitor is connected.
# (Polls the lid state because Hyprland's lid-switch binds never fired on this laptop.)
# PANEL / LID can be overridden from the environment for testing, e.g. with a fake lid file.
PANEL="${PANEL:-eDP-1}"
LID="${LID:-$(ls /proc/acpi/button/lid/*/state 2>/dev/null | head -n1)}"
# No lid sensor (desktop, or the VM): nothing to watch.
[ -r "$LID" ] || exit 0
last=$(awk '{print $2}' "$LID")
while sleep 1; do
  state=$(awk '{print $2}' "$LID")
  [ "$state" = "$last" ] && continue
  last=$state
  if [ "$state" = "closed" ]; then
    if [ "$(hyprctl monitors | grep -c '^Monitor')" -gt 1 ]; then
      hyprctl eval "hl.monitor({ output = \"$PANEL\", disabled = true })"
    fi
  else
    hyprctl eval "hl.monitor({ output = \"$PANEL\", disabled = false, mode = \"preferred\", position = \"auto\", scale = \"auto\" })"
  fi
done
