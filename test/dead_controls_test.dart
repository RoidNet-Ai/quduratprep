import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quduratprep/app.dart';
import 'package:quduratprep/core/data/bank.dart';
import 'package:quduratprep/core/state/app_state.dart';

/// A control that looks tappable and does nothing reads as a broken app. These
/// tests hold the chips on the home and notebook screens to their promise: tap
/// one and a practice set opens on exactly what it named.
Future<void> _pump(WidgetTester tester, Progress progress) async {
  // A phone-shaped surface, so the cards the walk sees on the device are built
  // here too instead of sitting below a 600-pixel test window.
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

void main() {
  testWidgets('a weakest-type chip opens practice for that type', (tester) async {
    await _pump(
      tester,
      const Progress(
        onboarded: true,
        disclaimerAccepted: true,
        localeCode: 'ar',
        attemptsByType: {'odd_one_out': 6},
        correctByType: {'odd_one_out': 1},
      ),
    );
    final chip = find.byType(ActionChip);
    expect(chip, findsWidgets, reason: 'the home screen must show its weakest types as controls');
    await tester.tap(chip.first);
    await tester.pumpAndSettle();
    expect(find.text('تحقق من الإجابة'), findsOneWidget);
    expect(find.textContaining('السؤال'), findsWidgets);
  });

  testWidgets('a notebook type chip opens practice on those mistakes', (tester) async {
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
    await tester.tap(find.text('أخطائي'));
    await tester.pumpAndSettle();
    final chip = find.byType(ActionChip);
    expect(chip, findsWidgets, reason: 'the notebook must show its type counts as controls');
    await tester.tap(chip.first);
    await tester.pumpAndSettle();
    expect(find.text('تحقق من الإجابة'), findsOneWidget);
    expect(find.textContaining(question.prompt.substring(0, 15)), findsWidgets);
  });
}
