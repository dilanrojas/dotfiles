#!/usr/bin/env bash
#
# osd.sh — volume / brightness / mic / playerctl controller with swayosd
#
# Usage:
#   osd.sh volume      increase|decrease|toggle-mute
#   osd.sh brightness  increase|decrease
#   osd.sh mic         increase|decrease|toggle-mute
#   osd.sh playerctl   play-pause|next|previous|stop [player]
#
# If a player is given to playerctl, the action and OSD are restricted to it;
# when that player is not running, nothing happens.

set -euo pipefail

ACTION="${1:-}"
VALUE="${2:-}"
PLAYER="${3:-}"

usage() {
  echo "Usage: $(basename "$0") <volume|brightness|mic|playerctl> <value> [player]"
  echo
  echo "  volume      increase | decrease | toggle-mute"
  echo "  brightness  increase | decrease"
  echo "  mic         increase | decrease | toggle-mute"
  echo "  playerctl   play-pause | next | previous | stop [player]"
  exit 1
}

[[ -z "$ACTION" || -z "$VALUE" ]] && usage

# Focused monitor, used so the OSD pops up on the right screen
MONITOR=$(swaymsg -t get_outputs -r 2>/dev/null | jq -r '.[] | select(.focused == true) | .name' | head -n1)

osd() {
  if [[ -n "$MONITOR" ]]; then
    swayosd-client --monitor "$MONITOR" "$@"
  else
    swayosd-client "$@"
  fi
}

volume() {
  case "$VALUE" in
  increase) osd --output-volume raise ;;
  decrease) osd --output-volume lower ;;
  toggle-mute) osd --output-volume mute-toggle ;;
  *) usage ;;
  esac
}

brightness() {
  case "$VALUE" in
  increase) osd --brightness raise ;;
  decrease) osd --brightness lower ;;
  *) usage ;;
  esac
}

mic() {
  case "$VALUE" in
  increase) osd --input-volume raise ;;
  decrease) osd --input-volume lower ;;
  toggle-mute)
    wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle
    osd --input-volume raise
    ;;
  *) usage ;;
  esac
}

playerctl_action() {
  case "$VALUE" in
  play-pause | next | previous | stop | play | pause) ;;
  *) usage ;;
  esac

  if [[ -n "$PLAYER" ]]; then
    playerctl -l 2>/dev/null | grep -Fxq -- "$PLAYER" || return 0
    osd --player "$PLAYER" --playerctl "$VALUE"
  else
    osd --playerctl "$VALUE"
  fi
}

case "$ACTION" in
volume) volume ;;
brightness) brightness ;;
mic) mic ;;
playerctl) playerctl_action ;;
*) usage ;;
esac
