import 'package:flutter_test/flutter_test.dart';
import 'package:quduratprep/core/l10n/digits.dart';

void main() {
  test('every Latin digit becomes Arabic-Indic', () {
    expect(arabicDigits('120'), '١٢٠');
    expect(arabicDigits('قسم 3 من 5'), 'قسم ٣ من ٥');
    expect(arabicDigits('3.5'), '٣٫٥');
    expect(hasLatinDigit(arabicDigits('2026-12-13')), isFalse);
  });

  test('clock keeps the colon and converts digits', () {
    expect(clock(125, arabic: true), '٠٢:٠٥');
    expect(clock(125, arabic: false), '02:05');
  });
}
