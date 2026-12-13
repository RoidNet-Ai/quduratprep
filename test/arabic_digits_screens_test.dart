import 'dart:convert';

import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quduratprep/app.dart';
import 'package:quduratprep/core/data/bank.dart';
import 'package:quduratprep/core/l10n/strings.dart';
import 'package:quduratprep/core/state/app_state.dart';

/// A count rendered into an Arabic screen must be Arabic-Indic, wherever it is
/// interpolated. These tests guard the pattern, not the screens where it once
/// went wrong: any Latin digit inside an Arabic string, or on an Arabic screen,
/// fails the build.
final _latinDigit = RegExp(r'[0-9]');

Future<void> _pump(WidgetTester tester, Progress progress) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final bank = await tester.runAsync(Bank.load);
  SharedPreferences.setMockInitialValues({
    'quduratprep_progress_v1': jsonEncode(progress.toJson()),
  });
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(overrides: [
    prefsProvider.overrideWithValue(prefs),
    bankProvider.overrideWith((ref) => bank!),
  ]);
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: const QuduratApp(),
  ));
  await tester.pumpAndSettle();
}

/// Scroll the screen to its end in steps, checking every frame it shows. A
/// lazy list only builds what is visible, so a check at the top says nothing
/// about the rest of the screen.
Future<void> _expectNoLatinDigitsDown(WidgetTester tester, String where, Finder last) async {
  for (var i = 0; i < 6; i++) {
    if (last.evaluate().isNotEmpty) break;
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
    await tester.pumpAndSettle();
    _expectNoLatinDigits(tester, '$where (scrolled ${i + 1})');
  }
  expect(last, findsWidgets, reason: 'never reached the bottom of $where');
  _expectNoLatinDigits(tester, '$where (bottom)');
}

void _expectNoLatinDigits(WidgetTester tester, String where) {
  final offenders = <String>[];
  for (final widget in tester.widgetList<Text>(find.byType(Text))) {
    final data = widget.data ?? widget.textSpan?.toPlainText() ?? '';
    if (_latinDigit.hasMatch(data)) offenders.add(data);
  }
  expect(offenders, isEmpty, reason: 'Latin digits on $where: ${offenders.take(5).join(' | ')}');
}

void main() {
  test('a substituted count comes out Arabic-Indic', () {
    final s = Strings('ar');
    final text = s.t('questionOf', {'i': '12', 'n': '24'});
    expect(text, contains('١٢'));
    expect(text, contains('٢٤'));
    expect(_latinDigit.hasMatch(text), isFalse);
  });

  testWidgets('the home screen shows no Latin digits', (tester) async {
    await _pump(
      tester,
      Progress(
        onboarded: true,
        disclaimerAccepted: true,
        localeCode: 'ar',
        examDate: DateTime.now().add(const Duration(days: 12)).toIso8601String().substring(0, 10),
      ),
    );
    expect(find.text('أضعف الأنواع'), findsOneWidget, reason: 'the home screen did not render');
    _expectNoLatinDigits(tester, 'home');
    await _expectNoLatinDigitsDown(tester, 'home', find.textContaining('سؤالاً'));
  });


  test('every bank string is Arabic-Indic once formatted', () async {
    // The bank is an asset file, not code: its text reaches the screen through
    // the digit formatter or not at all. This checks the formatter on every
    // string in the bank, so a screen nobody remembered to visit cannot hide a
    // Latin digit inside a question.
    final s = Strings('ar');
    var checked = 0;
    final offenders = <String>[];
    for (final path in const [
      'assets/questions/general_verbal.json',
      'assets/questions/general_quant.json',
      'assets/questions/graduates_verbal.json',
      'assets/questions/graduates_quant.json',
    ]) {
      final raw = await rootBundle.loadString(path);
      final items = (jsonDecode(raw) as Map<String, dynamic>)['items'] as List;
      for (final item in items.cast<Map<String, dynamic>>()) {
        final texts = <String>[
          item['prompt'] as String? ?? '',
          item['explanation'] as String? ?? '',
          item['passage'] as String? ?? '',
          item['passage'] as String? ?? '',
          ...(item['options'] as List? ?? const []).cast<String>(),
        ];
        for (final text in texts) {
          checked++;
          final shown = s.d(text);
          if (_latinDigit.hasMatch(shown)) offenders.add('${item['id']}: $shown');
        }
      }
    }
    expect(checked, greaterThan(4000));
    expect(offenders, isEmpty, reason: offenders.take(5).join(' | '));
  });

  testWidgets('the practice question screen shows no Latin digits', (tester) async {
    await _pump(
      tester,
      const Progress(onboarded: true, disclaimerAccepted: true, localeCode: 'ar'),
    );
    await tester.tap(find.text('ابدأ التدريب'));
    await tester.pumpAndSettle();
    // A screen that failed to build shows its error text, which carries Latin
    // digits; say that plainly instead of reporting it as a digit defect.
    expect(find.text('تحقق من الإجابة'), findsOneWidget, reason: 'the practice screen did not render a question');
    _expectNoLatinDigits(tester, 'practice');
  });

  testWidgets('the mock question screen shows no Latin digits', (tester) async {
    await _pump(
      tester,
      const Progress(onboarded: true, disclaimerAccepted: true, localeCode: 'ar'),
    );
    await tester.tap(find.text('ابدأ المحاكاة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابدأ القسم الأول'));
    await tester.pumpAndSettle();
    expect(find.textContaining('السؤال'), findsWidgets, reason: 'the mock question did not render');
    _expectNoLatinDigits(tester, 'mock question');
  });

  testWidgets('the notebook shows no Latin digits in a question it lists', (tester) async {
    // The notebook renders bank text straight from the asset, which is where a
    // missing conversion hides: pick a quantitative question so the prompt is
    // certain to carry digits.
    final bank = (await tester.runAsync(Bank.load))!;
    final question = bank.track('general').firstWhere((q) => RegExp(r'[0-9]').hasMatch(q.prompt));
    await _pump(
      tester,
      Progress(
        onboarded: true,
        disclaimerAccepted: true,
        localeCode: 'ar',
        wrongIds: [question.id],
      ),
    );
    await tester.tap(find.text('أخطائي'));
    await tester.pumpAndSettle();
    _expectNoLatinDigits(tester, 'error notebook');
  });

  testWidgets('the scrolled check fails loudly when it cannot reach its subject', (tester) async {
    await _pump(
      tester,
      const Progress(onboarded: true, disclaimerAccepted: true, localeCode: 'ar'),
    );
    var failed = false;
    try {
      await _expectNoLatinDigitsDown(tester, 'home', find.text('نص لا وجود له'));
    } on TestFailure {
      failed = true;
    }
    expect(failed, isTrue, reason: 'a check that never finds its subject must fail, not pass');
  });
}
