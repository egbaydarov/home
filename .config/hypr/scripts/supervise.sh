#!/usr/bin/env bash
# Keep a wayland client alive for as long as this Hyprland session lives.
#
# waybar and hyprpaper abort() when their wayland fd hangs up, which happens on
# monitor hotplug and GPU resets. Without a supervisor they stay dead until the
# next login. Exits once Hyprland is gone so the loop can never outlive it.

set -u

name=$(basename "$1")
fails=0
window=$SECONDS

while :; do
    "$@" &
    wait $! || true

    # No compositor to draw on anymore: stop.
    hyprctl monitors >/dev/null 2>&1 || exit 0

    # Back off if it is crash-looping rather than hitting a one-off hotplug.
    (( SECONDS - window > 60 )) && { fails=0; window=$SECONDS; }
    (( ++fails > 5 )) && sleep 10 || sleep 1

    echo "supervise: restarting $name (restart #$fails)" >&2
done
