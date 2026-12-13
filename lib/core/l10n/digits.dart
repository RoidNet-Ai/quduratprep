/// Arabic-Indic digits, for every numeral a user sees in the Arabic UI.
///
/// The rule is app-wide: in Arabic, numbers are written ٠١٢٣٤٥٦٧٨٩ and a
/// decimal uses ٫. Latin digits are what a developer types, not what a
/// student reads.
const List<String> arabicIndicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];

/// Converts every ASCII digit in [value] to the Arabic-Indic form, and the
/// decimal point to ٫ only when it sits between two digits. A full stop that
/// ends a sentence stays a full stop: turning every dot into a decimal
/// separator makes Arabic sentences end in a comma-shaped mark.
String arabicDigits(String value) {
  final buffer = StringBuffer();
  final chars = value.split('');
  for (var i = 0; i < chars.length; i++) {
    final char = chars[i];
    final code = char.codeUnitAt(0);
    if (code >= 0x30 && code <= 0x39) {
      buffer.write(arabicIndicDigits[code - 0x30]);
    } else if (char == '.' && i > 0 && i + 1 < chars.length && _isAsciiDigit(chars[i - 1]) && _isAsciiDigit(chars[i + 1])) {
      buffer.write('٫');
    } else if (char == '%') {
      buffer.write('٪');
    } else {
      buffer.write(char);
    }
  }
  return buffer.toString();
}

bool _isAsciiDigit(String char) {
  final code = char.codeUnitAt(0);
  return code >= 0x30 && code <= 0x39;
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
