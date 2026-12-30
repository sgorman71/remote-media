"""Run the watchdog in a temporary home with simulated macOS commands."""
import os
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory

source = Path(__file__).with_name("restart-kde-connect.sh").read_text()
for command in (
    "/usr/bin/pgrep", "/usr/bin/pkill", "/usr/bin/open", "/usr/bin/osascript",
    "/bin/sleep", "/sbin/ping", "/usr/sbin/arp", "/usr/bin/perl", "/bin/date",
):
    if command not in source:
        raise RuntimeError(f"Update mock for {command}")
    source = source.replace(command, "fake_" + Path(command).name)
source = source.replace('[ -x "$app/Contents/MacOS/kdeconnectd" ]', 'true')
source = r'''
fake_pgrep() { [ "$mode" != crash ]; }
fake_sleep() { :; }
fake_pkill() { echo kill; }
fake_open() { echo open; }
fake_osascript() { echo notify; }
fake_ping() { [ "$mode" != offline ]; }
fake_arp() { [ "$mode" = mismatch ] || echo "? (ip) at $mac"; }
fake_date() { echo "$clock"; }
fake_perl() {
    case "$*" in *--refresh*) echo refresh >> "$HOME/events"; return 0;; esac
    case "$mode" in
        error) return 1;;
        connected) echo "$device";;
        *) echo another;;
    esac
}
''' + source
with TemporaryDirectory() as home:
    root = Path(home)
    trust = root / "Library/Preferences/kdeconnect/trusted_devices"
    trust.parent.mkdir(parents=True)
    trust.write_text("[test-r9]\n")
    events = root / "events"

    def check(t, mode, expected=""):
        events.write_text("")
        env = dict(
            os.environ, HOME=home, mode=mode, clock=str(10000 + t),
            R9_DEVICE_ID="test-r9", R9_IPV4="192.0.2.1", R9_MAC="0:0:0:0:0:1",
        )
        result = subprocess.run(
            ["/bin/sh"], input=source, env=env, text=True, capture_output=True,
            check=True, timeout=5,
        )
        actual = (result.stdout + events.read_text()).split()
        if actual != expected.split() or result.stderr:
            raise AssertionError((mode, t, actual, result.stderr))
        print("PASS", t, mode, expected)

    # Only a confirmed online device can trigger recovery.
    check(0, "connected")
    check(30, "offline")
    check(60, "mismatch")
    check(90, "error")
    check(120, "missing", "refresh")
    check(239, "missing")
    check(240, "missing", "kill kill kill open")
    check(360, "missing", "notify")
    # A second outage must respect the 15-minute cooldown.
    check(390, "connected")
    check(420, "missing", "refresh")
    check(540, "missing")
    check(1140, "missing", "kill kill kill open")
    check(1260, "missing", "notify")
    check(1300, "missing")
    check(1330, "connected")
    check(1360, "missing", "refresh")
    check(1480, "connected")
    # Crash recovery is independent of device reachability.
    check(1510, "crash", "kill kill open")
    check(1540, "crash", "kill kill open")
    check(1570, "crash", "kill kill open")
    assert "notify" in (root / "Library/Logs/KDE Connect Recovery/recovery.log").read_text()
    trust.write_text("")
    check(1600, "missing")
