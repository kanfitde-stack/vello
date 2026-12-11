#!/bin/sh
# Launch the release APK on the emulator and check it stays up.
# The emulator sometimes kills the app for its own reasons (Google Play
# services dying, GPU errors), so a launch that fails gets one retry.
# The app's own crash (an AndroidRuntime FATAL EXCEPTION) fails at once.
set -u
adb install -r app-release.apk
for attempt in 1 2; do
  echo "=== launch $attempt ==="
  adb logcat -c
  adb shell am start -W -n app.vello.vello/.MainActivity
  sleep 25
  pid=$(adb shell pidof app.vello.vello | tr -d '\r')
  echo "=== crash ==="; adb logcat -d -b crash || true
  echo "=== app log ==="
  adb logcat -d | grep -iE "AndroidRuntime|FATAL|flutter|vello|MobileAds|Ads" | tail -200 || true
  if adb logcat -d -b crash | grep -q "FATAL EXCEPTION"; then
    echo "App crashed with an exception"; exit 1
  fi
  if [ -n "$pid" ]; then echo "App running (pid $pid)"; exit 0; fi
  echo "App not running after launch $attempt"
  adb shell am force-stop app.vello.vello || true
done
exit 1
