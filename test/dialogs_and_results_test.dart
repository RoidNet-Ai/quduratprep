import 'dart:convert';

import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quduratprep/app.dart';
import 'package:quduratprep/core/data/bank.dart';
import 'package:quduratprep/core/models/question.dart';
import 'package:quduratprep/core/state/app_state.dart';

/// The results screen is the most-revisited screen in an exam app, and the exit
/// dialogs are where a student loses a session, so both get their own checks:
/// the score must match the answers fed in, every number must be Arabic-Indic,
/// and the dialog buttons must say what they do and be named for a screen reader.
final _latinDigit = RegExp(r'[0-9]');

Question _correctAtFirst(int n) => Question(
      id: 'synthetic-$n',
      track: 'general',
      section: 'quant',
      type: 'data',
      difficulty: 2,
      prompt: 'ما متوسط 12 و 18؟',
      options: const ['15', '16', '17', '30'],
      answer: 0,
      explanation: 'المجموع 30 ÷ 2 = 15.',
      passage: 'مبيعات 5 أشهر:\nمحرم: 90',
    );

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final bank = Bank({
    'general': List.generate(120, _correctAtFirst),
    'graduates': List.generate(120, _correctAtFirst),
  });
  SharedPreferences.setMockInitialValues({
    'quduratprep_progress_v1': jsonEncode(const Progress(
      onboarded: true,
      disclaimerAccepted: true,
      localeCode: 'ar',
    ).toJson()),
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

List<String> _silentTargets(WidgetTester tester) {
  // ignore: deprecated_member_use
  final owner = tester.binding.pipelineOwner.semanticsOwner;
  if (owner == null) return ['semantics tree is not available'];
  final offenders = <String>[];
  void walk(SemanticsNode node) {
    final data = node.getSemanticsData();
    final tappable = data.hasAction(SemanticsAction.tap) || data.hasAction(SemanticsAction.longPress);
    final named = [data.label, data.tooltip, data.hint, data.value].any((t) => t.trim().isNotEmpty);
    if (tappable && !named) offenders.add('${node.rect.size.width.round()}x${node.rect.size.height.round()}');
    node.visitChildren((child) {
      walk(child);
      return true;
    });
  }

  walk(owner.rootSemanticsNode!);
  return offenders;
}

Future<void> _answerSection(WidgetTester tester) async {
  for (var i = 0; i < 24; i++) {
    await tester.tap(find.text('أ').first);
    await tester.pump(const Duration(milliseconds: 30));
    final next = find.text('السؤال التالي').evaluate().isNotEmpty
        ? find.text('السؤال التالي')
        : find.text('أنهِ القسم').evaluate().isNotEmpty
            ? find.text('أنهِ القسم')
            : find.text('أنهِ واعرض النتيجة');
    expect(next, findsWidgets, reason: 'no forward button on question ${i + 1}');
    await tester.tap(next);
    await tester.pump(const Duration(milliseconds: 30));
  }
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the results screen converts its numbers and scores what was answered', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('ابدأ المحاكاة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابدأ القسم الأول'));
    await tester.pumpAndSettle();

    for (var section = 0; section < 5; section++) {
      await _answerSection(tester);
      if (section < 4) {
        expect(find.text('انتهى القسم'), findsOneWidget, reason: 'section ${section + 1} did not end');
        await tester.tap(find.text('ابدأ القسم التالي'));
        await tester.pumpAndSettle();
      }
    }

    expect(find.text('نتيجة المحاكاة'), findsOneWidget, reason: 'the results screen did not render');
    _expectNoLatinDigits(tester, 'results');
    // Every question was answered with its correct option, so the score must be
    // 120 of 120: a score that renders but is wrong is its own defect.
    expect(find.textContaining('١٢٠ من ١٢٠'), findsOneWidget, reason: 'the score does not match the answers');
  });

  testWidgets('the practice exit dialog is named and reads plainly', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester);
    await tester.tap(find.text('ابدأ التدريب'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(IconButton).first);
    await tester.pumpAndSettle();
    expect(find.text('خروج من التدريب؟'), findsOneWidget, reason: 'the exit dialog did not open');
    expect(find.text('تقدّمك حتى الآن محفوظ.'), findsOneWidget);
    _expectNoLatinDigits(tester, 'practice exit dialog');
    expect(_silentTargets(tester), isEmpty, reason: 'silent target in the practice exit dialog');
    handle.dispose();
  });

  testWidgets('the mock exit dialog is named and reads plainly', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester);
    await tester.tap(find.text('ابدأ المحاكاة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابدأ القسم الأول'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(IconButton).first);
    await tester.pumpAndSettle();
    expect(find.textContaining('خروج'), findsWidgets, reason: 'the mock exit dialog did not open');
    _expectNoLatinDigits(tester, 'mock exit dialog');
    expect(_silentTargets(tester), isEmpty, reason: 'silent target in the mock exit dialog');
    handle.dispose();
  });
}
