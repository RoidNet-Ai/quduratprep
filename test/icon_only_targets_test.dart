import 'dart:convert';

import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quduratprep/app.dart';
import 'package:quduratprep/core/data/bank.dart';
import 'package:quduratprep/core/state/app_state.dart';

/// An icon-only tap target is silent unless it carries a tooltip, a semantics
/// label or text of its own. This walks the real semantics tree, so it catches
/// an InkWell around an Icon as readily as an IconButton, which is how a card
/// or a row gets written.
List<String> silentTapTargets(WidgetTester tester) {
  // The root owner has no semantics; the view's does.
  // ignore: deprecated_member_use
  final owner = tester.binding.pipelineOwner.semanticsOwner;
  if (owner == null) return ['semantics tree is not available'];
  final offenders = <String>[];
  void walk(SemanticsNode node) {
    final data = node.getSemanticsData();
    final tappable = data.hasAction(SemanticsAction.tap) || data.hasAction(SemanticsAction.longPress);
    // The accessible name can sit in the label, the tooltip, the hint or the
    // value, and Flutter puts a tooltip there rather than in the label.
    final named = [data.label, data.tooltip, data.hint, data.value].any((t) => t.trim().isNotEmpty);
    if (tappable && !named) {
      offenders.add('rect ${node.rect.size.width.round()}x${node.rect.size.height.round()} at ${node.rect.topLeft}');
    }
    node.visitChildren((child) {
      walk(child);
      return true;
    });
  }

  walk(owner.rootSemanticsNode!);
  return offenders;
}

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

void main() {
  testWidgets('the checker catches a silent icon control and passes a named one', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(
          children: [
            InkWell(onTap: () {}, child: const Icon(Icons.close)),
            Tooltip(
              message: 'إغلاق',
              child: InkWell(onTap: () {}, child: const Icon(Icons.close)),
            ),
            InkWell(onTap: () {}, child: const Text('متابعة')),
          ],
        ),
      ),
    ));
    await tester.pumpAndSettle();
    final offenders = silentTapTargets(tester);
    expect(offenders.length, 1, reason: 'only the bare icon control should be silent: $offenders');
    handle.dispose();
  });

  testWidgets('no silent tap target on the app screens', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      const Progress(onboarded: true, disclaimerAccepted: true, localeCode: 'ar'),
    );
    expect(find.text('أضعف الأنواع'), findsOneWidget, reason: 'the home screen did not render');
    expect(silentTapTargets(tester), isEmpty, reason: 'home');
    // A lazy list only builds what is visible, so the bottom gets its own pass.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.textContaining('سؤالاً'), findsWidgets, reason: 'never reached the bottom of home');
    expect(silentTapTargets(tester), isEmpty, reason: 'home (bottom)');

    await tester.tap(find.text('ابدأ التدريب'));
    await tester.pumpAndSettle();
    expect(silentTapTargets(tester), isEmpty, reason: 'practice');

    await tester.tap(find.byType(IconButton).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('رجوع'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('أخطائي'));
    await tester.pumpAndSettle();
    expect(find.text('دفتر الأخطاء'), findsOneWidget, reason: 'the notebook did not render');
    expect(silentTapTargets(tester), isEmpty, reason: 'error notebook');

    await tester.tap(find.text('الإعدادات'));
    await tester.pumpAndSettle();
    expect(find.text('سياسة الخصوصية'), findsOneWidget, reason: 'the settings screen did not render');
    expect(silentTapTargets(tester), isEmpty, reason: 'settings');
    await tester.drag(find.byType(ListView).first, const Offset(0, -700));
    await tester.pumpAndSettle();
    expect(find.text('تصفير تقدّمي'), findsWidgets, reason: 'never reached the bottom of settings');
    expect(silentTapTargets(tester), isEmpty, reason: 'settings (bottom)');

    // The about screen, one row down the settings list. The subscription row
    // only exists when the store is connected, so this test cannot reach the
    // paywall; the device walk covers that screen instead.
    await tester.drag(find.byType(ListView).first, const Offset(0, -500));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ملاحظة الاستقلالية'));
    await tester.pumpAndSettle();
    expect(silentTapTargets(tester), isEmpty, reason: 'about');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await tester.tap(find.text('الرئيسية'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابدأ المحاكاة'));
    await tester.pumpAndSettle();
    expect(silentTapTargets(tester), isEmpty, reason: 'mock intro');

    await tester.tap(find.text('ابدأ القسم الأول'));
    await tester.pumpAndSettle();
    expect(silentTapTargets(tester), isEmpty, reason: 'mock question');
    handle.dispose();
  });
}
