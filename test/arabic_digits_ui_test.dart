// Nothing a student reads in Arabic may show a Latin digit, whatever widget
// drew it: the guard walks the real screens and inspects every rendered Text.
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quduratprep/app.dart';
import 'package:quduratprep/core/data/bank.dart';
import 'package:quduratprep/core/l10n/digits.dart';
import 'package:quduratprep/core/state/app_state.dart';

Future<void> _pump(WidgetTester tester, Progress progress) async {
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
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const QuduratApp()));
  await tester.pumpAndSettle();
}

List<String> _texts(WidgetTester tester) {
  final out = <String>[];
  for (final widget in tester.widgetList<Text>(find.byType(Text))) {
    if (widget.data != null) out.add(widget.data!);
    final span = widget.textSpan;
    if (span != null) out.add(span.toPlainText());
  }
  return out;
}

void main() {
  testWidgets('home renders no Latin digits in Arabic', (tester) async {
    await _pump(tester, const Progress(onboarded: true, disclaimerAccepted: true, localeCode: 'ar'));
    for (final text in _texts(tester)) {
      expect(hasLatinDigit(text), isFalse, reason: 'Latin digit in: $text');
    }
  });
}
