#!/bin/sh

pkill waybar
waybar >/dev/null 2>&1 &

swaymsg reload

pkill swayosd-server
swayosd-server >/dev/null 2>&1 &

if systemctl --user is-active --quiet dunst 2>/dev/null; then
  systemctl --user restart dunst >/dev/null 2>&1
else
  pkill dunst 2>/dev/null
  (dunst >/dev/null 2>&1 &)
fi
