#!/bin/sh
umask 077

show_alert() {
    /usr/bin/osascript <<'APPLESCRIPT'
display alert "KDE Connect keeps stopping" message "KDE Connect needed at least 3 restarts within 10 minutes. Automatic recovery will continue. Details: ~/Library/Logs/KDE Connect Recovery/recovery.log" as critical giving up after 60
APPLESCRIPT
}

record_failure() {
    state_dir=$1
    now=$2
    /bin/mkdir -p "$state_dir" || return 1
    history="$state_dir/restarts"
    /usr/bin/touch "$history" || return 1
    /usr/bin/awk -v now="$now" '$1 ~ /^[0-9]+$/ && $1 > now-600 && $1 <= now' "$history" > "$history.tmp" || return 1
    /usr/bin/printf '%s\n' "$now" >> "$history.tmp"
    /bin/mv "$history.tmp" "$history" || return 1
    count=$(/usr/bin/wc -l < "$history" | /usr/bin/tr -d ' ')
    # Bound the human-readable log to roughly 1 MB plus one entry.
    if [ -f "$state_dir/recovery.log" ] && [ "$(/usr/bin/stat -f %z "$state_dir/recovery.log")" -gt 1048576 ]; then
        /bin/mv -f "$state_dir/recovery.log" "$state_dir/recovery.log.1"
    fi
    /usr/bin/printf '%s Restart attempt; %s attempts in the last 10 minutes.\n' "$(/bin/date '+%Y-%m-%d %H:%M:%S %z')" "$count" >> "$state_dir/recovery.log"
    last=0
    if [ -f "$state_dir/last-alert" ]; then read -r last < "$state_dir/last-alert"; fi
    case "$last" in ''|*[!0-9]*) last=0 ;; esac
    if [ "$count" -ge 3 ] && { [ "$last" -eq 0 ] || [ "$now" -lt "$last" ] || [ "$((now-last))" -ge 600 ]; }; then
        /usr/bin/printf '%s\n' "$now" > "$state_dir/last-alert"
        /usr/bin/printf '%s Repeated-failure alert triggered.\n' "$(/bin/date '+%Y-%m-%d %H:%M:%S %z')" >> "$state_dir/recovery.log"
        # Detach so dismissing the dialog never delays recovery.
        (show_alert >> "$state_dir/recovery.log" 2>&1) &
    fi
}

app='/Applications/KDE Connect.app'
cli="$app/Contents/MacOS/kdeconnect-cli"
daemon='^/Applications/KDE Connect[.]app/Contents/MacOS/kdeconnectd$'
state_dir="$HOME/Library/Logs/KDE Connect Recovery"
state="$state_dir/r9-state"
device=${R9_DEVICE_ID:?Set R9_DEVICE_ID in the LaunchAgent}
address=${R9_IPV4:?Set R9_IPV4 in the LaunchAgent}
mac=${R9_MAC:?Set R9_MAC in the LaunchAgent}
case "$address" in *[!0-9.]*) exit 2 ;; esac

# Bound a stalled CLI call so launchd can run the next check.
query() {
    /usr/bin/perl -e 'alarm 10; exec @ARGV or exit 127' "$cli" "$@" 2>/dev/null
}

online() {
    /sbin/ping -c 1 -W 1000 "$address" >/dev/null 2>&1 &&
    /usr/sbin/arp -n "$address" 2>/dev/null |
        /usr/bin/awk -v mac="$mac" '$4 == mac {found=1} END {exit !found}'
}

transition() {
    [ "$phase" != "$1" ] || return 0
    printf '%s %s %s\n' "$1" "$now" "$last_restart" > "$state.tmp" &&
        /bin/mv -f "$state.tmp" "$state" || exit 1
    if [ -f "$state_dir/recovery.log" ] && [ "$(/usr/bin/stat -f %z "$state_dir/recovery.log")" -gt 1048576 ]; then
        /bin/mv -f "$state_dir/recovery.log" "$state_dir/recovery.log.1"
    fi
    printf '%s R9: %s\n' "$(/bin/date '+%Y-%m-%d %H:%M:%S %z')" "$2" >> "$state_dir/recovery.log"
}

connected() {
    printf '%s\n' "$available" | /usr/bin/grep -Fxq -- "$device"
}

check_r9() {
    /bin/mkdir -p "$state_dir" || exit 1
    now=$(/bin/date +%s)
    phase=initial
    since=0
    last_restart=0
    if [ -s "$state" ]; then
        read -r phase since last_restart < "$state" || exit 1
    fi
    available=$(query --list-available --id-only) || {
        transition unknown 'Device query failed. Restart suppressed.'
        exit 0
    }
    if connected; then
        transition connected 'Paired and reachable.'
        exit 0
    fi
    # Require an existing pairing and a positive network identity check.
    if ! /usr/bin/grep -Fxq "[$device]" "$HOME/Library/Preferences/kdeconnect/trusted_devices" || ! online; then
        transition offline 'Pairing or LAN identity unconfirmed. Waiting.'
        exit 0
    fi
    elapsed=$((now - since))
    case "$phase" in
        restarted|alerted)
            if [ "$phase" = restarted ] && [ "$elapsed" -ge 120 ]; then
                transition alerted 'Still disconnected after restart. Further restarts paused.'
                /usr/bin/osascript -e 'display notification "FiiO R9 remains disconnected after recovery. Check KDE Connect on the R9." with title "KDE Connect Recovery"'
            fi
            exit 0 ;;
        refreshing)
            [ "$elapsed" -ge 120 ] || exit 0
            [ $((now - last_restart)) -ge 900 ] || exit 0 ;;
        *)
            transition refreshing 'Online but disconnected. Requesting rediscovery.'
            query --refresh >/dev/null
            exit 0 ;;
    esac
    # Recheck after the grace period before interrupting the app.
    available=$(query --list-available --id-only) || exit 0
    if connected; then
        transition connected 'Reconnected before restart.'
        exit 0
    fi
    online || exit 0
    last_restart=$now
    transition restarted 'Rediscovery did not restore connection. Restarting KDE Connect.'
    /usr/bin/pkill -u "$(/usr/bin/id -u)" -f "$daemon" || :
}

[ -x "$app/Contents/MacOS/kdeconnectd" ] || exit 0
if /usr/bin/pgrep -u "$(/usr/bin/id -u)" -f "$daemon" >/dev/null; then
    check_r9
else
    /bin/sleep 5
    /usr/bin/pgrep -u "$(/usr/bin/id -u)" -f "$daemon" >/dev/null && exit 0
fi
record_failure "$HOME/Library/Logs/KDE Connect Recovery" "$(/bin/date +%s)"
/usr/bin/pkill -u "$(/usr/bin/id -u)" -f '^/Applications/KDE Connect[.]app/Contents/MacOS/KDE Connect$' || :
/usr/bin/pkill -u "$(/usr/bin/id -u)" -f '^/Applications/KDE Connect[.]app/Contents/MacOS/dbus-daemon ' || :
/bin/sleep 2
/usr/bin/open -g "$app"
