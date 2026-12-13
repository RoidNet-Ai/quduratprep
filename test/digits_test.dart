import 'package:flutter_test/flutter_test.dart';
import 'package:quduratprep/core/l10n/digits.dart';

void main() {
  test('every Latin digit becomes Arabic-Indic', () {
    expect(arabicDigits('120'), '١٢٠');
    expect(arabicDigits('قسم 3 من 5'), 'قسم ٣ من ٥');
    expect(arabicDigits('3.5'), '٣٫٥');
    expect(hasLatinDigit(arabicDigits('2026-12-13')), isFalse);
  });

  test('a full stop stays a full stop and only a decimal point becomes ٫', () {
    // A sentence ending in a full stop must not end in a decimal separator.
    expect(arabicDigits('انتهى القسم.'), 'انتهى القسم.');
    expect(arabicDigits('هذا تقدير تدريبي وليس درجة رسمية من قياس.'), endsWith('.'));
    expect(arabicDigits('4.5'), '٤٫٥');
    expect(arabicDigits('النسبة 4.5% من الطلاب.'), 'النسبة ٤٫٥٪ من الطلاب.');
    // A dot with a digit on only one side is punctuation, not a decimal point.
    expect(arabicDigits('12.'), '١٢.');
    expect(arabicDigits('انتهى 12.'), 'انتهى ١٢.');
    expect(arabicDigits('٣.٥'), '٣.٥');
  });

  test('clock keeps the colon and converts digits', () {
    expect(clock(125, arabic: true), '٠٢:٠٥');
    expect(clock(125, arabic: false), '02:05');
  });
}
