/// Arabic-Indic digits, for every numeral a user sees in the Arabic UI.
///
/// The rule is app-wide: in Arabic, numbers are written ٠١٢٣٤٥٦٧٨٩ and a
/// decimal uses ٫. Latin digits are what a developer types, not what a
/// student reads.
const List<String> arabicIndicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];

/// Converts every ASCII digit (and the decimal point) in [value] to the
/// Arabic-Indic form. Percent signs and thousands separators are kept as the
/// Arabic convention expects them.
String arabicDigits(String value) {
  final buffer = StringBuffer();
  for (final char in value.split('')) {
    final code = char.codeUnitAt(0);
    if (code >= 0x30 && code <= 0x39) {
      buffer.write(arabicIndicDigits[code - 0x30]);
    } else if (char == '.') {
      buffer.write('٫');
    } else if (char == '%') {
      buffer.write('٪');
    } else {
      buffer.write(char);
    }
  }
  return buffer.toString();
}

/// True when [value] contains any Latin digit, used by the guard test.
bool hasLatinDigit(String value) {
  for (final char in value.split('')) {
    final code = char.codeUnitAt(0);
    if (code >= 0x30 && code <= 0x39) return true;
  }
  return false;
}

/// mm:ss for a countdown, in the locale's digits.
String clock(int totalSeconds, {required bool arabic}) {
  final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
  final s = (totalSeconds % 60).toString().padLeft(2, '0');
  final text = '$m:$s';
  return arabic ? arabicDigits(text) : text;
}
