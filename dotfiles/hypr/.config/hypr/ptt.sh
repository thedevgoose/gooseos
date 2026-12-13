#!/usr/bin/env bash
# Push-to-talk: unmute the mic while held, mute when released
case "$1" in
  down) wpctl set-mute @DEFAULT_AUDIO_SOURCE@ 0 ;;
  up)   wpctl set-mute @DEFAULT_AUDIO_SOURCE@ 1 ;;
esac
