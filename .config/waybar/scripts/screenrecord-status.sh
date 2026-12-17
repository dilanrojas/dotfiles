#!/usr/bin/env bash
STATUS_FILE="/tmp/screenrecording.status"
if [[ -f "$STATUS_FILE" ]]; then
  echo "{\"text\":\" 󰑊 Rec\",\"alt\":\"recording\",\"tooltip\":\"Recording — click to stop\",\"class\":\"recording\"}"
else
  echo "{\"text\":\"\",\"alt\":\"idle\",\"tooltip\":\"\",\"class\":\"idle\"}"
fi
