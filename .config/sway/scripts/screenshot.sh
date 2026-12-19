#!/usr/bin/env bash
set -euo pipefail

SAVE_DIR="$HOME/Pictures/Screenshots"
mkdir -p "$SAVE_DIR"

WAYFREEZE_PID=""

stop_wayfreeze() {
  if [[ -n "$WAYFREEZE_PID" ]]; then
    kill "$WAYFREEZE_PID" 2>/dev/null || true
    wait "$WAYFREEZE_PID" 2>/dev/null || true
    WAYFREEZE_PID=""
  fi
}

trap stop_wayfreeze EXIT

start_wayfreeze() {
  wayfreeze --hide-cursor >/dev/null 2>&1 &
  WAYFREEZE_PID=$!
  sleep 0.1
}

notify_and_edit() {
  local filepath="$1"
  local filename
  filename="$(basename "$filepath")"

  # -A implies --wait and prints the invoked action's name to stdout.
  # Run in background so this script returns immediately.
  (
    action="$(notify-send \
      -i "$filepath" \
      -a "Screenshot" \
      -A "edit=Edit with Swappy" \
      "Screenshot saved" "You can paste the image from the clipboard")"
    if [[ "$action" == "edit" ]]; then
      swappy -f "$filepath" -o "$filepath"
    fi
  ) &
  disown
}

focused_output() {
  swaymsg -t get_outputs -r 2>/dev/null | jq -r '.[] | select(.focused == true) | .name' | head -n1
}

focused_window_geometry() {
  swaymsg -t get_tree -r 2>/dev/null | jq -r '
    [.. | objects
      | select(.focused? == true and (.type == "con" or .type == "floating_con") and .rect != null)]
    | first
    | if . == null then empty else "\(.rect.x),\(.rect.y) \(.rect.width)x\(.rect.height)" end
  '
}

selection_geometry() {
  local geom
  geom="$(slurp 2>/dev/null)" || return 1
  [[ -n "$geom" ]] || return 1
  printf '%s\n' "$geom"
}

capture_screenshot() {
  local mode="$1"
  local filename
  filename="$(date +'%Y-%m-%d-%H%M%S').png"
  local filepath="$SAVE_DIR/$filename"

  start_wayfreeze

  case "$mode" in
  area)
    local geom
    geom="$(selection_geometry)" || exit 0
    grim -g "$geom" "$filepath" || exit 0
    ;;
  active)
    local geom
    geom="$(focused_window_geometry)"
    [[ -n "$geom" ]] || exit 0
    grim -g "$geom" "$filepath" || exit 0
    ;;
  full)
    local output
    output="$(focused_output)"
    if [[ -n "$output" ]]; then
      grim -o "$output" "$filepath" || exit 0
    else
      grim "$filepath" || exit 0
    fi
    ;;
  *)
    exit 1
    ;;
  esac

  stop_wayfreeze

  [[ -f "$filepath" ]] || exit 0
  wl-copy < "$filepath" 2>/dev/null || true
  notify_and_edit "$filepath"
}

if [[ $# -gt 0 ]]; then
  case "$1" in
  crop) capture_screenshot area ;;
  window) capture_screenshot area ;;
  active) capture_screenshot active ;;
  full) capture_screenshot full ;;
  *)
    echo "Usage: $0 [crop|window|active|full]"
    exit 1
    ;;
  esac
else
  OPTIONS="󰆞  Crop Selection\n  Window Selection\n󰹑  Fullscreen\n  Active Window"
  CHOICE=$(echo -e "$OPTIONS" | "$(dirname "${BASH_SOURCE[0]}")/rofi.sh" -p "Screenshot")
  [[ -z "$CHOICE" ]] && exit 0
  sleep 0.4
  case "$CHOICE" in
  *"Crop Selection"*) capture_screenshot area ;;
  *"Window Selection"*) capture_screenshot area ;;
  *"Fullscreen"*) capture_screenshot full ;;
  *"Active Window"*) capture_screenshot active ;;
  *) exit 0 ;;
  esac
fi
