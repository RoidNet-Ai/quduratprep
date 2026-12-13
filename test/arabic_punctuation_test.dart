import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quduratprep/core/l10n/digits.dart';
import 'package:quduratprep/core/l10n/strings.dart';

/// Two Arabic punctuation traps: a sentence that ends on the Arabic comma
/// instead of a full stop, and the Arabic decimal separator (٫) used as
/// punctuation between clauses instead of between two digits.
const _arabicComma = '\u060c';
const _decimalSeparator = '\u066b';
const _files = [
  'assets/questions/general_verbal.json',
  'assets/questions/general_quant.json',
  'assets/questions/graduates_verbal.json',
  'assets/questions/graduates_quant.json',
];

List<String> _problems(String value) {
  final problems = <String>[];
  if (value.trimRight().endsWith(_arabicComma)) {
    problems.add('ends on an Arabic comma');
  }
  for (var i = 0; i < value.length; i++) {
    if (value[i] != _decimalSeparator) continue;
    final before = i > 0 ? value[i - 1] : '';
    final after = i + 1 < value.length ? value[i + 1] : '';
    final betweenDigits = before.isNotEmpty && after.isNotEmpty && _isDigit(before) && _isDigit(after);
    if (!betweenDigits) problems.add('decimal separator outside two digits');
  }
  return problems;
}

bool _isDigit(String c) => c.runes.first >= 0x30 && c.runes.first <= 0x39 || (c.runes.first >= 0x660 && c.runes.first <= 0x669);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('no Arabic UI string ends on a comma or misuses the decimal separator', () {
    var checked = 0;
    final failures = <String>[];
    Strings.arabicTable.forEach((key, value) {
      if (key == 'sep') return;
      checked++;
      // Check the string as the student reads it: through the digit converter,
      // which is where a full stop once turned into a decimal separator.
      final shown = arabicDigits(value);
      final problems = _problems(value) + _problems(shown);
      if (problems.isNotEmpty) failures.add('$key: ${problems.join(', ')}');
    });
    expect(checked, greaterThan(100));
    expect(failures, isEmpty, reason: failures.join('\n'));
  });

  test('no bank text ends on a comma or misuses the decimal separator', () async {
    var checked = 0;
    final failures = <String>[];
    for (final path in _files) {
      final raw = await rootBundle.loadString(path);
      final items = (jsonDecode(raw) as Map<String, dynamic>)['items'] as List;
      for (final item in items.cast<Map<String, dynamic>>()) {
        final texts = <String>[
          item['prompt'] as String? ?? '',
          item['explanation'] as String? ?? '',
          ...(item['options'] as List? ?? const []).cast<String>(),
        ];
        for (final text in texts) {
          checked++;
          final problems = _problems(text);
          if (problems.isNotEmpty) failures.add('${item['id']}: ${problems.join(', ')}: ${text.substring(math.max(0, text.length - 40))}');
        }
      }
    }
    expect(checked, greaterThan(1000));
    expect(failures, isEmpty, reason: failures.take(20).join('\n'));
  });
}
