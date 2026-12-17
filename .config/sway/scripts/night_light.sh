#!/usr/bin/env bash
# Night light toggle - wlsunset based, with automatic 19:00-07:30 schedule.
# - Automatic: `wlsunset -s 19:00 -S 07:30 -t 4800` started from Sway autostart
# - Manual: toggle bypasses the schedule with a forced warm temperature or kills wlsunset
# Dependencies: wlsunset (wlr-gamma-control)
set -euo pipefail

WAYBAR_SIGNAL=10
STATE_FILE="/tmp/nightlight.state"
CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}"
CACHE_FILE="$CACHE_DIR/nightlight.state"
TIMER_PID_FILE="$CACHE_DIR/nightlight.timer.pid"
TIMER_TOKEN_FILE="$CACHE_DIR/nightlight.timer.token"
TEMPERATURE=4800
SUNSET="19:00"
SUNRISE="07:30"
SCRIPT_PATH="$HOME/.config/sway/scripts/night_light.sh"

mkdir -p "$CACHE_DIR"

is_manual_fresh() {
  local file="$1"
  [[ -f "$file" ]] || return 1
  local mtime now today_0730 today_1900 last_trans
  mtime=$(stat -c %Y "$file" 2>/dev/null || stat -f %m "$file" 2>/dev/null || echo 0)
  now=$(date +%s)
  today_0730=$(date -d "today $SUNRISE" +%s 2>/dev/null || date -j -f "%Y-%m-%d %H:%M" "$(date +%Y-%m-%d) $SUNRISE" +%s 2>/dev/null || echo 0)
  today_1900=$(date -d "today $SUNSET" +%s 2>/dev/null || date -j -f "%Y-%m-%d %H:%M" "$(date +%Y-%m-%d) $SUNSET" +%s 2>/dev/null || echo 0)

  if (( now >= today_1900 )); then
    last_trans=$today_1900
  elif (( now >= today_0730 )); then
    last_trans=$today_0730
  else
    last_trans=$(date -d "yesterday $SUNSET" +%s 2>/dev/null || echo $((today_1900 - 86400)))
  fi

  (( mtime >= last_trans ))
}

scheduled_state() {
  local h m now
  h=$(date +%H)
  m=$(date +%M)
  now=$((10#$h * 60 + 10#$m))
  # Night: 19:00 (1140) .. 07:29 (449)
  if (( now >= 1140 || now < 450 )); then
    echo on
  else
    echo off
  fi
}

wlsunset_running() {
  pgrep -x wlsunset >/dev/null 2>&1
}

signal_waybar() {
  pkill -RTMIN+"$WAYBAR_SIGNAL" waybar 2>/dev/null || true
}

stop_wlsunset() {
  pkill -x wlsunset 2>/dev/null || true
  for _ in {1..10}; do
    wlsunset_running || return 0
    sleep 0.1
  done
}

cancel_timer() {
  local old=""
  [[ -f "$TIMER_PID_FILE" ]] || return 0
  old=$(cat "$TIMER_PID_FILE" 2>/dev/null || true)
  [[ "$old" =~ ^[0-9]+$ ]] && kill "$old" 2>/dev/null || true
  rm -f "$TIMER_PID_FILE" "$TIMER_TOKEN_FILE"
}

next_transition_delay() {
  local now today_0730 today_1900 tomorrow_0730 target
  now=$(date +%s)
  today_0730=$(date -d "today $SUNRISE" +%s)
  today_1900=$(date -d "today $SUNSET" +%s)
  tomorrow_0730=$(date -d "tomorrow $SUNRISE" +%s)
  if (( now < today_0730 )); then
    target=$today_0730
  elif (( now < today_1900 )); then
    target=$today_1900
  else
    target=$tomorrow_0730
  fi
  echo $(( target - now ))
}

schedule_auto_reset() {
  cancel_timer
  local delay token
  delay=$(next_transition_delay)
  token="$$-$(date +%s%N)"
  printf '%s\n' "$token" > "$TIMER_TOKEN_FILE"
  setsid bash -c '
    sleep "$1"
    token_file="$2"; expected="$3"; script="$4"; pid_file="$5"
    [[ -f "$token_file" && "$(cat "$token_file")" == "$expected" ]] || exit 0
    rm -f "$token_file" "$pid_file"
    exec "$script" auto
  ' _ "$delay" "$TIMER_TOKEN_FILE" "$token" "$SCRIPT_PATH" "$TIMER_PID_FILE" >/dev/null 2>&1 &
  echo $! > "$TIMER_PID_FILE"
}

start_scheduled() {
  stop_wlsunset
  setsid wlsunset -s "$SUNSET" -S "$SUNRISE" -t "$TEMPERATURE" -T 6500 >/dev/null 2>&1 &
}

start_forced() {
  stop_wlsunset
  setsid wlsunset -t "$TEMPERATURE" -T "$TEMPERATURE" >/dev/null 2>&1 &
}

current_state() {
  if is_manual_fresh "$STATE_FILE"; then
    cat "$STATE_FILE"
    return
  fi
  if is_manual_fresh "$CACHE_FILE"; then
    cat "$CACHE_FILE"
    return
  fi
  if wlsunset_running; then
    scheduled_state
  else
    echo off
  fi
}

set_state() {
  local target="$1"
  if [[ "$target" == "on" ]]; then
    start_forced
    echo on > "$STATE_FILE"
    echo on > "$CACHE_FILE"
  else
    stop_wlsunset
    echo off > "$STATE_FILE"
    echo off > "$CACHE_FILE"
  fi
  schedule_auto_reset
  signal_waybar
}

clear_manual() {
  cancel_timer
  rm -f "$STATE_FILE" "$CACHE_FILE"
  start_scheduled
  signal_waybar
}

cmd="${1:-toggle}"
case "$cmd" in
  on) set_state on ;;
  off) set_state off ;;
  auto|clear|scheduled)
    clear_manual
    ;;
  toggle|"")
    cur=$(current_state)
    if [[ "$cur" == "on" ]]; then
      set_state off
    else
      set_state on
    fi
    ;;
  status)
    current_state
    ;;
  *)
    echo "Usage: $0 [on|off|toggle|auto|status]"
    exit 1
    ;;
esac
