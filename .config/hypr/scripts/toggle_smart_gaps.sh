#!/usr/bin/env bash
# toggle_smart_gaps.sh — comment/uncomment only the "Smart gaps" block in
# looks.lua. Everything else is left untouched.
set -euo pipefail

usage() {
  echo "Usage: $(basename "$0") [on|off]" >&2
  echo "  on   - enable smart gaps (uncomment the smart-gaps block)"
  echo "  off  - disable smart gaps (comment out the smart-gaps block)"
  echo "  (no argument) - toggle"
  exit 1
}

MODE_ARG=""

if [[ $# -gt 1 ]]; then
  usage
elif [[ $# -eq 1 ]]; then
  case "$1" in
  on | off) MODE_ARG="$1" ;;
  -h | --help) usage ;;
  *)
    echo "Invalid argument: $1" >&2
    usage
    ;;
  esac
fi

LOOKS_FILE="$HOME/.config/hypr/config/looks.lua"

[[ -f "$LOOKS_FILE" ]] || {
  echo "Missing file: $LOOKS_FILE" >&2
  exit 1
}

# Detect current state from the smart-gap rules: uncommented == on.
if grep -q '^hl\.workspace_rule({ workspace = "w\[tv1\]"' "$LOOKS_FILE"; then
  CURRENTLY_ON=true
else
  CURRENTLY_ON=false
fi

if [[ -z "$MODE_ARG" ]]; then
  if [[ "$CURRENTLY_ON" == true ]]; then
    MODE_ARG="off"
  else
    MODE_ARG="on"
  fi
fi

# No-op if already in the requested state.
if [[ "$MODE_ARG" == "on" && "$CURRENTLY_ON" == true ]]; then
  echo "Smart gaps already enabled."
  exit 0
fi
if [[ "$MODE_ARG" == "off" && "$CURRENTLY_ON" == false ]]; then
  echo "Smart gaps already disabled."
  exit 0
fi

TMP="$LOOKS_FILE.tmp"
trap 'rm -f "$TMP"' EXIT

# Toggle only the block between the "-- Smart gaps" marker and the
# "-- Default animations" comment. Empty lines and unrelated commented lines
# are left alone.
if ! awk -v target="$MODE_ARG" '
  $0 ~ "^-- Smart gaps[[:space:]]*$" { in_smart = 1; seen_smart = 1 }
  in_smart && $0 ~ "^-- Default animations" { in_smart = 0 }
  in_smart && target == "off" && $0 != "" && $0 !~ "^--[[:space:]]" {
    print "-- " $0
    next
  }
  in_smart && target == "on" && $0 ~ "^-- " &&
    $0 !~ "^-- Smart gaps[[:space:]]*$" && $0 !~ "^-- Default animations" {
    sub(/^-- /, "")
    print
    next
  }
  { print }
  END { if (!seen_smart) exit 42 }
' "$LOOKS_FILE" >"$TMP"; then
  echo "Failed to update $LOOKS_FILE: unexpected layout (nothing changed)" >&2
  exit 1
fi

chmod --reference="$LOOKS_FILE" "$TMP"
mv "$TMP" "$LOOKS_FILE"
trap - EXIT

hyprctl reload || echo "Warning: hyprctl reload failed (not running under Hyprland?)" >&2

if [[ "$MODE_ARG" == "on" ]]; then
  echo "Smart gaps enabled."
else
  echo "Smart gaps disabled."
fi
