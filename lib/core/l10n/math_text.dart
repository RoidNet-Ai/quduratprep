/// Arithmetic in Arabic text.
///
/// Arabic prose runs right to left, but an expression has one order and it is
/// left to right, in every language. Left to the paragraph direction, "١٨٠ − ٤٥
/// − ٧٠" lays out with ١٨٠ on the right, so a reader following the text computes
/// it backwards, and the same line offers both readings. An isolate tells the
/// layout engine to keep the expression left to right while the Arabic around it
/// stays right to left.
library;

/// LEFT-TO-RIGHT ISOLATE and POP DIRECTIONAL ISOLATE.
const String _lri = '\u2066';
const String _pdi = '\u2069';

/// A run of numbers joined by at least one operator: "٢٦ × ٢٤ = ٦٢٤",
/// "١٨٠ − ٤٥ − ٧٠", "٨٧ ÷ ٢٩٠". Words break a run, so Arabic between two
/// numbers is never swallowed.
const String _number =
    r'\(?[0-9\u0660-\u0669]+(?:[\u066B.,][0-9\u0660-\u0669]+)*[%\u066A\u00B0]?\)?';
const String _operator = r'[+\-\u2212\u00D7\u00F7=*/<>\u2264\u2265]';

final RegExp _expression = RegExp(
  '$_number(?:\\s*$_operator\\s*$_number)+',
);

/// Wraps every arithmetic expression in [text] in a left-to-right isolate.
String isolateMath(String text) {
  if (text.isEmpty) return text;
  return text.replaceAllMapped(_expression, (m) => '$_lri${m[0]}$_pdi');
}

/// True when [text] has an expression outside an isolate: a number, an operator
/// and a number in the paragraph's own direction. The guard tests use this.
bool hasUnisolatedMath(String text) {
  var depth = 0;
  var plain = StringBuffer();
  for (final ch in text.split('')) {
    if (ch == _lri) {
      depth++;
      continue;
    }
    if (ch == _pdi) {
      if (depth > 0) depth--;
      continue;
    }
    if (depth == 0) plain.write(ch);
  }
  return _expression.hasMatch(plain.toString());
}
