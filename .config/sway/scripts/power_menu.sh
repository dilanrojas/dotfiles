#!/usr/bin/env bash

# Define options using Nerd Font icons (optional, but looks great)
# If you don't use a Nerd Font, you can replace these with plain text.
shutdown="  Shutdown"
reboot="󰑙  Reboot"
suspend="  Suspend"
logout="󰍂  Log Out"

# Ask rofi for a selection
chosen=$(echo -e "$shutdown\n$reboot\n$suspend\n$logout" | "$(dirname "${BASH_SOURCE[0]}")/rofi.sh" -p "Power")

# Perform the action based on selection
case "$chosen" in
"$shutdown")
  systemctl poweroff
  ;;
"$reboot")
  systemctl reboot
  ;;
"$suspend")
  systemctl suspend
  ;;
"$logout")
  swaymsg exit
  ;;
esac
