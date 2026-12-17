#!/usr/bin/env bash
# themes/lib.sh — shared theme application logic for sway_theme.sh
# Source this file; it expects THEMES_DIR / CURRENT_THEME_FILE to be set (they are, below).

: "${XDG_CONFIG_HOME:=$HOME/.config}"
SWAY_DIR="$XDG_CONFIG_HOME/sway"
THEMES_DIR="$SWAY_DIR/themes"
CURRENT_THEME_FILE="$THEMES_DIR/current_theme"

ROFI_ACTIVE="$XDG_CONFIG_HOME/rofi/active_theme.rasi"
WAYBAR_THEME="$XDG_CONFIG_HOME/waybar/theme.css"
SWAYOSD_THEME="$XDG_CONFIG_HOME/swayosd/theme.css"
ALACRITTY_CONF="$XDG_CONFIG_HOME/alacritty/alacritty.toml"
ALACRITTY_ACTIVE="$XDG_CONFIG_HOME/alacritty/active_theme.toml"
DUNST_CONF="$XDG_CONFIG_HOME/dunst/dunstrc"
LOOKS_FILE="$SWAY_DIR/config.d/06-looks"
NVIM_COLORSCHEME="$XDG_CONFIG_HOME/nvim/lua/plugins/colorscheme.lua"

# ---- current theme state ----
CUR_THEME=""
CUR_SYSTEM="dark"

load_current() {
  if [ -f "$CURRENT_THEME_FILE" ]; then
    while IFS='=' read -r k v; do
      case "$k" in
      THEME) CUR_THEME="$v" ;;
      SYSTEM_THEME) CUR_SYSTEM="$v" ;;
      esac
    done <"$CURRENT_THEME_FILE"
  fi
}

write_current() {
  cat >"$CURRENT_THEME_FILE" <<EOF
THEME=$CUR_THEME
SYSTEM_THEME=$CUR_SYSTEM
EOF
}

# ---- per-theme config (config.json) ----
CFG_WALLPAPER=""
CFG_NVIM=""
CFG_SYSTEM="dark"
CFG_ICONS=""
CFG_ACTIVE=""
CFG_INACTIVE=""

read_cfg() {
  local key="$1" f="$THEMES_DIR/$1/config.json"
  [ -f "$f" ] || return 1
  CFG_WALLPAPER=$(jq -r '.wallpaper' "$f")
  CFG_NVIM=$(jq -r '.neovim_scheme' "$f")
  CFG_SYSTEM=$(jq -r '.system_theme // "dark"' "$f")
  CFG_ICONS=$(jq -r '.icons // "Mint-Y-Sand"' "$f")
  CFG_ACTIVE=$(jq -r '.palette.active' "$f")
  CFG_INACTIVE=$(jq -r '.palette.inactive' "$f")
  return 0
}

# ---- generators (write live copies from theme source) ----
gen_rofi() {
  local key="$1" src="$THEMES_DIR/$1/rofi.rasi"
  # Always opaque: force bg/bg-darker to a full ff alpha channel.
  awk '
    /^[[:space:]]*(bg|bg-darker)[[:space:]]*:/ {
      m = match($0, /#[0-9A-Fa-f]{6}/)
      if (m > 0) {
        rest = substr($0, m + 7)
        if (rest ~ /^[0-9A-Fa-f]{2}/) {
          rest = substr(rest, 3)
        }
        $0 = substr($0, 1, m - 1) "#" substr($0, m + 1, 6) "ff" rest
      }
    }
    { print }
  ' "$src" >"$ROFI_ACTIVE"
}

gen_waybar() {
  local key="$1" src="$THEMES_DIR/$1/waybar.css"
  awk '{
    if ($0 ~ /^@define-color bg /) {
      split($0, p, "#")
      gsub(/;.*/, "", p[2])
      printf "@define-color bg #%s;\n", p[2]
    } else { print }
  }' "$src" >"$WAYBAR_THEME"
}

gen_swayosd() {
  local key="$1" src="$THEMES_DIR/$1/swayosd.css"
  cp "$src" "$SWAYOSD_THEME"
}

gen_alacritty() {
  cp "$THEMES_DIR/$1/alacritty.toml" "$ALACRITTY_ACTIVE"
}

apply_dunst() {
  local key="$1" src="$THEMES_DIR/$1/dunstrc"
  local bg fg frame
  bg=$(awk -F'"' '/background =/{print $2}' "$src")
  bg="${bg#\#}"
  bg="${bg:0:6}"
  fg=$(awk -F'"' '/foreground =/{print $2}' "$src")
  fg="${fg#\#}"
  fg="${fg:0:6}"
  frame="${fg}"
  sed -i -E "s/^([[:space:]]*)background[[:space:]]*=[[:space:]]*.*/\1background = \"#${bg}\"/" "$DUNST_CONF"
  sed -i -E "s/^([[:space:]]*)foreground[[:space:]]*=[[:space:]]*.*/\1foreground = \"#${fg}\"/" "$DUNST_CONF"
  sed -i -E "s/^([[:space:]]*)frame_color[[:space:]]*=[[:space:]]*.*/\1frame_color = \"#${frame}\"/" "$DUNST_CONF"
}

apply_looks() {
  local ah ih
  ah="${CFG_ACTIVE#\#}"
  ih="${CFG_INACTIVE#\#}"
  sed -i -E "s/^([[:space:]]*set[[:space:]]+\\\$color_accent[[:space:]]+).*/\\1#${ah}/" "$LOOKS_FILE"
  sed -i -E "s/^([[:space:]]*set[[:space:]]+\\\$color_inactive[[:space:]]+).*/\\1#${ih}/" "$LOOKS_FILE"
}

apply_nvim() {
  # Persist the active theme as colorscheme.lua so the next nvim launch applies
  # it (all themes are pre-installed via themes.lua, so this is just a snippet
  # copy - no Lazy install). Then live-switch any running instance via socket.
  cp "$THEMES_DIR/$1/nvim.lua" "$NVIM_COLORSCHEME"
  local rt="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
  local sock
  for sock in "$rt"/nvim*.0 "$rt"/nvim/*/0; do
    [ -S "$sock" ] || continue
    nvim --server "$sock" --remote-expr "execute('colorscheme $CFG_NVIM') . execute('set background=$CFG_SYSTEM')" 2>/dev/null
  done
}

apply_wallpaper() {
  local key="$1" wp="$THEMES_DIR/$1/wallpapers/$CFG_WALLPAPER"
  [ -f "$wp" ] || return 0
  swaymsg output '*' bg "$wp" fill >/dev/null 2>&1 || true
  sed -i "s|^[[:space:]]*output \* bg .*|output * bg $wp fill|" "$LOOKS_FILE"
}

apply_icons() {
  [ -n "$CFG_ICONS" ] && gsettings set org.gnome.desktop.interface icon-theme "$CFG_ICONS" 2>/dev/null
}

apply_system_theme() {
  local sys="$CFG_SYSTEM"
  [ -n "$sys" ] && bash "$SWAY_DIR/scripts/system_theme.sh" "$sys" "$CFG_ICONS" 2>/dev/null
}

# ---- high level ----
apply_theme() {
  local key="$1"
  CUR_THEME="$key"
  read_cfg "$key" || {
    echo "Theme '$key' not found"
    return 1
  }
  CUR_SYSTEM="$CFG_SYSTEM"
  gen_alacritty "$key"
  gen_rofi "$key"
  gen_waybar "$key"
  gen_swayosd "$key"
  apply_dunst "$key"
  apply_looks "$key"
  apply_nvim "$key"
  apply_wallpaper "$key"
  apply_icons
  apply_system_theme
  write_current
}
