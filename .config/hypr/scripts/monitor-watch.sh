#!/usr/bin/env bash
# Restart the clients that cannot survive an output disappearing.
#
# eDP-2 mirrors HDMI-A-1, and Hyprland does not advertise a wl_output for a
# mirroring monitor (hyprctl monitors hides it too; use `monitors all`). So when
# HDMI-A-1 is unplugged or disabled, every output global the session has ever
# seen is destroyed and a brand new one appears for eDP-2. Clients cope badly:
#
#   waybar           re-creates its bars "on NO MONITOR ?!" and they never show
#   hyprpaper        spins two threads at 100% CPU, dead IPC, no background layer
#   hyprpolkitagent  keeps a dangling output and can never open its dialog again
#
# All three are healthy again after a restart, so do it on every monitor change.

set -u

SOCK="${XDG_RUNTIME_DIR}/hypr/${HYPRLAND_INSTANCE_SIGNATURE}/.socket2.sock"
SETTLE=2    # seconds to let the monitor set stop changing
COOLDOWN=8  # ignore further events this long after a restart

# Matched against /proc/comm, which on NixOS is ".waybar-wrapped" and not
# "waybar" -- plain `pkill -x waybar` matches nothing at all here.
CLIENTS='\.?(waybar|hyprpaper)(-wrapped)?'

restart_clients() {
    sleep "$SETTLE"

    # Kill rather than ask nicely: a wedged hyprpaper has no working IPC, and a
    # waybar stuck mid-roundtrip sits on SIGTERM. supervise.sh brings both back.
    pkill -x "$CLIENTS"
    for _ in $(seq 25); do
        pgrep -x "$CLIENTS" >/dev/null || break
        sleep 0.2
    done
    if pgrep -x "$CLIENTS" >/dev/null; then
        echo "monitor-watch: client ignored SIGTERM, forcing" >&2
        pkill -KILL -x "$CLIENTS"
    fi

    systemctl --user restart hyprpolkitagent.service

    echo "monitor-watch: restarted bar, wallpaper and polkit agent" >&2
}

last=-100  # so the first event is never swallowed by the cooldown
socat -u UNIX-CONNECT:"$SOCK" - | while read -r event; do
    case "$event" in
        monitoradded*|monitorremoved*) ;;
        *) continue ;;
    esac

    (( SECONDS - last < COOLDOWN )) && continue
    last=$SECONDS
    restart_clients
done
