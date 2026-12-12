# quduratprep — قدرات: تدريب واختبارات

Saudi General Aptitude Test (Qudurat) trainer. Original practice questions
with an explanation on every one, a full mock in the real exam shape
(120 questions, 5 sections of 24, 125 minutes), and an error notebook that
keeps every missed question until it is answered right.

- Arabic first (Almarai, Arabic-Indic digits, RTL), English second.
- Works offline: the bank is bundled in `assets/questions/`.
- No ads. Subscription (monthly/yearly) unlocks unlimited practice and mocks.

## The question bank

`tools/gen_bank.py` writes `assets/questions/*.json`.

- Quantitative items come from parameterised templates: the answer is
  computed, never typed, and each explanation is derived from the same
  numbers. `flutter test` checks every item for four distinct options, an
  answer in range, a real explanation and a unique prompt.
- Verbal items are written by hand in `tools/verbal_data.py`.

Regenerate with `python3 tools/gen_bank.py`.

## Checks

```
flutter analyze
flutter test
```

## Emulator screenshots

`ci.yml` runs checks on every push. The emulator job is manual only:

```
gh workflow run ci.yml    # or the Actions tab → Run workflow
```

It installs the debug APK on an Android emulator, walks the app with
`tool/emulator_shots.sh` and uploads the screenshots as the
`emulator-screenshots` artifact.
