import 'dart:convert';

import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quduratprep/app.dart';
import 'package:quduratprep/core/data/bank.dart';
import 'package:quduratprep/core/state/app_state.dart';

/// Every route the app declares, read from the router itself, is opened, walked
/// to its bottom and checked for Latin digits in any Text and for icon-only tap
/// targets with no accessible name. A list of screens written by hand goes stale
/// the moment a screen is added; this one cannot, because the app is the list.
List<String> declaredRoutes(GoRouter router) {
  final paths = <String>[];
  void collect(List<RouteBase> routes, String parent) {
    for (final route in routes) {
      if (route is GoRoute) {
        final path = route.path.startsWith('/') ? route.path : '$parent${route.path}';
        paths.add(path);
        collect(route.routes, path);
      } else if (route is StatefulShellRoute) {
        for (final branch in route.branches) {
          collect(branch.routes, parent);
        }
      }
    }
  }

  collect(router.configuration.routes, '');
  return paths;
}

final _latinDigit = RegExp(r'[0-9]');

List<String> latinDigitTexts(WidgetTester tester) {
  final offenders = <String>[];
  for (final widget in tester.widgetList<Text>(find.byType(Text))) {
    final data = widget.data ?? widget.textSpan?.toPlainText() ?? '';
    if (_latinDigit.hasMatch(data)) offenders.add(data);
  }
  return offenders;
}

List<String> silentTargets(WidgetTester tester) {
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

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final bank = await tester.runAsync(Bank.load);
  SharedPreferences.setMockInitialValues({
    'quduratprep_progress_v1': jsonEncode(const Progress(
      onboarded: true,
      disclaimerAccepted: true,
      localeCode: 'ar',
      examDate: '2027-03-01',
    ).toJson()),
  });
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(overrides: [
    prefsProvider.overrideWithValue(prefs),
    bankProvider.overrideWith((ref) => bank!),
  ]);
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const QuduratApp()));
  await tester.pumpAndSettle();
  return;
}

void main() {
  testWidgets('every declared route is clean of Latin digits and silent targets', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester);

    // Read the routes from the router the app actually built.
    final container = ProviderScope.containerOf(tester.element(find.byType(QuduratApp)));
    final router = container.read(routerProvider);
    final paths = declaredRoutes(router);
    expect(paths.length, greaterThanOrEqualTo(8), reason: 'routes found: $paths');

    for (final path in paths) {
      router.go(path);
      await tester.pumpAndSettle();
      var sawText = latinDigitTexts(tester).isNotEmpty || find.byType(Text).evaluate().isNotEmpty;
      expect(sawText, isTrue, reason: 'route $path rendered no text at all');

      for (var step = 0; step < 8; step++) {
        expect(latinDigitTexts(tester), isEmpty, reason: 'Latin digits on $path at step $step');
        expect(silentTargets(tester), isEmpty, reason: 'silent tap target on $path at step $step');
        final scrollables = find.byType(Scrollable);
        if (scrollables.evaluate().isEmpty) break;
        await tester.drag(scrollables.first, const Offset(0, -500));
        await tester.pumpAndSettle();
      }
      expect(latinDigitTexts(tester), isEmpty, reason: 'Latin digits at the bottom of $path');
      expect(silentTargets(tester), isEmpty, reason: 'silent tap target at the bottom of $path');
    }
    handle.dispose();
  });
}
