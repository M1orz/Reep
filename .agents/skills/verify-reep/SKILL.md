---
name: verify-reep
description: Verify the Reep Flutter Android app by launching it on an emulator, driving its visible user flows, and capturing screenshots, UI hierarchies, and logcat evidence.
---

# Verify Reep

This skill drives the real Reep Android app. It does not replace unit tests or call internal setters. Read `features/README.md` before choosing a journey.

## Launch

Use a dedicated Android emulator. The helper refuses a physical device unless `REEP_ALLOW_PHYSICAL=1` is set.

Set a run-specific evidence directory. Start the installed AVD first:

```sh
export JAVA_HOME="/opt/homebrew/opt/openjdk"
export ANDROID_HOME="/opt/homebrew/share/android-commandlinetools"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export PATH="$JAVA_HOME/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$PATH"
export REEP_DEVICE="emulator-5554"
export REEP_EVIDENCE="$PWD/build/verify-reep/$(date +%Y%m%d-%H%M%S)"
mkdir -p "$REEP_EVIDENCE"
nohup "$ANDROID_HOME/emulator/emulator" -avd ReepApi36 \
  -no-window -no-audio -no-boot-anim -no-snapshot-load \
  -gpu swiftshader_indirect -camera-back none -camera-front none -no-metrics \
  >"$REEP_EVIDENCE/emulator.log" 2>&1 &
echo $! >"$REEP_EVIDENCE/emulator.pid"
adb wait-for-device
until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ]; do sleep 2; done
.agents/skills/verify-reep/bin/reep-verify launch
```

`launch` clears `com.reep.reep` app data, enables device location, starts `flutter --no-version-check run --no-pub -d "$REEP_DEVICE" --debug`, waits for the process, and waits for the visible `REEP` home screen. It prints:

```text
ready device=emulator-5554 package=com.reep.reep
```

The command fails if Flutter, adb, the emulator, or the app build is unavailable. The default ready timeout is 900 seconds; set `REEP_LAUNCH_TIMEOUT` to change it. The full Flutter output is at `$REEP_EVIDENCE/flutter-run.log`.

Teardown is `reep-verify cleanup`. It kills only the Flutter process recorded by this run, then stops and clears the app on the owned emulator. It leaves evidence in `$REEP_EVIDENCE`.

## Doctor

Run this before driving when the instance looks wrong:

```sh
.agents/skills/verify-reep/bin/reep-verify doctor
```

A healthy instance prints `ok` with the device serial, package, process ID, and version. A failure names the missing tool, disconnected device, stopped app, or missing home-screen text.

## Drive

Use the helper for visible UI actions:

```sh
V=.agents/skills/verify-reep/bin/reep-verify
$V wait "REEP"
$V tap "开始跑步"
$V tap-contains "自由跑"
$V wait "暂停"
$V screenshot "free-run/running.png"
$V hierarchy "free-run/running.xml"
$V tap "暂停"
$V wait "结束"
$V logcat "free-run/logcat.txt"
```

`tap` matches exact visible text or accessibility text. `tap-contains` is for list entries whose node contains extra summary text; add `--first` when the list has repeated labels. `swipe` and `swipe-contains` perform a right-to-left gesture on one matching node. `type` enters ASCII text into the focused field. Use `wait` after every navigation or state change.

Do not tap coordinates. Do not drive an app instance that this run did not start.

## Evidence

Put artifacts under `$REEP_EVIDENCE`. The helper writes:

- `screenshot "free-run/live.png"` writes `$REEP_EVIDENCE/free-run/live.png`.
- `hierarchy "free-run/live.xml"` writes `$REEP_EVIDENCE/free-run/live.xml`.
- `logcat "free-run/logcat.txt"` writes `$REEP_EVIDENCE/free-run/logcat.txt`.

A proof must show the user action and the resulting state. Capture the screen before and after a mutation. For saved data, reopen the feature through the normal navigation path and show the saved value again. Use the real app path. Do not use test-only endpoints or internal state setters.

If a precondition fails, report the command and the missing precondition. Do not substitute a different entry point and call it verified.

## Cleanup

Run cleanup after every successful or failed drive:

```sh
.agents/skills/verify-reep/bin/reep-verify cleanup
```

Cleanup removes only the Flutter process and scratch app data created by the run. Keep `$REEP_EVIDENCE` after cleanup. If this run started the emulator, stop that owned emulator after cleanup:

```sh
adb -s "$REEP_DEVICE" emu kill
```

## Helpers

The executable helper is `.agents/skills/verify-reep/bin/reep-verify`. It exposes `doctor`, `launch`, `wait`, `tap`, `swipe`, `swipe-contains`, `tap-contains`, `type`, `screenshot`, `hierarchy`, `logcat`, and `cleanup`.

The feature map in `features/README.md` is the maintained list of user-facing journeys. Add a feature file when a new user path becomes visible.
