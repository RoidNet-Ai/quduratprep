#!/usr/bin/env bash
# Runs on the CI runner inside an Android emulator: installs the debug build,
# walks the real app and captures screenshots from the device itself.
set -uo pipefail

pkg=com.roidnet.quduratprep
out=build/emulator-shots
mkdir -p "$out"

shot() {
  adb exec-out screencap -p > "$out/$1.png" || true
  echo "captured $1"
}

# A screenshot of the same screen twice means the walk did not move: that is a
# failed run, not evidence, so it stops here instead of uploading duplicates.

# Taps the first option that visibly responds. A tap that changes nothing is
# retried a little lower, because a fixed coordinate can land in a gap.
select_option() {
  local ref="$1" y
  for y in 731 780 830 880 930 980; do
    adb shell input tap "$cx" "$y" || true
    sleep 2
    adb exec-out screencap -p > "$out/08b-option-selected.png" || true
    if [ "$(md5sum "$out/08b-option-selected.png" | cut -d' ' -f1)" != "$(md5sum "$out/$ref.png" | cut -d' ' -f1)" ]; then
      echo "option selected at y=$y"
      return 0
    fi
  done
  echo "FAILED: no answer option responded to a tap"
  return 1
}

expect_change() {
  local prev="$1" next="$2"
  local a b
  a=$(md5sum "$out/$prev.png" | cut -d' ' -f1)
  b=$(md5sum "$out/$next.png" | cut -d' ' -f1)
  if [ "$a" = "$b" ]; then
    echo "FAILED: $next is identical to $prev - the app did not reach the next screen"
    exit 1
  fi
}

tap() {
  adb shell input tap "$1" "$2" || true
  sleep "${3:-2}"
}

echo "waiting for device"
adb wait-for-device
adb shell settings put global window_animation_scale 0 || true
adb shell settings put global transition_animation_scale 0 || true
adb shell settings put global animator_duration_scale 0 || true

size=$(adb shell wm size | tr -d '\r' | awk -F' ' '{print $3}')
W=${size%x*}
H=${size#*x}
echo "screen ${W}x${H}"
cx=$((W / 2))
bottom=$((H - 188))
tab=$((H - 150))

echo "installing"
adb install -r build/app/outputs/flutter-apk/app-debug.apk

echo "launching"
adb shell am start -W -n "$pkg/.MainActivity" || true
sleep 14
shot 01-intro-welcome

# Intro: the primary button sits at the bottom of every step.
tap "$cx" "$bottom" 3
shot 02-intro-exam-shape
expect_change 01-intro-welcome 02-intro-exam-shape
tap "$cx" "$bottom" 3
shot 03-intro-track
expect_change 02-intro-exam-shape 03-intro-track
tap "$cx" "$bottom" 3
shot 04-intro-exam-date
expect_change 03-intro-track 04-intro-exam-date
tap "$cx" "$bottom" 4
shot 05-independence-note
expect_change 04-intro-exam-date 05-independence-note

# Accept the note, then the subscription screen at the end of the intro.
tap "$cx" "$bottom" 3
shot 06-paywall
expect_change 05-independence-note 06-paywall
tap "$cx" "$bottom" 4
shot 07-home
expect_change 06-paywall 07-home

# Practice: one question, the answer check, and the explanation.
tap "$cx" "$((H * 35 / 100))" 4
shot 08-practice-question
expect_change 07-home 08-practice-question
select_option 08-practice-question || exit 1
tap "$cx" "$bottom" 3
shot 09-practice-feedback
expect_change 08b-option-selected 09-practice-feedback

# Leave the practice session (it is a full-screen route, so back, not a tab).
adb shell input keyevent 4 || true
sleep 3
shot 09b-back-home
expect_change 09-practice-feedback 09b-back-home

# Error notebook tab (middle) and settings tab (left in RTL).
tap "$cx" "$tab" 3
shot 10-error-notebook
expect_change 09b-back-home 10-error-notebook
tap "$((W / 6))" "$tab" 3
shot 11-settings
expect_change 10-error-notebook 11-settings

# A full mock: intro screen and the first real section question.
tap "$((W * 5 / 6))" "$tab" 3
tap "$cx" "$((H * 61 / 100))" 4
shot 12-mock-intro
expect_change 11-settings 12-mock-intro
tap "$cx" "$bottom" 5
shot 13-mock-section-one
expect_change 12-mock-intro 13-mock-section-one

ls -la "$out"
