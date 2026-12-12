import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quduratprep/app.dart';
import 'package:quduratprep/core/data/bank.dart';
import 'package:quduratprep/core/state/app_state.dart';

/// The error notebook is the promise that a question you get wrong stays in
/// front of you. These tests hold that promise to the screen: a recorded error
/// appears with its own text, an empty notebook says so, and answering the same
/// question right takes it out again.
Future<ProviderContainer> _pump(WidgetTester tester, Progress progress) async {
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
  return container;
}

Future<void> _openNotebook(WidgetTester tester) async {
  await tester.tap(find.text('أخطائي'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('an empty notebook says it is empty', (tester) async {
    await _pump(
      tester,
      const Progress(onboarded: true, disclaimerAccepted: true, localeCode: 'ar'),
    );
    await _openNotebook(tester);
    expect(find.text('دفتر الأخطاء'), findsOneWidget);
    expect(find.textContaining('لا أخطاء مسجلة بعد'), findsOneWidget);
  });

  testWidgets('a recorded error shows its question in the notebook', (tester) async {
    final bank = (await tester.runAsync(Bank.load))!;
    final question = bank.track('general').first;
    await _pump(
      tester,
      Progress(
        onboarded: true,
        disclaimerAccepted: true,
        localeCode: 'ar',
        wrongIds: [question.id],
      ),
    );
    await _openNotebook(tester);
    expect(find.textContaining(question.prompt.substring(0, 20)), findsWidgets);
  });

  test('a wrong answer is recorded and a right one clears it', () async {
    final bank = (await Bank.load());
    final question = bank.track('general').first;
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
    addTearDown(container.dispose);
    final notifier = container.read(progressProvider.notifier);

    await notifier.recordAnswer(question, false);
    expect(container.read(progressProvider).wrongIds, contains(question.id));

    await notifier.recordAnswer(question, true);
    expect(container.read(progressProvider).wrongIds, isNot(contains(question.id)));
  });
}
