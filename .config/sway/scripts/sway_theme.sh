#!/usr/bin/env bash
# sway_theme.sh — switch Sway theme. Source of truth: ~/.config/sway/themes/<key>/
set -o pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
source "$HOME/.config/sway/themes/lib.sh"

# ------------------------------------------------------------------------------
# Theme menu (when no argument is given)
# ------------------------------------------------------------------------------
if [ -z "${1:-}" ]; then
  MENU_ITEMS=$(jq -r --arg base "$THEMES_DIR" '
    (input_filename | capture(".*/(?<k>[^/]+)/config.json") | .k) as $key
    | "\($key)\t\(.label // $key)\\x00icon\\x1f\($base)/\($key)/preview.png"
  ' "$THEMES_DIR"/*/config.json)
  MENU_ITEMS="${MENU_ITEMS%\\n}"

  THEME=$(
    echo -e "$MENU_ITEMS" | rofi -dmenu -i -p "Theme" -display-columns 2 \
      -theme-str '
        window { width: 1280px; }
        listview { columns: 4; lines: 1; }
        element { orientation: vertical; padding: 8px; spacing: 0px; }
        element-icon { size: 28ch; }
        element-text { enabled: true; horizontal-align: 0.5; padding: 0px 0px 15px 0px; }
      ' |
      cut -f1
  )
  [ -z "$THEME" ] && exit 0
else
  THEME="$1"
fi

if [ ! -f "$THEMES_DIR/$THEME/config.json" ]; then
  echo "Error: Theme '$THEME' not found in $THEMES_DIR"
  exit 1
fi

load_current
apply_theme "$THEME"

# Reload Sway so borders / wallpaper from config.d/06-looks take effect
swaymsg reload >/dev/null 2>&1 || true

# Restart Waybar so the new theme colors load
pkill -x waybar 2>/dev/null || true
waybar >/dev/null 2>&1 &

# Restart OSD server so the new colors load
pkill swayosd-server 2>/dev/null || true
swayosd-server >/dev/null 2>&1 &

# Reload dunst so the new colors load
if systemctl --user is-active --quiet dunst 2>/dev/null; then
  systemctl --user restart dunst >/dev/null 2>&1 || true
else
  pkill dunst 2>/dev/null || true
  (dunst >/dev/null 2>&1 &)
fi

echo "Theme set to $THEME"
