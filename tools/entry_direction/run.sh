#!/usr/bin/env bash
# Run from the repository root on a fresh GitHub-hosted Linux runner.
set -euo pipefail
python tools/entry_direction/test_check.py
mkdir -p results
export ANDROID_AVD_HOME="$RUNNER_TEMP/direction-avd"
mkdir -p "$ANDROID_AVD_HOME/x.avd"
printf 'path=%s/x.avd\ntarget=android-28\n' "$ANDROID_AVD_HOME" > "$ANDROID_AVD_HOME/x.ini"
cat > "$ANDROID_AVD_HOME/x.avd/config.ini" <<'AVD'
AvdId = x
abi.type = x86_64
hw.cpu.arch = x86_64
hw.cpu.ncore = 2
hw.lcd.width = 400
hw.lcd.height = 760
hw.lcd.density = 200
hw.ramSize = 1536
hw.keyboard = yes
hw.gpu.enabled = yes
hw.gpu.mode = swiftshader_indirect
disk.dataPartition.size = 6442450944
image.sysdir.1 = system-images/android-28/default/x86_64/
tag.id = default
tag.display = Default
AVD
export ANDROID_SERIAL=emulator-5554
adb start-server
emulator -avd x -port 5554 -accel on -no-window -no-audio -no-snapshot \
  -gpu swiftshader_indirect -no-boot-anim -no-metrics </dev/null >results/emulator.log 2>&1 &
pid=$!
cleanup() {
  timeout 15 adb logcat -d >results/logcat.txt || true
  tail -35 results/emulator.log
  kill "$pid" || true
}
trap cleanup EXIT
major=${WEBVIEW%%.*}
if [[ $major != 66 ]]; then
  python tools/entry_direction/provider.py "$major" provider.apk
fi
timeout 180 adb wait-for-device
adb root
timeout 180 adb wait-for-device
timeout 180 bash -c 'until adb shell getprop sys.boot_completed | grep -q 1; do sleep 2; done'
adb shell 'wm dismiss-keyguard; settings put system screen_off_timeout 1800000'
if [[ $major != 66 ]]; then
  adb install -r provider.apk
fi
# Use only an ephemeral key, never release credentials.
keytool -genkeypair -keystore test.jks -storepass android -keypass android \
  -alias test -dname CN=Test -keyalg RSA -validity 2
signer=$(find "$ANDROID_HOME/build-tools" -name apksigner | sort -V | tail -1)
"$signer" sign --ks test.jks --ks-pass pass:android --out signed.apk apk/app-full-dev-release.apk
adb install signed.apk
python tools/make_direction_fixtures.py books
python tools/entry_direction/check.py "$WEBVIEW"
