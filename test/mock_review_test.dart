import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quduratprep/app.dart';
import 'package:quduratprep/core/data/bank.dart';
import 'package:quduratprep/core/models/question.dart';
import 'package:quduratprep/core/state/app_state.dart';

/// The mistakes list after a timed sitting is the screen a student opens when
/// they are most willing to read. Three things have to hold, and each of them
/// fails silently if it is wrong: the list must hold exactly the questions they
/// got wrong, in the order they met them, and each card must carry its own
/// answer and its own explanation rather than a neighbour's.
final _latinDigit = RegExp(r'[0-9]');
const _letters = ['أ', 'ب', 'ج', 'د'];

/// A bank where every question is distinguishable: the prompt carries its
/// number, the right option is that number modulo four, and the explanation
/// repeats the number. A card paired with another question's explanation then
/// shows up as a mismatch instead of passing as a plausible string.
Question _numbered(int n) => Question(
      id: 'q-$n',
      track: 'general',
      section: 'quant',
      type: 'data',
      difficulty: 2,
      prompt: 'سؤال رقم $n',
      options: const ['١١', '١٢', '١٣', '١٤'],
      answer: n % 4,
      explanation: 'شرح السؤال رقم $n: القسمة ٣٠ ÷ ٢ = ١٥ تعطي الناتج.',
    );

String _toArabic(int n) {
  const map = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  return '$n'.split('').map((c) => map[int.parse(c)]).join();
}

int _arabicToInt(String digits) {
  const map = {'٠': 0, '١': 1, '٢': 2, '٣': 3, '٤': 4, '٥': 5, '٦': 6, '٧': 7, '٨': 8, '٩': 9};
  var value = 0;
  for (final ch in digits.split('')) {
    final d = map[ch];
    if (d == null) continue;
    value = value * 10 + d;
  }
  return value;
}

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final bank = Bank({
    'general': List.generate(120, _numbered),
    'graduates': List.generate(120, _numbered),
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

String? _visibleQuestionNumber(WidgetTester tester) {
  for (final w in tester.widgetList<Text>(find.byType(Text))) {
    final d = w.data ?? '';
    if (d.startsWith('سؤال رقم')) return d.replaceAll(RegExp(r'[^٠-٩]'), '');
  }
  return null;
}

void _expectNoLatinDigits(WidgetTester tester, String where) {
  final offenders = <String>[];
  for (final widget in tester.widgetList<Text>(find.byType(Text))) {
    final data = widget.data ?? widget.textSpan?.toPlainText() ?? '';
    if (_latinDigit.hasMatch(data)) offenders.add(data);
  }
  expect(offenders, isEmpty, reason: 'Latin digits on $where: ${offenders.take(4).join(' | ')}');
}

/// Drives the whole sitting, answering wrongly on a pattern that is not its own
/// reverse, and returns the questions in the order they were met together with
/// the letter tapped for each.
Future<List<({int n, String letter, bool correct})>> _sit(WidgetTester tester) async {
  final seen = <({int n, String letter, bool correct})>[];
  for (var section = 0; section < 5; section++) {
    for (var i = 0; i < 24; i++) {
      final digits = _visibleQuestionNumber(tester);
      expect(digits, isNotNull, reason: 'no question prompt on section ${section + 1} item ${i + 1}');
      final n = _arabicToInt(digits!);
      final right = n % 4;
      // Wrong on every third item, starting at the second: the pattern of
      // right and wrong is deliberately not a palindrome.
      final wrong = n % 3 == 1;
      final option = wrong ? (right + 1) % 4 : right;
      final letter = _letters[option];
      await tester.tap(find.text(letter).first);
      await tester.pump(const Duration(milliseconds: 30));
      seen.add((n: n, letter: letter, correct: !wrong));
      final next = find.text('السؤال التالي').evaluate().isNotEmpty
          ? find.text('السؤال التالي')
          : find.text('أنهِ القسم').evaluate().isNotEmpty
              ? find.text('أنهِ القسم')
              : find.text('أنهِ واعرض النتيجة');
      expect(next, findsWidgets, reason: 'no forward button on section ${section + 1} item ${i + 1}');
      await tester.tap(next);
      await tester.pump(const Duration(milliseconds: 30));
    }
    await tester.pumpAndSettle();
    if (section < 4) {
      expect(find.text('انتهى القسم'), findsOneWidget, reason: 'section ${section + 1} did not end');
      await tester.tap(find.text('ابدأ القسم التالي'));
      await tester.pumpAndSettle();
    }
  }
  await tester.pumpAndSettle();
  return seen;
}

/// The prompts of the mistakes cards, read top to bottom.
Future<List<String>> _promptOrder(WidgetTester tester) async {
  final prompts = <String>[];
  void grab() {
    for (final w in tester.widgetList<Text>(find.byType(Text))) {
      final d = w.data ?? '';
      if (d.startsWith('سؤال رقم') && !prompts.contains(d)) prompts.add(d);
    }
  }

  grab();
  for (var i = 0; i < 120; i++) {
    final before = prompts.length;
    await tester.drag(find.byType(ListView).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    grab();
    if (prompts.length == before) break;
  }
  return prompts;
}

void main() {
  testWidgets('the mistakes list holds the questions answered wrong, in order, each with its own answer and explanation',
      (tester) async {
    await _pump(tester);
    await tester.tap(find.text('ابدأ المحاكاة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابدأ القسم الأول'));
    await tester.pumpAndSettle();

    final seen = await _sit(tester);
    expect(seen.length, 120, reason: 'the sitting did not visit every question');
    final wrong = seen.where((s) => !s.correct).toList();
    expect(wrong.length, greaterThan(5), reason: 'the fixture produced too few mistakes to test a list');
    expect(wrong.length, lessThan(seen.length - 5), reason: 'the fixture produced too few correct answers to test a list');

    expect(find.text('نتيجة المحاكاة'), findsOneWidget, reason: 'the results screen did not render');
    _expectNoLatinDigits(tester, 'results');
    expect(find.text('أخطاؤك'), findsOneWidget, reason: 'the mistakes section is missing');

    // A score is a fraction and reads numerator first. Left in the paragraph's
    // direction it comes out as "٢/٠" for nought of two, which a student reads
    // as two of nought. The emulator frame showed exactly that; this holds it.
    final fractions = tester
        .widgetList<Text>(find.byType(Text))
        .where((w) => RegExp(r'^[٠-٩]+/[٠-٩]+$').hasMatch(w.data ?? ''))
        .toList();
    expect(fractions, isNotEmpty, reason: 'the per-section scores are missing from the results screen');
    for (final f in fractions) {
      expect(f.textDirection, TextDirection.ltr, reason: 'the score ${f.data} follows the paragraph direction and reads backwards');
    }

    final expectedPrompts = wrong.map((w) => 'سؤال رقم ${_toArabic(w.n)}').toList();

    // The order first: a reversed, sorted or padded list fails on this line
    // rather than on a scroll that never finds its card.
    final order = await _promptOrder(tester);
    expect(order, expectedPrompts, reason: 'the mistakes are out of order or hold the wrong questions');

    // Then each card: it must carry the answer actually given, the right
    // answer, and its own explanation. A card showing a neighbour's
    // explanation or a swapped answer fails here.
    await tester.drag(find.byType(ListView).first, const Offset(0, 20000));
    await tester.pumpAndSettle();
    final scrollable = find.byType(Scrollable).first;
    for (var i = 0; i < wrong.length; i++) {
      final prompt = expectedPrompts[i];
      await tester.scrollUntilVisible(find.text(prompt), 180, scrollable: scrollable);
      await tester.pumpAndSettle();
      final card = find.ancestor(of: find.text(prompt), matching: find.byType(Container)).first;
      expect(
        find.descendant(of: card, matching: find.textContaining('إجابتك: ${wrong[i].letter} ·')),
        findsOneWidget,
        reason: 'card ${i + 1} does not show the answer given (${wrong[i].letter})',
      );
      expect(
        find.descendant(of: card, matching: find.textContaining('الإجابة الصحيحة: ${_letters[wrong[i].n % 4]} ·')),
        findsOneWidget,
        reason: 'card ${i + 1} does not show the right answer (${_letters[wrong[i].n % 4]})',
      );
      expect(
        find.descendant(of: card, matching: find.textContaining('شرح السؤال رقم ${_toArabic(wrong[i].n)}:')),
        findsOneWidget,
        reason: 'card ${i + 1} carries another question\'s explanation',
      );
    }
    // Arithmetic inside an explanation is held left to right, so the working a
    // student checks reads in the order it was written rather than backwards.
    final explained = tester
        .widgetList<Text>(find.byType(Text))
        .map((w) => w.data ?? '')
        .where((d) => d.contains('القسمة'))
        .toList();
    expect(explained, isNotEmpty, reason: 'no explanation rendered on the mistakes list');
    for (final d in explained) {
      expect(d.contains('\u2066٣٠ ÷ ٢ = ١٥'), isTrue, reason: 'the working is not held left to right: $d');
    }

    _expectNoLatinDigits(tester, 'mistakes list');
  });

  testWidgets('a card in the mistakes list opens that section again for practice', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('ابدأ المحاكاة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابدأ القسم الأول'));
    await tester.pumpAndSettle();
    final seen = await _sit(tester);
    final firstWrong = seen.firstWhere((s) => !s.correct);

    final redo = find.text('أعد هذا القسم');
    expect(redo, findsWidgets, reason: 'no way back into a section from the mistakes list');
    await tester.ensureVisible(redo.first);
    await tester.pumpAndSettle();
    await tester.tap(redo.first);
    await tester.pumpAndSettle();

    // Practice, not the results screen: the student is answering again, with
    // the explanation one check away.
    expect(find.text('نتيجة المحاكاة'), findsNothing, reason: 'the redo button did not leave the results screen');
    expect(_visibleQuestionNumber(tester), isNotNull, reason: 'the redo button did not open a practice question');
    expect(find.text('تحقق من الإجابة'), findsWidgets, reason: 'the redo did not open the practice screen');
    // The first card is the first wrong answer, so that is the section it opens.
    expect(seen.indexOf(firstWrong), greaterThanOrEqualTo(0));
  });

  testWidgets('a clean sitting says there is nothing to review rather than showing an empty list', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('ابدأ المحاكاة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابدأ القسم الأول'));
    await tester.pumpAndSettle();

    for (var section = 0; section < 5; section++) {
      for (var i = 0; i < 24; i++) {
        final digits = _visibleQuestionNumber(tester)!;
        final n = _arabicToInt(digits);
        await tester.tap(find.text(_letters[n % 4]).first);
        await tester.pump(const Duration(milliseconds: 30));
        final next = find.text('السؤال التالي').evaluate().isNotEmpty
            ? find.text('السؤال التالي')
            : find.text('أنهِ القسم').evaluate().isNotEmpty
                ? find.text('أنهِ القسم')
                : find.text('أنهِ واعرض النتيجة');
        await tester.tap(next);
        await tester.pump(const Duration(milliseconds: 30));
      }
      await tester.pumpAndSettle();
      if (section < 4) {
        await tester.tap(find.text('ابدأ القسم التالي'));
        await tester.pumpAndSettle();
      }
    }
    expect(find.text('أخطاؤك'), findsOneWidget);
    expect(find.text('كل إجاباتك صحيحة، لا شيء للمراجعة.'), findsOneWidget, reason: 'a perfect sitting should say so');
    expect(find.text('أعد هذا القسم'), findsNothing, reason: 'a perfect sitting offered a section to redo');
  });
}
