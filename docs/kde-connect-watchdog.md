# Standalone KDE Connect watchdog for macOS

A switch reboot can break the R9 session while the Mac daemon stays alive. The optional per-user LaunchAgent runs independently of Remote Media at login and every 30 seconds. It can reopen KDE Connect even after you quit it intentionally. Stop the agent first if you want KDE Connect to stay closed.

## Recovery behavior

- If the daemon is missing for five seconds, relaunch KDE Connect regardless of R9 status. Three restart attempts within ten minutes trigger an alert.
- If the paired device appears in the available list, leave the connection alone. A failed status query suppresses connection recovery.
- Otherwise require a saved pairing, a ping reply and a matching MAC in the local ARP table. Request KDE Connect discovery once, then allow at least two minutes for recovery.
- If still disconnected after rechecking, restart the Mac app and its bundled services. This can interrupt transfers and controls for all paired devices. Allow 15 minutes between connectivity restarts. After two more minutes disconnected, request a macOS notification and pause restarts while the same failure persists. A change such as going offline can begin a new recovery cycle.

This checks KDE Connect reachability only. Symfonium playback, notification access and media sessions can fail independently. The LAN check assumes a stable IPv4 address on the same network segment. Reserve the address in DHCP. A blocked ping, changed address or different network interface can suppress recovery.

## Install or upgrade

Use the standard /Applications/KDE Connect.app installation and pair first. From the repository root, find the R9 ID and address, then use its address to check the MAC. Copy the MAC exactly as arp prints it, including any omitted leading zeroes.

```sh
"/Applications/KDE Connect.app/Contents/MacOS/kdeconnect-cli" --list-devices
R9_IPV4='192.0.2.1'  # replace this example before continuing
ping -c 1 "$R9_IPV4"
arp -n "$R9_IPV4"
```

Replace both placeholders below. Keep these values on the Mac. The template has no working defaults. If upgrading an existing agent, back up its plist and script and unload it with the stop command below first. Upgrade both files together because the repository script reads its settings from the LaunchAgent.

```sh
R9_DEVICE_ID='REPLACE_WITH_PAIRED_ID'
R9_MAC='REPLACE_WITH_ARP_MAC'
dir="$HOME/Library/Application Support/KDE Connect Recovery"
agent="$HOME/Library/LaunchAgents/local.kdeconnect.recovery.plist"
mkdir -p "$dir" "$HOME/Library/LaunchAgents"
install -m 700 scripts/restart-kde-connect.sh "$dir/restart-kde-connect.sh"
install -m 600 scripts/local.kdeconnect.recovery.plist "$agent"
plutil -replace ProgramArguments.1 -string "$dir/restart-kde-connect.sh" "$agent"
plutil -replace EnvironmentVariables.R9_DEVICE_ID -string "$R9_DEVICE_ID" "$agent"
plutil -replace EnvironmentVariables.R9_IPV4 -string "$R9_IPV4" "$agent"
plutil -replace EnvironmentVariables.R9_MAC -string "$R9_MAC" "$agent"
plutil -lint "$agent" && launchctl bootstrap "gui/$(id -u)" "$agent"
```

## Verify and troubleshoot

```sh
launchctl print "gui/$(id -u)/local.kdeconnect.recovery"
tail -20 "$HOME/Library/Logs/KDE Connect Recovery/recovery.log"
"/Applications/KDE Connect.app/Contents/MacOS/kdeconnect-cli" --list-available --id-only
```

The job normally exits between checks. Look for exit code zero and an increasing run count. Logs record transitions, not every poll. The adjacent r9-state file holds the phase, phase start and last connectivity restart as Unix seconds. If LAN identity is unconfirmed, recheck pairing, ping and ARP. If recovery stalls after a restart, check KDE Connect on Android and the LAN before restarting manually.

Run these checks from the repository root. The Python test substitutes simulated commands and uses a temporary home. It does not reboot a switch or exercise actual network recovery.

```sh
/bin/sh -n scripts/restart-kde-connect.sh
plutil -lint scripts/local.kdeconnect.recovery.plist
python3 scripts/test-watchdog.py
```

## Stop or remove

```sh
launchctl bootout "gui/$(id -u)/local.kdeconnect.recovery"
```

To resume, run the bootstrap command above with the installed plist. For permanent removal after stopping, move the installed plist and script to Trash. Keep or discard the recovery logs separately. Pairings and Remote Media settings are independent.
