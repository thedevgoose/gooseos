#!/usr/bin/env bash
# Keeps the laptop panel (eDP-1) in step with the external monitors. The GPU (Skylake) has
# 3 display pipes, so the panel only has to go when 3+ external monitors are connected:
#   3+ externals (docked)            -> panel off
#   fewer (dock unplugged, HDMI only) -> panel back on
# hyprland.lua covers the state at login/reload; this covers plug/unplug while logged in.
#
# Hyprland 0.57.2 caveats this works around:
#  - `hyprctl eval 'hl.monitor(...)'` only queues the rule; it's applied on the next rendered
#    frame. With every screen off nothing renders, so we add a temporary headless output to
#    force a frame, then remove it.
#  - Never `hyprctl reload` to re-enable the panel from the all-screens-off state: if the
#    mode-set fails, Hyprland marks the panel enabled at 0x0 and the reload's blur refresh
#    aborts the compositor.
#  - Nothing applies while Hyprland's VT is in the background, so the script waits until
#    the session is active again (switching to a text console counts as inactive).
# Log: $XDG_RUNTIME_DIR/panel-watch.log
PANEL="${PANEL:-eDP-1}"
KICK="PANELKICK"
LOG="${XDG_RUNTIME_DIR:-/tmp}/panel-watch.log"
PIPES=3   # displays the GPU can drive at once (keep in sync with hyprland.lua)

# No built-in panel (desktop, or the VM): nothing to manage.
compgen -G "/sys/class/drm/card*-$PANEL" >/dev/null || exit 0
# Only one copy (config reloads don't re-run hyprland.start, but be safe).
exec 9>"${XDG_RUNTIME_DIR:-/tmp}/panel-watch.lock"
flock -n 9 || exit 0

log() { echo "$(date '+%F %T') $*" >>"$LOG"; }

# True if enough external monitors are connected (sysfs) that the panel has to make room.
crowded() {
  local s name n=0
  for s in /sys/class/drm/card*-*/status; do
    name=${s%/status}; name=${name##*/}; name=${name#card*-}   # .../card1-HDMI-A-1 -> HDMI-A-1
    case "$name" in eDP-*|LVDS-*|DSI-*) continue ;; esac
    [ "$(cat "$s" 2>/dev/null)" = "connected" ] && n=$((n + 1))
  done
  [ "$n" -ge "$PIPES" ]
}

# Prints "<name> <WxH> <disabled>" for every output Hyprland knows about.
monitors_all() {
  hyprctl monitors all | awk '
    /^Monitor /                  { if (n) print n, sz, dis; n=$2; sz="?"; dis="?" }
    /^\t[0-9]+x[0-9]+@/          { split($1, a, "@"); sz=a[1] }
    /^\tdisabled:/               { dis=$2 }
    END                          { if (n) print n, sz, dis }'
}

# Panel is enabled with a real size?
panel_up() { monitors_all | awk -v p="$PANEL" '$1==p && $3=="false" && $2 !~ /^0x|x0$/ {f=1} END {exit !f}'; }

# Hyprland still has 3+ external outputs enabled (i.e. no free pipe for the panel yet)?
hypr_crowded() {
  monitors_all | awk -v p="$PANEL" -v k="$KICK" -v max="$PIPES" \
    '$1!=p && $1!=k && $1!="FALLBACK" && $3=="false" {n++} END {exit !(n >= max)}'
}

panel_rule() {   # $1 = true/false (disabled)
  if [ "$1" = true ]; then
    hyprctl eval "hl.monitor({ output = \"$PANEL\", disabled = true })"
  else
    hyprctl eval "hl.monitor({ output = \"$PANEL\", disabled = false, mode = \"preferred\", position = \"auto\", scale = \"auto\" })"
  fi >/dev/null
}

# Force a frame so a queued monitor rule gets applied, then wait for $1 (a test command).
apply_and_wait() {
  local test=$1 i
  hyprctl output create headless "$KICK" >/dev/null
  for i in $(seq 1 24); do          # up to ~6s: covers Hyprland's 3 x 1s mode retries
    sleep 0.25
    "$test" && break
  done
  hyprctl output remove "$KICK" >/dev/null 2>&1
  "$test"
}

undock() {
  log "undock: fewer than $PIPES externals in sysfs"
  local i
  for i in $(seq 1 40); do hypr_crowded || break; sleep 0.25; done   # wait up to 10s
  sleep 1                            # let aquamarine hand the freed display pipe to the panel
  panel_up && { log "undock: panel already up"; return; }
  panel_rule false
  if apply_and_wait panel_up; then
    log "undock: panel on ($(monitors_all | awk -v p="$PANEL" '$1==p {print $2}'))"
  else
    # Mode-set failed: don't leave the panel 'enabled at 0x0' (next reload would crash).
    log "undock: FAILED to bring panel up; state: $(monitors_all | tr '\n' ';')"
    panel_rule true
    apply_and_wait panel_down
    command -v notify-send >/dev/null && notify-send -u critical "Laptop screen" \
      "Couldn't turn the built-in screen back on. Log out and back in. Details: $LOG"
  fi
}

panel_down() { ! monitors_all | awk -v p="$PANEL" '$1==p && $3=="false" {f=1} END {exit !f}'; }

dock() {
  log "dock: $PIPES+ externals in sysfs"
  panel_down && { log "dock: panel already off"; return; }
  panel_rule true
  if apply_and_wait panel_down; then log "dock: panel off"; else log "dock: panel still on?! $(monitors_all | tr '\n' ';')"; fi
  sleep 3                            # external outputs retry their mode-set for ~3s
  log "dock: outputs now: $(monitors_all | tr '\n' ';')"
}

# Hyprland can only change outputs while its VT is the active one. On another VT (e.g. a text
# console) mode-sets fail with "Session inactive" and queued rules never apply, so wait.
session_active() {
  [ -z "$XDG_SESSION_ID" ] && return 0
  [ "$(loginctl show-session "$XDG_SESSION_ID" -p Active --value 2>/dev/null)" = yes ]
}

last=""
crowded && last=yes || last=no
log "start: crowded=$last; $(monitors_all | tr '\n' ';')"
was_active=yes
while sleep 0.5; do
  if ! session_active; then
    [ "$was_active" = yes ] && log "session inactive (another VT); pausing"
    was_active=no
    continue
  fi
  crowded && now=yes || now=no
  if [ "$was_active" = no ]; then
    # Back on Hyprland's VT: let it restore outputs, then fix whatever was missed meanwhile.
    was_active=yes
    log "session active again"
    sleep 2
    last=$now
    if [ "$now" = yes ]; then panel_down || dock; else panel_up || undock; fi
    continue
  fi
  [ "$now" = "$last" ] && continue
  last=$now
  if [ "$now" = yes ]; then dock; else undock; fi
done
