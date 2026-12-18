#!/usr/bin/env bash
# Night light - wlsunset based, automatic schedule 20:00 -> 07:30.
# - Background: `night_light.sh start` from Sway autostart (exec_always is NOT needed; exec is enough)
# - Manual: `toggle|on|off` forces a state until the next schedule transition (20:00 / 07:30),
#   then the automatic schedule takes over again.
# Dependencies: wlsunset (wlr-gamma-control)
set -euo pipefail

WAYBAR_SIGNAL=10
STATE_FILE="/tmp/nightlight.state"
CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}"
CACHE_FILE="$CACHE_DIR/nightlight.state"
TIMER_PID_FILE="$CACHE_DIR/nightlight.timer.pid"
TIMER_TOKEN_FILE="$CACHE_DIR/nightlight.timer.token"
TEMPERATURE=4800
SUNSET="20:00"
SUNRISE="06:00"
TRANSITION_SECS=60 # wlsunset default is 1800 (30 min fade); short = "turns on at 8 pm"
SCRIPT_PATH="$(readlink -f "${BASH_SOURCE[0]}")"
LOG_FILE="$CACHE_DIR/nightlight.log"

mkdir -p "$CACHE_DIR"

hm_to_min() {
  local h=${1%%:*} m=${1##*:}
  echo $((10#$h * 60 + 10#$m))
}

is_manual_fresh() {
  local file="$1"
  [[ -f "$file" ]] || return 1
  local mtime now today_rise today_set last_trans
  mtime=$(stat -c %Y "$file" 2>/dev/null || echo 0)
  now=$(date +%s)
  today_rise=$(date -d "today $SUNRISE" +%s)
  today_set=$(date -d "today $SUNSET" +%s)

  if ((now >= today_set)); then
    last_trans=$today_set
  elif ((now >= today_rise)); then
    last_trans=$today_rise
  else
    last_trans=$(date -d "yesterday $SUNSET" +%s)
  fi
  ((mtime >= last_trans))
}

scheduled_state() {
  local now set rise
  now=$(hm_to_min "$(date +%H:%M)")
  set=$(hm_to_min "$SUNSET")
  rise=$(hm_to_min "$SUNRISE")
  if ((now >= set || now < rise)); then echo on; else echo off; fi
}

wlsunset_running() { pgrep -x wlsunset >/dev/null 2>&1; }
signal_waybar() { pkill -RTMIN+"$WAYBAR_SIGNAL" waybar 2>/dev/null || true; }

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
  if [[ "$old" =~ ^[0-9]+$ ]]; then kill "$old" 2>/dev/null || true; fi
  rm -f "$TIMER_PID_FILE" "$TIMER_TOKEN_FILE"
}

next_transition_delay() {
  local now rise set tomorrow_rise target
  now=$(date +%s)
  rise=$(date -d "today $SUNRISE" +%s)
  set=$(date -d "today $SUNSET" +%s)
  tomorrow_rise=$(date -d "tomorrow $SUNRISE" +%s)
  if ((now < rise)); then
    target=$rise
  elif ((now < set)); then
    target=$set
  else target=$tomorrow_rise; fi
  echo $((target - now))
}

# After a manual override, hand control back to the schedule at the next transition.
schedule_auto_reset() {
  cancel_timer
  local delay token
  delay=$(next_transition_delay)
  token="$$-$(date +%s%N)"
  printf '%s\n' "$token" >"$TIMER_TOKEN_FILE"
  setsid bash -c '
    sleep "$1"
    token_file="$2"; expected="$3"; script="$4"; pid_file="$5"
    [[ -f "$token_file" && "$(cat "$token_file")" == "$expected" ]] || exit 0
    rm -f "$token_file" "$pid_file"
    exec "$script" auto
  ' _ "$delay" "$TIMER_TOKEN_FILE" "$token" "$SCRIPT_PATH" "$TIMER_PID_FILE" >/dev/null 2>&1 &
  echo $! >"$TIMER_PID_FILE"
}

# Launch wlsunset detached; keep its stderr in the log, and report if it dies at once.
launch() {
  stop_wlsunset
  {
    date '+%F %T'
    echo "launch: wlsunset $*"
  } >>"$LOG_FILE"
  setsid wlsunset "$@" >>"$LOG_FILE" 2>&1 </dev/null &
  sleep 0.3
  if ! wlsunset_running; then
    echo "night_light: wlsunset exited immediately, see $LOG_FILE" >&2
    tail -n 5 "$LOG_FILE" >&2
  fi
}

start_scheduled() {
  launch -s "$SUNSET" -S "$SUNRISE" -t "$TEMPERATURE" -T 6500 -d "$TRANSITION_SECS"
}

# wlsunset rejects high == low, so use a 1K difference: ~4800K at every time of day.
start_forced() {
  launch -s "$SUNSET" -S "$SUNRISE" -t "$TEMPERATURE" -T "$((TEMPERATURE + 1))"
}

current_state() {
  if is_manual_fresh "$STATE_FILE"; then
    cat "$STATE_FILE"; return
  fi
  if is_manual_fresh "$CACHE_FILE"; then
    cat "$CACHE_FILE"; return
  fi
  if wlsunset_running; then scheduled_state; else echo off; fi
}

set_state() {
  local target="$1"
  if [[ "$target" == "on" ]]; then
    start_forced
  else
    stop_wlsunset
  fi
  echo "$target" >"$STATE_FILE"
  echo "$target" >"$CACHE_FILE"
  schedule_auto_reset
  signal_waybar
}

clear_manual() {
  cancel_timer
  rm -f "$STATE_FILE" "$CACHE_FILE"
  start_scheduled
  signal_waybar
}

# Login/autostart: restore a still-valid manual override, else run the schedule.
start_daemon() {
  if is_manual_fresh "$CACHE_FILE"; then
    set_state "$(cat "$CACHE_FILE")"
  else
    clear_manual
  fi
}

cmd="${1:-toggle}"
case "$cmd" in
start) start_daemon ;;
on) set_state on ;;
off) set_state off ;;
auto | clear | scheduled) clear_manual ;;
toggle | "")
  if [[ "$(current_state)" == "on" ]]; then set_state off; else set_state on; fi
  ;;
status) current_state ;;
*)
  echo "Usage: $0 [start|on|off|toggle|auto|status]"
  exit 1
  ;;
esac
