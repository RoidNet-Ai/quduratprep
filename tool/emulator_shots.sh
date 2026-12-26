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
  for i in 1 2; do adb exec-out screencap -p > "$out/$1.png" 2>/dev/null; [ -s "$out/$1.png" ] && break; sleep 2; done
  [ -s "$out/$1.png" ] || { echo "::error::screencap wrote nothing for $1 after two attempts"; exit 1; }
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

fail() {
  echo "FAILED: $1"
  dump_ui
  cp "$out/ui-now.xml" "$out/ui-dump.xml" 2>/dev/null || true
  adb shell dumpsys window 2>/dev/null | grep -E "mCurrentFocus|mFocusedApp" > "$out/focus.txt" || true
  exit 1
}

# Tap the control carrying a label, at the centre the view tree reports. Every
# tap in this walk is found this way: a coordinate is a guess about a layout, and
# a layout changes with the length of a question.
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

# Tap the nth answer option on screen, wherever the layout put it.
tap_option() {
  local index="${1:-1}" xy
  dump_ui
  if xy=$(python3 tool/find_option.py "$out/ui-now.xml" "$index"); then
    set -- $xy
    adb shell input tap "$1" "$2" || true
    return 0
  fi
  return 1
}

# scroll_to <anchor text> [up|down] [max swipes]
# Swipes in small steps until the anchor is in the view tree. A long list cannot
# be reached with one blind swipe: the heading that a single swipe was tuned to
# lands off screen the moment the content above it changes height.
scroll_to() {
  local anchor="$1" dir="${2:-up}" tries="${3:-8}" i
  for i in $(seq 1 "$tries"); do
    if on_screen "$anchor"; then
      return 0
    fi
    if [ "$dir" = up ]; then
      adb shell input swipe "$((W/2))" 1600 "$((W/2))" 900 250 || true
    else
      adb shell input swipe "$((W/2))" 900 "$((W/2))" 1600 250 || true
    fi
    sleep 1
  done
  on_screen "$anchor"
}

# advance <next shot> <anchor text> <label of the control that leads there>
# Taps the control by its label, then requires the anchor string to be on screen.
# A step whose anchor never appears fails the run and attaches the view dump.
advance() {
  local next="$1" anchor="$2" label="$3" attempt
  if on_screen "$anchor"; then
    echo "already on $next"
    cp "$out/ui-now.xml" "$out/dumps/$next.xml" 2>/dev/null || true
    shot "$next"
    return 0
  fi
  for attempt in 1 2 3; do
    if tap_label "$label"; then
      sleep 3
      if on_screen "$anchor"; then
        echo "reached $next: the view tree carries \"$anchor\" (pressed \"$label\", attempt $attempt)"
        cp "$out/ui-now.xml" "$out/dumps/$next.xml" 2>/dev/null || true
        shot "$next"
        return 0
      fi
      echo "pressed \"$label\" but \"$anchor\" is not on screen yet (attempt $attempt)"
    else
      echo "no control carrying \"$label\" on screen (attempt $attempt)"
    fi
    sleep 2
  done
  fail "$next never showed \"$anchor\" after pressing \"$label\"; last screen saved as $next.png"
}

# Taps answer options until the check button turns enabled. That state change is
# a fact about the app; a pixel diff is not, because a tap that misses changes
# nothing and a frame that is still animating changes too much.
select_option() {
  local attempt
  for attempt in 1 2 3; do
    tap_option || fail "no answer option on the practice screen"
    sleep 2
    if on_screen "تحقق من الإجابة" && python3 tool/button_state.py "$out/ui-now.xml" "تحقق من الإجابة"; then
      echo "an answer is selected, the check button is enabled"
      shot 08b-option-selected
      return 0
    fi
    echo "no answer registered, attempt $attempt"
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

# The intro: each step's primary button carries its own label.
advance 02-intro-exam-shape "الاختبار كما هو" "التالي"
advance 03-intro-track "اختر مسارك" "التالي"
advance 04-intro-exam-date "موعد اختبارك" "التالي"
advance 05-independence-note "قبل أن تبدأ" "ابدأ الآن"

# Accept the note, then the subscription screen at the end of the intro.
advance 06-paywall "تابع بلا حدود" "فهمت"
advance 07-home "أضعف الأنواع" "متابعة"

# Practice: open the daily set, answer one question, read the explanation.
advance 08-practice-question "تحقق من الإجابة" "ابدأ التدريب"
sleep 2
shot 08a-practice-settled

# The options sit in a list above the pinned check button. Scroll that list to
# its end and prove the last option clears the button: an option that can never
# be fully read is a question the student answers blind. The comparison is
# geometric, from the view tree, not a guess about a screenshot.
adb shell input swipe "$((W/2))" 1500 "$((W/2))" 600 250 || true
sleep 1
adb shell input swipe "$((W/2))" 1500 "$((W/2))" 600 250 || true
sleep 1
shot 08c-practice-bottom
dump_ui
opt_box=$(python3 tool/option_box.py "$out/ui-now.xml" 4) || fail "the fourth option is not on screen after scrolling the options to the end"
btn_box=$(python3 tool/node_box.py "$out/ui-now.xml" "تحقق من الإجابة") || fail "no check button after scrolling the options"
read -r _ _ _ opt_bottom <<< "$opt_box"
read -r _ btn_top _ _ <<< "$btn_box"
echo "fourth option bottom ${opt_bottom}, check button top ${btn_top}"
[ "$opt_bottom" -le "$btn_top" ] || fail "the fourth option runs under the check button (option bottom ${opt_bottom}, button top ${btn_top}): the last answer cannot be read in full"
echo "reached 08c-practice-bottom: the fourth option clears the pinned check button"
# Back to the top of the question for the next step.
adb shell input swipe "$((W/2))" 600 "$((W/2))" 1500 250 || true
sleep 1
adb shell input swipe "$((W/2))" 600 "$((W/2))" 1500 250 || true
sleep 1

select_option
advance 09-practice-feedback "الشرح" "تحقق من الإجابة"

# Leave the practice session: it is a full-screen route, so back, not a tab.
adb shell input keyevent 4 || true
sleep 3
shot 09b-back-home
on_screen "أضعف الأنواع" || fail "back did not return to the home screen; see 09b-back-home.png"
echo "reached 09b-back-home: the view tree carries the home screen's weakest-types card"

# The bottom tabs carry their own labels, so they are tapped like anything else.
advance 10-error-notebook "دفتر الأخطاء" "أخطائي"
advance 11-settings "سياسة الخصوصية" "الإعدادات"
# The dark theme, on the device, with the status bar following it. A theme is a
# fact about pixels, so the frame's own brightness is the check: the light frame
# must be light and the dark frame must be dark, or the theme did not apply.
light=$(python3 tool/frame_luma.py "$out/11-settings.png")
[ "$light" -gt 150 ] || fail "the light settings frame is not light (luma $light)"
tap_label "داكن" || fail "no dark theme option on the settings screen"
sleep 3
shot 11b-settings-dark
dark=$(python3 tool/frame_luma.py "$out/11b-settings-dark.png")
[ "$dark" -lt 110 ] || fail "the dark theme frame is not dark (luma $dark)"
echo "theme frames: light $light, dark $dark"
tap_label "حسب النظام" || fail "no system theme option on the settings screen"
sleep 3

advance 12-home-again "أضعف الأنواع" "الرئيسية"
advance 13-mock-intro "محاكاة بالشكل الرسمي" "ابدأ المحاكاة"
advance 14-mock-section-one "القسم ١ من ٥" "ابدأ القسم الأول"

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

# The button that leaves a question is labelled by position: السؤال التالي while
# questions remain, أنهِ القسم on the last question of a section, واعرض النتيجة on
# the last question of the mock. Any of them turning enabled proves the answer
# registered.
button_ready() {
  local label
  for label in "السؤال التالي" "أنهِ القسم" "متابعة" "واعرض النتيجة"; do
    if python3 tool/button_state.py "$out/ui-now.xml" "$label"; then
      return 0
    fi
  done
  return 1
}

# Press the button that leaves this question, using the dump already in hand so
# a question costs one view dump instead of two. The mock is 120 questions, and
# every dump is about a second and a half.
press_forward() {
  local label xy
  for label in "السؤال التالي" "أنهِ القسم" "متابعة" "واعرض النتيجة"; do
    if xy=$(python3 tool/find_node.py "$out/ui-now.xml" "$label"); then
      set -- $xy
      adb shell input tap "$1" "$2" || true
      return 0
    fi
  done
  return 1
}

# Answer a whole section: select an option, prove the next button turned enabled,
# then press that button at the centre the view tree reports. The button sits at
# a different height for a one-line and a two-line question, so it is never a
# coordinate in this script.
# The emulator build uses a two-question section (see AppConfig), so the walk
# reaches the section break and the results screen without answering 120
# questions. The release shape stays at 24 and the tests hold it there.
section_questions=2

answer_section() {
  local i answered option xy
  for i in $(seq 1 "$section_questions"); do
    answered=0
    for option in 1 2 3 4; do
      # The dump from the previous step already shows this question.
      if xy=$(python3 tool/find_option.py "$out/ui-now.xml" "$option"); then
        set -- $xy
        adb shell input tap "$1" "$2" || true
      else
        fail "no answer option $option on question $i of the section"
      fi
      sleep 0.5
      dump_ui
      if button_ready; then
        answered=1
        break
      fi
    done
    [ "$answered" = 1 ] || fail "no answer would register on question $i of the section"
    press_forward || fail "no button to leave question $i of the section"
    sleep 0.8
    # Leave the next question's view tree ready for the next iteration.
    dump_ui
  done
  # The last answer records 24 results before the next screen appears.
  sleep 4
}

# Section one ends after its twenty-fourth answer.
answer_section
shot 15-section-break
on_screen "انتهى القسم" || fail "the first section did not end after $section_questions answers; see 15-section-break.png"
echo "reached 15-section-break: the view tree carries the section-break title"

advance 16-mock-section-two "القسم ٢" "ابدأ القسم التالي"

# Sections two to four, then the fifth, which ends the whole mock.
answer_section
on_screen "انتهى القسم" || fail "section two did not end after $section_questions answers"
advance 16b-mock-section-three "القسم ٣" "ابدأ القسم التالي"
answer_section
on_screen "انتهى القسم" || fail "section three did not end after $section_questions answers"
advance 16c-mock-section-four "القسم ٤" "ابدأ القسم التالي"
answer_section
on_screen "انتهى القسم" || fail "section four did not end after $section_questions answers"
advance 16d-mock-section-five "القسم ٥" "ابدأ القسم التالي"
answer_section
shot 17-mock-results
on_screen "نتيجة المحاكاة" || fail "the mock did not reach its results screen after five sections; see 17-mock-results.png"
echo "reached 17-mock-results: the view tree carries the results title"

# The mistakes list. A score alone is the old dead end; the results screen has
# to hand back the questions that went wrong, and a section opened from there
# has to land in practice. Both are asserted on the view tree, not on pixels.
scroll_to "أخطاؤك" up 8 || fail "the results screen has no mistakes section"
shot 18-mock-mistakes
echo "reached 18-mock-mistakes: the results screen carries the mistakes heading"

if scroll_to "أعد هذا القسم" up 8; then
  # The end of the list: the back-to-home button only exists below it.
  scroll_to "العودة إلى الرئيسية" up 14 || fail "the mistakes list never reached the end of the results screen"
  shot 18b-mock-mistakes-bottom
  echo "reached 18b-mock-mistakes-bottom: the list runs to the end of the results screen"

  scroll_to "أعد هذا القسم" down 14 || fail "the redo control went missing on the way back up the mistakes list"
  if tap_label "أعد هذا القسم"; then
    sleep 3
    if on_screen "تحقق من الإجابة"; then
      shot 19-mock-review-practice
      echo "reached 19-mock-review-practice: a section opened from the mistakes list lands in practice"
    else
      fail "the redo control on the mistakes list did not open practice; see 18-mock-mistakes.png"
    fi
  else
    fail "the redo control could not be tapped"
  fi
elif on_screen "كل إجاباتك صحيحة، لا شيء للمراجعة."; then
  echo "NOTE: this sitting had no wrong answers, so the redo path was not exercised on this run"
  scroll_to "العودة إلى الرئيسية" up 14 || fail "the results screen never reached its end"
  shot 18b-mock-mistakes-bottom
else
  fail "the mistakes list showed neither a card to redo nor the no-mistakes line"
fi

ls -la "$out"
