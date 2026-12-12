#!/usr/bin/env bash
# Runs on the CI runner inside an Android emulator: installs the debug build,
# walks the real app and captures screenshots from the device itself.
#
# Every step proves where it landed: the device's own view tree must contain a
# string that only that screen carries. A pixel diff is not proof of anything on
# its own - the clock in the status bar moves, and two different screens can look
# alike - so a step whose anchor string is missing fails the run and attaches the
# view dump instead of writing a screenshot that claims to be something it is not.
set -uo pipefail

pkg=com.roidnet.quduratprep
out=build/emulator-shots
mkdir -p "$out"

shot() {
  adb exec-out screencap -p > "$out/$1.png" || true
  echo "captured $1"
}

dump_ui() {
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1 || true
  adb shell cat /sdcard/ui.xml > "$out/ui-now.xml" 2>/dev/null || true
}

# True when the current view tree carries this text.
on_screen() {
  dump_ui
  python3 tool/has_text.py "$out/ui-now.xml" "$1"
}

# Two captures are the same screen when the app area matches. The status bar and
# the system button strip are cropped out: the clock ticks every minute, and a
# minute rolling over must never look like navigation.
same() {
  python3 tool/same_screen.py "$out/$1.png" "$out/$2.png"
}

# A real tap, then a same-point press if the emulator drops the first one.
press() {
  local x="$1" y="$2" mode="$3"
  case "$mode" in
    tap) adb shell input tap "$x" "$y" || true ;;
    hold) adb shell input swipe "$x" "$y" "$x" "$y" 120 || true ;;
  esac
}

fail() {
  echo "FAILED: $1"
  dump_ui
  cp "$out/ui-now.xml" "$out/ui-dump.xml" 2>/dev/null || true
  adb shell dumpsys window 2>/dev/null | grep -E "mCurrentFocus|mFocusedApp" > "$out/focus.txt" || true
  exit 1
}

# advance <previous shot> <next shot> <anchor text> [y] [x]
# Taps, then requires the anchor string to be on screen. Attempts move up the
# screen as well as changing gesture type, because a target near the window's
# bottom edge can sit inside the system bar's touch strip on some images.
advance() {
  local prev="$1" next="$2" anchor="$3" y="${4:-$bottom}" x="${5:-$cx}" attempt mode ty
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
    if on_screen "$anchor"; then
      echo "reached $next: the view tree carries \"$anchor\" (attempt $attempt, $mode at $x,$ty)"
      return 0
    fi
    echo "not $next yet, attempt $attempt ($mode at $x,$ty): \"$anchor\" is not on screen"
  done
  fail "$next never showed \"$anchor\" after five taps; last screen saved as $next.png"
}

# Taps answer options until one visibly responds.
select_option() {
  local ref="$1" y
  for y in 769 830 890 950 1010 1070; do
    adb shell input tap "$cx" "$y" || true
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
  fail "no answer option responded to a tap"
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

# The first screen is the only one with no previous shot to compare against, so
# it is checked by its own anchor before anything is tapped.
shot 01-intro-welcome
on_screen "تدريب حقيقي على القدرات" || fail "the app did not open on the intro; see 01-intro-welcome.png"
echo "reached 01-intro-welcome: the view tree carries the first onboarding title"

# Intro: the primary button sits at the bottom of every step.
advance 01-intro-welcome 02-intro-exam-shape "الاختبار كما هو"
advance 02-intro-exam-shape 03-intro-track "اختر مسارك"
advance 03-intro-track 04-intro-exam-date "موعد اختبارك"
advance 04-intro-exam-date 05-independence-note "قبل أن تبدأ"

# Accept the note, then the subscription screen at the end of the intro.
advance 05-independence-note 06-paywall "تابع بلا حدود"
advance 06-paywall 07-home "أضعف الأنواع"

# Practice: open the daily set, answer one question, read the explanation.
advance 07-home 08-practice-question "تحقق من الإجابة" "$((H * 35 / 100))"
sleep 2
shot 08a-practice-settled
select_option 08a-practice-settled
advance 08b-option-selected 09-practice-feedback "الشرح"

# Leave the practice session: it is a full-screen route, so back, not a tab.
adb shell input keyevent 4 || true
sleep 3
shot 09b-back-home
on_screen "أضعف الأنواع" || fail "back did not return to the home screen; see 09b-back-home.png"
echo "reached 09b-back-home: the view tree carries the home screen's weakest-types card"

# Bottom tabs, which sit at $tab: home on the right in RTL, the error notebook
# in the middle and settings on the left.
advance 09b-back-home 10-error-notebook "دفتر الأخطاء" "$tab" "$cx"
advance 10-error-notebook 11-settings "سياسة الخصوصية" "$tab" "$((W / 6))"

# Back to home, then a full mock: its intro and the first section question.
advance 11-settings 12-home-again "أضعف الأنواع" "$tab" "$((W * 5 / 6))"
advance 12-home-again 13-mock-intro "محاكاة بالشكل الرسمي" "$((H * 61 / 100))"
advance 13-mock-intro 14-mock-section-one "واعرض النتيجة" "$bottom"

ls -la "$out"
