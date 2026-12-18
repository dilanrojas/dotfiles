#!/usr/bin/env bash
# portal_picker.sh — rofi source chooser for xdg-desktop-portal-wlr.
#
# In dmenu mode xdpw sends the sources it can share on stdin, one per line:
#   Monitor: eDP-1 <description>
#   Window: <title> (<identifier>)
# We turn that into a rofi menu with per-row icons and readable labels, then
# print the original line back to xdpw. Escape / an empty list cancels.
set -euo pipefail

mapfile -t sources
((${#sources[@]} == 0)) && exit 0

declare -A output_labels=()
declare -A window_apps=()

if command -v swaymsg >/dev/null 2>&1; then
  while IFS=$'\t' read -r name width height focused; do
    [[ -n "$name" ]] || continue
    label="$name · ${width}×${height}"
    [[ "$focused" == true ]] && label+=" (focused)"
    output_labels["$name"]="$label"
  done < <(swaymsg -t get_outputs -r 2>/dev/null |
    jq -r '.[] | [.name, .rect.width, .rect.height, .focused] | @tsv' 2>/dev/null || true)

  while IFS=$'\t' read -r ident app_id; do
    [[ -n "$ident" ]] && window_apps["$ident"]="${app_id:-}"
  done < <(swaymsg -t get_tree -r 2>/dev/null |
    jq -r '.. | objects | select(.foreign_toplevel_identifier? != null) |
      [.foreign_toplevel_identifier, (.app_id // "")] | @tsv' 2>/dev/null || true)
fi

declare -A app_names=()
declare -A app_icons=()

desktop_field() {
  local file="$1" key="$2"
  awk -F= -v key="$key" '
    /^\[/ { in_entry = ($0 == "[Desktop Entry]"); next }
    in_entry && $1 == key { sub(/^[^=]*=/, ""); print; exit }
  ' "$file"
}

find_desktop_file() {
  local app_id="$1" dir candidate file
  for dir in \
    "$HOME/.local/share/applications" \
    /usr/share/applications \
    /var/lib/flatpak/exports/share/applications \
    "$HOME/.local/share/flatpak/exports/share/applications"; do
    [[ -d "$dir" ]] || continue
    for candidate in "$app_id.desktop" "${app_id,,}.desktop"; do
      file="$dir/$candidate"
      if [[ -f "$file" ]]; then
        printf '%s\n' "$file"
        return 0
      fi
    done
    file="$(grep -rl --include='*.desktop' -F "StartupWMClass=$app_id" "$dir" 2>/dev/null | head -n1 || true)"
    if [[ -n "$file" ]]; then
      printf '%s\n' "$file"
      return 0
    fi
  done
  return 1
}

resolve_app() {
  local app_id="$1"
  [[ -n "$app_id" ]] || return 0
  [[ -n "${app_icons[$app_id]+x}" ]] && return 0

  local icon="" name="" file=""
  if file="$(find_desktop_file "$app_id")"; then
    icon="$(desktop_field "$file" Icon)"
    name="$(desktop_field "$file" Name)"
  fi

  app_icons["$app_id"]="${icon:-$app_id}"
  app_names["$app_id"]="${name:-$app_id}"
}

labels=()
icons=()
targets=()

for line in "${sources[@]}"; do
  case "$line" in
    "Monitor: "*)
      rest="${line#Monitor: }"
      output_name=""
      for candidate in "${!output_labels[@]}"; do
        if [[ "$rest" == "$candidate" || "$rest" == "$candidate "* ]]; then
          output_name="$candidate"
          break
        fi
      done
      if [[ -n "$output_name" ]]; then
        label="${output_labels[$output_name]}"
      else
        label="${rest%% *}"
      fi
      icon="video-display,computer"
      target="$line"
      ;;
    "Window: "*)
      body="${line#Window: }"
      if [[ "$body" =~ ^(.*)\ \(([^()]+)\)$ ]]; then
        title="${BASH_REMATCH[1]}"
        ident="${BASH_REMATCH[2]}"
      else
        title="$body"
        ident=""
      fi

      app_id=""
      [[ -n "$ident" && -n "${window_apps[$ident]+x}" ]] && app_id="${window_apps[$ident]}"
      resolve_app "$app_id"

      app_name=""
      app_icon="preferences-system-windows"
      if [[ -n "$app_id" ]]; then
        app_name="${app_names[$app_id]}"
        app_icon="${app_icons[$app_id]}"
      fi

      label="$title"
      [[ -n "$app_name" && "$app_name" != "$title" ]] && label+=" — $app_name"
      icon="$app_icon,preferences-system-windows,application-x-executable"
      target="$line"
      ;;
    *)
      label="$line"
      icon="application-x-executable"
      target="$line"
      ;;
  esac

  labels+=("$label")
  icons+=("$icon")
  targets+=("$target")
done

count=${#labels[@]}
lines=$((count < 8 ? count : 8))
((lines < 1)) && lines=1
theme="window { width: 560px; } listview { lines: ${lines}; }"

idx=""
if ! idx="$(
  for i in "${!labels[@]}"; do
    printf '%s\0icon\x1f%s\n' "${labels[$i]}" "${icons[$i]}"
  done | rofi -dmenu -i -no-custom -show-icons -format i \
    -p "Share screen" -theme-str "$theme"
)"; then
  exit 0
fi

[[ "$idx" =~ ^[0-9]+$ ]] || exit 0
((idx >= 0 && idx < count)) || exit 0
printf '%s\n' "${targets[$idx]}"
