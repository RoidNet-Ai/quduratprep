#!/usr/bin/env bash
# Runs on the CI runner inside an Android emulator: installs the debug build,
# walks the real app and captures screenshots from the device itself.
#
# A screen that does not change after a tap is retried (emulators drop input
# events), and if it still does not change the run fails: a screenshot of the
# wrong screen is a failed run, not evidence.
set -uo pipefail

pkg=com.roidnet.quduratprep
out=build/emulator-shots
mkdir -p "$out"

shot() {
  adb exec-out screencap -p > "$out/$1.png" || true
  echo "captured $1"
}

# Two captures are the same screen when the app area matches. The status bar and
# the system button strip are cropped out: the clock ticks every minute, and a
# minute rolling over must never look like navigation.
same() {
  python3 tool/same_screen.py "$out/$1.png" "$out/$2.png"
}

# A real tap, then a same-point press if the emulator drops the first one; a
# few screens (the bottom tabs) ignore one gesture type and take the other.
press() {
  local x="$1" y="$2" mode="$3"
  case "$mode" in
    tap) adb shell input tap "$x" "$y" || true ;;
    hold) adb shell input swipe "$x" "$y" "$x" "$y" 120 || true ;;
    up) adb shell input swipe "$x" "$((y - 45))" "$x" "$((y - 45))" 120 || true ;;
  esac
}

# Tap until the screen changes; arguments are previous shot, next shot, y, x.
# The attempts move up the screen as well as
# changing gesture type, because a target near the window's bottom edge can sit
# inside the system bar's touch strip on some emulator images. If nothing works,
# fail the run and attach the device's own view dump so the next fix is based on
# evidence rather than another guess.
advance() {
  local prev="$1" next="$2" y="${3:-$bottom}" x="${4:-$cx}" attempt mode ty
  for attempt in 1 2 3 4 5; do
    case $attempt in
      1) mode=tap; ty=$y ;;
      2) mode=hold; ty=$y ;;
      3) mode=tap; ty=$((y - 70)) ;;
      4) mode=tap; ty=$((y - 150)) ;;
      5) mode=tap; ty=$((y - 220)) ;;
    esac
    press "$x" "$ty" "$mode"
    sleep 3
    adb exec-out screencap -p > "$out/$next.png" || true
    if ! same "$prev" "$next"; then
      echo "advanced to $next (attempt $attempt, $mode at y=$ty)"
      return 0
    fi
    echo "no change for $next, attempt $attempt ($mode at y=$ty)"
  done
  echo "FAILED: $next is identical to $prev after five taps - the app did not reach that screen"
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1 || true
  adb shell cat /sdcard/ui.xml > "$out/ui-dump.xml" 2>/dev/null || true
  adb shell dumpsys window 2>/dev/null | grep -E "mCurrentFocus|mFocusedApp" > "$out/focus.txt" || true
  exit 1
}

# Taps answer options until one visibly responds.
select_option() {
  local ref="$1" y
  for y in 769 830 890 950 1010 1070; do
    adb shell input swipe "$cx" "$y" "$cx" "$y" 120 || true
    sleep 2
    adb exec-out screencap -p > "$out/tmp-option.png" || true
    sleep 1
    adb exec-out screencap -p > "$out/08b-option-selected.png" || true
    # A real selection changes the screen and then holds still; a transition
    # frame changes and keeps changing, so both checks are required.
    if ! same "$ref" tmp-option && same tmp-option 08b-option-selected; then
      echo "option selected at y=$y"
      return 0
    fi
    echo "no stable change at y=$y"
  done
  echo "FAILED: no answer option responded to a tap"
  exit 1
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

# A cold emulator sometimes raises a system ANR dialog ("Pixel Launcher isn't
# responding") over the app, which then eats every tap. Close system dialogs
# and bring the app back to the front before walking.
adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS >/dev/null 2>&1 || true
adb shell input keyevent 3 >/dev/null 2>&1 || true
sleep 1
adb shell am start -n "$pkg/.MainActivity" >/dev/null 2>&1 || true
sleep 4
shot 01-intro-welcome

# Intro: the primary button sits at the bottom of every step.
advance 01-intro-welcome 02-intro-exam-shape
advance 02-intro-exam-shape 03-intro-track
advance 03-intro-track 04-intro-exam-date
advance 04-intro-exam-date 05-independence-note

# Accept the note, then the subscription screen at the end of the intro.
advance 05-independence-note 06-paywall
advance 06-paywall 07-home

# Practice: open the daily set, answer one question, read the explanation.
advance 07-home 08-practice-question "$((H * 35 / 100))"
sleep 2
shot 08a-practice-settled
select_option 08a-practice-settled
advance 08b-option-selected 09-practice-feedback

# Leave the practice session: it is a full-screen route, so back, not a tab.
adb shell input keyevent 4 || true
sleep 3
shot 09b-back-home
if same 09-practice-feedback 09b-back-home; then
  echo "FAILED: back did not leave the practice session"
  exit 1
fi

# Bottom tabs, which sit at $tab: home on the right in RTL, the error notebook
# in the middle and settings on the left.
advance 09b-back-home 10-error-notebook "$tab" "$cx"
advance 10-error-notebook 11-settings "$tab" "$((W / 6))"

# Back to home, then a full mock: its intro and the first section question.
advance 11-settings 12-home-again "$tab" "$((W * 5 / 6))"
advance 12-home-again 13-mock-intro "$((H * 61 / 100))"
advance 13-mock-intro 14-mock-section-one "$bottom"

ls -la "$out"
