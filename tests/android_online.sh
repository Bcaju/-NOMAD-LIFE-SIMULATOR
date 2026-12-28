#!/usr/bin/env bash
# Use a disposable emulator. Never install over the player's package.
set -euo pipefail
test "$(adb shell getprop ro.kernel.qemu | tr -d '\r')" = 1
pkg=mn.bcaju.nomadlife.roomtest
tmp=$(mktemp -d)
unset NOMAD_DATABASE_URL GOOGLE_CLIENT_ID GOOGLE_CLIENT_SECRET GOOGLE_REDIRECT_URI
NOMAD_DB=:memory: NOMAD_BIND=127.0.0.1 PORT=18765 python3 tests/emulator_server.py &
pid=$!
trap 'kill "$pid" || true; adb reverse --remove tcp:18765 || true; rm -rf "$tmp"' EXIT
git archive HEAD | tar -x -C "$tmp"
cd "$tmp"
sed -i 's|res://scenes/start.tscn|res://roomtest.tscn|' project.godot
sed -i "s|package/unique_name=.*|package/unique_name=\"$pkg\"|" export_presets.cfg
sed 's|res://tests/frontier.gd|res://roomtest.gd|' tests/frontier.tscn >roomtest.tscn
sed 's/OS.get_environment("PORT") == "18765"/true/; /get_tree().quit(failures)/i\    if failures == 0: print("NOMAD_ANDROID_ROOM_PASS")' tests/frontier.gd >roomtest.gd
sed -i 's|wss://nomad-life-server.onrender.com|ws://127.0.0.1:18765|g' roomtest.gd scripts/frontier/online.gd
sed -i '/"Godot cloud round trip"/r tests/return_test.gd.inc' roomtest.gd
godot --headless --editor --quit
godot --headless --export-debug Android "$tmp/roomtest.apk"
timeout 90 adb wait-for-device
# Settle the disposable portrait AVD in landscape before Godot initializes.
# Activity recreation during engine startup can terminate the first renderer.
adb shell input keyevent KEYCODE_WAKEUP
adb shell wm dismiss-keyguard
# The launcher may enforce portrait independently of the game activity.
adb shell wm set-ignore-orientation-request true
adb shell settings put system accelerometer_rotation 0
adb shell settings put system user_rotation 1
adb shell wm user-rotation lock 1
# Rotate the native display instead of resizing it during activity startup.
adb shell wm fixed-to-user-rotation enabled
adb shell am get-config
timeout 20 bash -c 'until adb shell am get-config | grep -q -- "-land-"; do sleep 1; done'
adb shell am get-config
adb reverse tcp:18765 tcp:18765
adb install -g "$tmp/roomtest.apk"
# Let first-boot configuration changes finish before creating the Godot activity.
# The emulator is disposable and starts without a snapshot on each CI run.
boot_seconds=$(adb shell cat /proc/uptime | cut -d. -f1)
if (( boot_seconds < 140 )); then sleep "$((140-boot_seconds))"; fi
adb shell input keyevent KEYCODE_WAKEUP
adb shell wm dismiss-keyguard
adb shell am get-config | grep -- "-land-"
adb logcat -c
adb shell am start -W -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -p "$pkg"
for attempt in {1..90}; do
    adb logcat -d -s godot Godot AndroidRuntime >"$tmp/log"
    if grep -q NOMAD_ANDROID_ROOM_PASS "$tmp/log"; then
        if grep -q "Program linking failed" "$tmp/log"; then tail -100 "$tmp/log"; exit 1; fi
        grep 'Godot cloud round trip' "$tmp/log"
        adb uninstall "$pkg"
        exit 0
    fi
    sleep 1
done
tail -80 "$tmp/log"
exit 1
