import 'dart:convert';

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
    _expectNoLatinDigits(tester, 'home');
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
}
