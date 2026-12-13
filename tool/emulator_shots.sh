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
mkdir -p "$out" "$out/dumps"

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
      cp "$out/ui-now.xml" "$out/dumps/$next.xml" 2>/dev/null || true
      return 0
    fi
    echo "not $next yet, attempt $attempt ($mode at $x,$ty): \"$anchor\" is not on screen"
  done
  fail "$next never showed \"$anchor\" after five taps; last screen saved as $next.png"
}

# Taps answer options until the check button turns enabled. That state change is
# a fact about the app; a pixel diff is not, because a tap that misses changes
# nothing and a frame that is still animating changes too much.
select_option() {
  local y
  for y in 722 800 880 960 1040 1120; do
    adb shell input tap "$cx" "$y" || true
    sleep 2
    if on_screen "تحقق من الإجابة" && python3 tool/button_state.py "$out/ui-now.xml" "تحقق من الإجابة"; then
      echo "an answer is selected (option at y=$y), the check button is enabled"
      adb exec-out screencap -p > "$out/08b-option-selected.png" || true
      return 0
    fi
    echo "no answer registered at y=$y"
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
advance 13-mock-intro 14-mock-section-one "من ٢٤" "$bottom"

# The clock has to move: two frames twenty-five seconds apart, lower on the
# second one. A timer that renders 24:57 and never ticks looks fine in one frame.
clock() {
  dump_ui
  python3 tool/timer_seconds.py "$out/ui-now.xml"
}
shot 14a-mock-clock-first
first=$(clock)
sleep 25
shot 14b-mock-clock-second
second=$(clock)
echo "mock clock: $first then $second"
if [ "$first" -lt 0 ] || [ "$second" -lt 0 ] || [ "$second" -ge "$first" ]; then
  fail "the mock clock did not count down (read $first, then $second)"
fi
echo "the mock clock counted down from $first to $second"

# Tap the control carrying a label, using the centre the view tree reports. The
# next button moves with the length of the question, so a fixed y drifts off it.
tap_label() {
  local label="$1" xy
  dump_ui
  if xy=$(python3 tool/find_node.py "$out/ui-now.xml" "$label"); then
    set -- $xy
    adb shell input tap "$1" "$2" || true
    return 0
  fi
  return 1
}

# Answer a whole section: select an option, prove the next button turned enabled,
# then press it. The button sits at a different height for a one-line and a
# two-line question, so its position comes from the view tree, never from a guess.
answer_section() {
  local i y xy answered
  for i in $(seq 1 24); do
    answered=0
    for y in 900 1010 800 1120; do
      adb shell input tap "$cx" "$y" || true
      sleep 0.4
      dump_ui
      if python3 tool/button_state.py "$out/ui-now.xml" "السؤال التالي" ||
         python3 tool/button_state.py "$out/ui-now.xml" "واعرض النتيجة"; then
        answered=1
        break
      fi
    done
    [ "$answered" = 1 ] || fail "no answer would register on question $i of the section"
    if xy=$(python3 tool/find_node.py "$out/ui-now.xml" "السؤال التالي"); then
      set -- $xy
      adb shell input tap "$1" "$2" || true
    elif xy=$(python3 tool/find_node.py "$out/ui-now.xml" "واعرض النتيجة"); then
      set -- $xy
      adb shell input tap "$1" "$2" || true
    else
      fail "no next button on question $i of the section"
    fi
    sleep 0.8
  done
  # The last answer records 24 results before the next screen appears.
  sleep 4
}

# Section one ends after its twenty-fourth answer.
answer_section
shot 15-section-break
on_screen "انتهى القسم" || fail "the first section did not end after 24 answers; see 15-section-break.png"
echo "reached 15-section-break: the view tree carries the section-break title"

continue_section
if on_screen "انتهى القسم"; then
  fail "the section break did not clear when the next section was started"
fi
shot 16-mock-section-two

# Sections two to four, then the fifth, which ends the whole mock.
answer_section
on_screen "انتهى القسم" || fail "section two did not end after 24 answers"
continue_section
answer_section
on_screen "انتهى القسم" || fail "section three did not end after 24 answers"
continue_section
answer_section
on_screen "انتهى القسم" || fail "section four did not end after 24 answers"
continue_section
answer_section
shot 17-mock-results
on_screen "نتيجة المحاكاة" || fail "the mock did not reach its results screen after five sections; see 17-mock-results.png"
echo "reached 17-mock-results: the view tree carries the results title"

ls -la "$out"
