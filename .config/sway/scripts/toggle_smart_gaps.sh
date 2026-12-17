#!/usr/bin/env bash
# toggle_smart_gaps.sh — toggle smart gaps / smart borders in Sway config.d/06-looks.
set -euo pipefail

usage() {
  echo "Usage: $(basename "$0") [on|off]" >&2
  echo "  on   - enable smart gaps and smart borders"
  echo "  off  - disable smart gaps and smart borders"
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

LOOKS_FILE="$HOME/.config/sway/config.d/06-looks"

[[ -f "$LOOKS_FILE" ]] || {
  echo "Missing file: $LOOKS_FILE" >&2
  exit 1
}

if grep -Eq '^[[:space:]]*smart_gaps[[:space:]]+(on|inverse_outer)' "$LOOKS_FILE"; then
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

if [[ "$MODE_ARG" == "on" && "$CURRENTLY_ON" == true ]]; then
  echo "Smart gaps already enabled."
  exit 0
fi
if [[ "$MODE_ARG" == "off" && "$CURRENTLY_ON" == false ]]; then
  echo "Smart gaps already disabled."
  exit 0
fi

if [[ "$MODE_ARG" == "on" ]]; then
  GAPS_VAL="on"
  BORDERS_VAL="on"
else
  GAPS_VAL="off"
  BORDERS_VAL="off"
fi

# Ensure the lines exist, then update them in place.
if ! grep -Eq '^[[:space:]]*smart_gaps[[:space:]]+' "$LOOKS_FILE"; then
  printf '\nsmart_gaps %s\n' "$GAPS_VAL" >> "$LOOKS_FILE"
else
  sed -i -E "s/^[[:space:]]*smart_gaps[[:space:]]+.*/smart_gaps ${GAPS_VAL}/" "$LOOKS_FILE"
fi

if ! grep -Eq '^[[:space:]]*smart_borders[[:space:]]+' "$LOOKS_FILE"; then
  printf 'smart_borders %s\n' "$BORDERS_VAL" >> "$LOOKS_FILE"
else
  sed -i -E "s/^[[:space:]]*smart_borders[[:space:]]+.*/smart_borders ${BORDERS_VAL}/" "$LOOKS_FILE"
fi

swaymsg reload >/dev/null 2>&1 || echo "Warning: swaymsg reload failed (not running under Sway?)" >&2

if [[ "$MODE_ARG" == "on" ]]; then
  echo "Smart gaps enabled."
else
  echo "Smart gaps disabled."
fi
