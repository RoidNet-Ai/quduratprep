import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quduratprep/app.dart';
import 'package:quduratprep/core/data/bank.dart';
import 'package:quduratprep/core/state/app_state.dart';

/// An icon button with no name is silent to a screen reader: it announces
/// nothing, so the control may as well not exist for that student. This walks
/// every screen that carries one and fails on any button without a tooltip,
/// which is what supplies its accessible name.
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

void _expectEveryIconButtonNamed(WidgetTester tester, String where) {
  final buttons = tester.widgetList<IconButton>(find.byType(IconButton)).toList();
  final unnamed = buttons.where((b) => (b.tooltip ?? '').trim().isEmpty).toList();
  expect(
    unnamed,
    isEmpty,
    reason: '$where has ${unnamed.length} icon button(s) with no tooltip, so a screen '
        'reader announces nothing: ${unnamed.map((b) => b.icon).join(', ')}',
  );
}

void main() {
  testWidgets('every icon button on home, practice and mock is named', (tester) async {
    await _pump(
      tester,
      const Progress(onboarded: true, disclaimerAccepted: true, localeCode: 'ar'),
    );
    _expectEveryIconButtonNamed(tester, 'home');

    await tester.tap(find.text('ابدأ التدريب'));
    await tester.pumpAndSettle();
    _expectEveryIconButtonNamed(tester, 'practice');

    await tester.tap(find.byType(IconButton).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('رجوع'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('ابدأ المحاكاة'));
    await tester.pumpAndSettle();
    _expectEveryIconButtonNamed(tester, 'mock intro');

    await tester.tap(find.text('ابدأ القسم الأول'));
    await tester.pumpAndSettle();
    _expectEveryIconButtonNamed(tester, 'mock question');
  });

  testWidgets('every icon button in the notebook is named', (tester) async {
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
    expect(find.byType(IconButton), findsWidgets);
    _expectEveryIconButtonNamed(tester, 'error notebook');
  });
}
