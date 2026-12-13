import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

/// The arithmetic in an explanation is a checksum on its own numbers. "٩٥ ÷ ٥ =
/// ١٩" is only true if the group reads ninety-five; reversed it reads fifty-nine
/// and the equation is false. So every equation the bank states has to be true,
/// which catches a generated explanation whose working does not reach its own
/// answer - the same family as a score that renders but is wrong.
const Map<String, String> _digits = {
  '٠': '0', '١': '1', '٢': '2', '٣': '3', '٤': '4',
  '٥': '5', '٦': '6', '٧': '7', '٨': '8', '٩': '9',
};

String _ascii(String text) {
  final b = StringBuffer();
  for (final ch in text.split('')) {
    b.write(_digits[ch] ?? ch);
  }
  // "5% من 540" is a product written as a phrase: five percent of five hundred
  // and forty. Rewrite it as the product before looking for equations, so the
  // left side of that equation is arithmetic rather than a word.
  return b.toString().replaceAll('٪', '%').replaceAllMapped(
        RegExp(r'([0-9]+(?:[.,][0-9]+)?)%\s*من\s*'),
        (m) => '(${m[1]}/100)*',
      );
}

/// A run of numbers and operators that carries at least one "=". Parentheses
/// belong to the numbers on either side of them, so a bracketed step joins the
/// expression instead of splitting it in two.
const String _num = r'\(?[0-9]+(?:[.,][0-9]+)?%?\)?';
final RegExp _equation = RegExp('$_num(?:\\s*[+\\-\u2212\u00D7\u00F7=*/()^]\\s*$_num)+');

/// Recursive descent over + - * / and parentheses, so the working is evaluated
/// with the precedence it was written with rather than left to right.
class _Parser {
  _Parser(this.src);
  final String src;
  int i = 0;

  double parse() {
    final v = _sum();
    if (i != src.length) throw const FormatException('trailing input');
    return v;
  }

  void _skip() {
    while (i < src.length && (src[i] == ' ' || src[i] == '\u00A0')) {
      i++;
    }
  }

  double _sum() {
    var v = _product();
    while (true) {
      _skip();
      if (i < src.length && (src[i] == '+' || src[i] == '-')) {
        final op = src[i++];
        final r = _product();
        v = op == '+' ? v + r : v - r;
      } else {
        return v;
      }
    }
  }

  double _power() {
    var v = _atom();
    while (true) {
      _skip();
      if (i < src.length && src[i] == '^') {
        i++;
        final r = _power();
        v = math.pow(v, r).toDouble();
      } else {
        return v;
      }
    }
  }

  double _product() {
    var v = _power();
    while (true) {
      _skip();
      if (i < src.length && (src[i] == '*' || src[i] == '/')) {
        final op = src[i++];
        final r = _power();
        v = op == '*' ? v * r : v / r;
      } else {
        return v;
      }
    }
  }

  double _atom() {
    _skip();
    if (i < src.length && src[i] == '(') {
      i++;
      final v = _sum();
      _skip();
      if (i < src.length && src[i] == ')') i++;
      return v;
    }
    final start = i;
    while (i < src.length && (RegExp(r'[0-9.]').hasMatch(src[i]))) {
      i++;
    }
    if (start == i) throw const FormatException('no number');
    return double.parse(src.substring(start, i));
  }
}

String _normalise(String expr) => expr
    .replaceAll('×', '*')
    .replaceAll('÷', '/')
    .replaceAll('−', '-')
    .replaceAll('٫', '.')
    .replaceAll('%', '')
    .replaceAll('٪', '');

void main() {
  test('every equation an explanation states is arithmetically true', () {
    final files = Directory('assets/questions')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))
        .toList();
    expect(files, isNotEmpty, reason: 'no question files found, so this would pass over nothing');

    var equations = 0;
    var skipped = 0;
    var withEquals = 0;
    var noEquation = 0;
    final falsehoods = <String>[];
    final unparsed = <String>[];

    for (final f in files) {
      final data = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
      for (final item in (data['items'] as List)) {
        final q = item as Map<String, dynamic>;
        final explanation = (q['explanation'] as String?) ?? '';
        if (!explanation.contains('=')) continue;
        withEquals++;
        var found = 0;
        for (final match in _equation.allMatches(_ascii(explanation))) {
          final raw = match[0]!;
          if (!raw.contains('=')) continue;
          final parts = _normalise(raw).split('=');
          if (parts.length < 2) continue;
          final values = <double>[];
          var ok = true;
          for (final part in parts) {
            try {
              values.add(_Parser(part.trim()).parse());
            } on FormatException {
              ok = false;
              break;
            }
          }
          if (!ok || values.length < 2) {
            skipped++;
            unparsed.add(raw);
            continue;
          }
          equations++;
          found++;
          final first = values.first;
          for (final v in values.skip(1)) {
            if ((v - first).abs() > 1e-6) {
              falsehoods.add('${q['id']}: $raw');
              break;
            }
          }
        }
        if (found == 0) noEquation++;
      }
    }

    expect(equations, greaterThan(500), reason: 'too few equations checked ($equations) to be a sweep of the bank');
    expect(falsehoods, isEmpty, reason: 'equations that are not true: ${falsehoods.take(5).join(' || ')}');
    // ignore: avoid_print
    print('explanations with "=": $withEquals, equations checked: $equations, '
        'unparsed: $skipped, explanations yielding no equation: $noEquation');
    // The threshold is set from the first full run of the bank: every one of its
    // 966 equations parsed, so anything above five per cent unparsed means the
    // parser has fallen behind the bank rather than the bank having changed.
    expect(skipped, lessThanOrEqualTo((equations * 0.05).ceil()),
        reason: 'the checksum is decaying: $skipped of ${equations + skipped} equations could not be parsed');
    expect(equations, greaterThan(0));
  });

  test('the parser itself is not blind', () {
    expect(_Parser('3 + 2').parse(), 5);
    expect(_Parser('90 / 5').parse(), 18);
    expect(_Parser('19 * 3').parse(), 57);
    expect(_Parser('(10 + 30)').parse(), 40);
    expect(() => _Parser('3 +').parse(), throwsA(isA<FormatException>()));
    expect(math.max(1, 2), 2);
  });
}
