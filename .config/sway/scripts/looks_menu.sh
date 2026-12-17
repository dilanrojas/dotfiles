#!/usr/bin/env bash
SCRIPTS=~/.config/sway/scripts
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

ITEMS=(
  "󱥚  Theme::sh $SCRIPTS/sway_theme.sh"
  "  Wallpaper::sh $SCRIPTS/wallpaper_picker.sh"
  "  Toggle Gaps::$SCRIPTS/toggle_smart_gaps.sh"
)

CHOICE=$(printf "%s\n" "${ITEMS[@]}" | "$SCRIPT_DIR/rofi.sh" -L -p "Looks")

if [[ -n "$CHOICE" ]]; then
  for item in "${ITEMS[@]}"; do
    label="${item%%::*}"
    cmd="${item#*::}"
    if [[ "$label" == "$CHOICE" ]]; then
      eval "$cmd"
      break
    fi
  done
fi
