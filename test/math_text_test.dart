import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quduratprep/core/l10n/math_text.dart';

/// Arithmetic is not prose. Arabic runs right to left, but an expression has one
/// order and it is left to right, so an unisolated expression inside an Arabic
/// line lays out with its first term on the right and reads backwards. These
/// checks hold the whole bank to that: every expression carries an isolate, and
/// no operator between two numbers is left in the paragraph direction.
String _format(String text) {
  const map = {'0': '٠', '1': '١', '2': '٢', '3': '٣', '4': '٤', '5': '٥', '6': '٦', '7': '٧', '8': '٨', '9': '٩'};
  return text.split('').map((c) => map[c] ?? c).join();
}

void main() {
  test('an expression is held left to right and the Arabic around it is not', () {
    final out = isolateMath('مجموع زوايا المثلث ١٨٠°، إذن الزاوية الثالثة = ١٨٠ − ٤٥ − ٧٠ = ٦٥°.');
    expect(out.contains('\u2066١٨٠ − ٤٥ − ٧٠ = ٦٥°\u2069'), isTrue, reason: 'the expression is not isolated: $out');
    expect(out.contains('مجموع'), isTrue);
    // The Arabic between the numbers and the expression is untouched: only the
    // run is wrapped, and the bare ١٨٠° before it is left alone.
    expect(out.contains('١٨٠°، إذن الزاوية الثالثة = \u2066'), isTrue, reason: 'an Arabic word was swallowed into an isolate: $out');
  });

  test('an expression with words inside it isolates only the numbers', () {
    final out = isolateMath('المساحة = الطول × العرض = ٢٦ × ٢٤ = ٦٢٤.');
    expect(out.contains('\u2066٢٦ × ٢٤ = ٦٢٤\u2069'), isTrue, reason: out);
    expect(out.contains('الطول'), isTrue);
    expect(hasUnisolatedMath(out), isFalse);
  });

  test('a bare number is not an expression and needs no isolate', () {
    expect(isolateMath('النسبة ٣٠٪'), 'النسبة ٣٠٪');
    expect(isolateMath('السؤال ١ من ٢٤'), 'السؤال ١ من ٢٤');
  });

  test('every explanation and every stem in the bank holds its arithmetic left to right', () {
    final files = Directory('assets/questions')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))
        .toList();
    expect(files, isNotEmpty, reason: 'no question files found, so this test would pass over nothing');
    var checked = 0;
    final offenders = <String>[];
    for (final f in files) {
      final data = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
      for (final item in (data['items'] as List)) {
        final q = item as Map<String, dynamic>;
        for (final field in ['explanation', 'prompt']) {
          final raw = (q[field] as String?) ?? '';
          if (raw.isEmpty) continue;
          checked++;
          final formatted = isolateMath(_format(raw));
          if (hasUnisolatedMath(formatted)) {
            offenders.add('${q['id']} $field: $raw');
          }
        }
        for (final option in (q['options'] as List)) {
          checked++;
          if (hasUnisolatedMath(isolateMath(_format(option as String)))) {
            offenders.add('${q['id']} option: $option');
          }
        }
      }
    }
    expect(checked, greaterThan(3000), reason: 'too few strings checked to be a sweep');
    expect(offenders, isEmpty, reason: 'arithmetic left in the paragraph direction: ${offenders.take(3).join(' || ')}');
  });
}
