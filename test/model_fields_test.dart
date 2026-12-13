import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quduratprep/app.dart';
import 'package:quduratprep/core/data/bank.dart';
import 'package:quduratprep/core/models/question.dart';
import 'package:quduratprep/core/state/app_state.dart';

/// The fields on Question that reach a screen are prompt, passage, options,
/// explanation and type. Each must pass through the digit formatter; the page
/// that forgets is a page bug, but the field never being formatted anywhere is a
/// data-layer gap, which is how a passage shipped Latin digits inside an Arabic
/// sentence. This builds a question with digits in every rendered field and
/// drives both screens that render one.
final _latinDigit = RegExp(r'[0-9]');

Question _digitHeavy(int n) => Question(
      id: 'synthetic-$n',
      track: 'general',
      section: 'quant',
      type: 'data',
      difficulty: 2,
      prompt: 'ما متوسط 12 و 18؟',
      options: const ['15', '16', '17', '30'],
      answer: 0,
      explanation: 'المجموع 30 ÷ 2 = 15.',
      passage: 'مبيعات 5 أشهر:\nمحرم: 90\nصفر: 40',
    );

Future<void> _pump(WidgetTester tester, Bank bank, Progress progress) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues({
    'quduratprep_progress_v1': jsonEncode(progress.toJson()),
  });
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(overrides: [
    prefsProvider.overrideWithValue(prefs),
    bankProvider.overrideWith((ref) => bank),
  ]);
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const QuduratApp()));
  await tester.pumpAndSettle();
}

void _expectNoLatinDigits(WidgetTester tester, String where) {
  final offenders = <String>[];
  for (final widget in tester.widgetList<Text>(find.byType(Text))) {
    final data = widget.data ?? widget.textSpan?.toPlainText() ?? '';
    if (_latinDigit.hasMatch(data)) offenders.add(data);
  }
  expect(offenders, isEmpty, reason: 'Latin digits on $where: ${offenders.take(4).join(' | ')}');
}

void main() {
  // A mock draws five sections of 24, so the bank has to be able to fill one.
  final bank = Bank({
    'general': List.generate(120, _digitHeavy),
    'graduates': List.generate(120, _digitHeavy),
  });

  testWidgets('every rendered field of a question converts on the practice screen', (tester) async {
    await _pump(tester, bank, const Progress(onboarded: true, disclaimerAccepted: true, localeCode: 'ar'));
    await tester.tap(find.text('ابدأ التدريب'));
    await tester.pumpAndSettle();
    expect(find.textContaining('متوسط'), findsWidgets, reason: 'the prompt did not render');
    _expectNoLatinDigits(tester, 'practice prompt and passage');

    // The explanation renders after checking an answer.
    await tester.tap(find.text('أ').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('تحقق من الإجابة'));
    await tester.pumpAndSettle();
    expect(find.text('الشرح'), findsOneWidget, reason: 'the explanation did not render');
    _expectNoLatinDigits(tester, 'practice explanation');
  });

  testWidgets('every rendered field of a question converts on the mock screen', (tester) async {
    await _pump(tester, bank, const Progress(onboarded: true, disclaimerAccepted: true, localeCode: 'ar'));
    await tester.tap(find.text('ابدأ المحاكاة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابدأ القسم الأول'));
    await tester.pumpAndSettle();
    expect(find.textContaining('متوسط'), findsWidgets, reason: 'the mock question did not render');
    _expectNoLatinDigits(tester, 'mock prompt, passage and options');
  });
}
