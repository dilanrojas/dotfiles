#!/usr/bin/env bash
TERMINAL="alacritty --class float -e"
CFG=~/.config/sway
SCRIPTS="$CFG/scripts"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

ITEMS=(
  "󰍹  Monitors::$TERMINAL nvim $CFG/config.d/01-monitors"
  "󰌌  Keybindings::$TERMINAL nvim $CFG/config.d/04-keybindings"
  "󰍽  Input::$TERMINAL nvim $CFG/config.d/05-input"
  "  Autostart::$TERMINAL nvim $CFG/config.d/03-autostart"
  "󰗀  Variables::$TERMINAL nvim $CFG/config.d/02-variables"
  "  Looks::$TERMINAL nvim $CFG/config.d/06-looks"
  "  Window Rules::$TERMINAL nvim $CFG/config.d/07-rules"
  "  Scripts Folder::$TERMINAL nvim $CFG/scripts"
)

CHOICE=$(printf "%s\n" "${ITEMS[@]}" | "$SCRIPT_DIR/rofi.sh" -L -p "Sway")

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
