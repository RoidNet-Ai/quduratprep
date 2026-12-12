import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quduratprep/app.dart';
import 'package:quduratprep/core/data/bank.dart';
import 'package:quduratprep/core/state/app_state.dart';

Future<void> _pumpApp(WidgetTester tester, Progress progress) async {
  // Assets are read on a real I/O future, so load the bank outside the test
  // clock and hand it to the provider already resolved.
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

void main() {
  testWidgets('a first run lands on the intro', (tester) async {
    await _pumpApp(tester, const Progress());
    expect(find.text('تدريب حقيقي على القدرات'), findsOneWidget);
  });

  testWidgets('home shows the practice and mock cards', (tester) async {
    await _pumpApp(
      tester,
      const Progress(onboarded: true, disclaimerAccepted: true, localeCode: 'ar'),
    );
    expect(find.text('قدرات: تدريب واختبارات'), findsOneWidget);
    expect(find.text('تدريب'), findsOneWidget);
    expect(find.text('محاكاة كاملة'), findsOneWidget);
  });
}
