#!/usr/bin/env bash
# Turn the laptop panel off when the lid is closed AND an external monitor is connected.
PANEL="eDP-1"
LID=$(ls /proc/acpi/button/lid/*/state | head -n1)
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
