#!/usr/bin/env bash
# Lock the session, and keep a live locker on screen until it is really unlocked.
#
# greetd auto-logins, so this hyprlock IS the login screen. hyprlock abort()s
# when one of its pollfds hangs up ("[core] Disconnected from pollfd"), and at
# boot that is easy to hit: HDMI-A-1 is hotplugged a second or two after
# Hyprland starts, which tears down and re-creates the output globals under the
# lock surfaces. Hyprland then keeps the session locked with no client left and
# paints share/hypr/lockdead.png -- the "Oopsie daisy" screen with no password
# prompt. Starting hyprlock again replaces it with a working lock screen.
#
# A real unlock exits 0, so only a non-zero exit is retried.

set -u

# Only one locker at a time, so a keybind press during an active lock is a noop.
exec 9>"${XDG_RUNTIME_DIR}/hypr-lock-session.lock"
flock -n 9 || exit 0

fails=0
while :; do
    started=$SECONDS
    hyprlock && exit 0

    # Session is going away; do not fight it.
    hyprctl monitors >/dev/null 2>&1 || exit 0

    # Back off if it never manages to stay up, but never give up: giving up
    # means leaving the lockdead screen on a machine that cannot be unlocked.
    (( SECONDS - started > 5 )) && fails=0 || (( ++fails ))
    echo "lock-session: hyprlock died while locked, relaunching (#$fails)" >&2
    (( fails > 5 )) && sleep 5 || sleep 1
done
