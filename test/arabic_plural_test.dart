import 'package:flutter_test/flutter_test.dart';
import 'package:quduratprep/core/l10n/strings.dart';

/// Arabic changes the noun with the number: one takes the singular, two its own
/// dual form, three to ten the plural, eleven and up the accusative singular.
/// A number concatenated to a fixed noun is wrong at most values, so these are
/// the cases that must hold for every count the app shows.
void main() {
  final ar = Strings('ar');

  test('questions take the right form at one, two, three, ten, eleven and a hundred', () {
    expect(ar.count(1, 'question'), 'سؤال واحد');
    expect(ar.count(2, 'question'), 'سؤالان');
    expect(ar.count(3, 'question'), '٣ أسئلة');
    expect(ar.count(10, 'question'), '١٠ أسئلة');
    expect(ar.count(11, 'question'), '١١ سؤالاً');
    expect(ar.count(20, 'question'), '٢٠ سؤالاً');
    expect(ar.count(100, 'question'), '١٠٠ سؤالاً');
    // Only the number one itself is one: a hundred and one is not, and a
    // hundred and two is not the dual either. The rule reads the last two
    // digits, so 103 is few again.
    expect(ar.count(101, 'question'), '١٠١ سؤالاً');
    expect(ar.count(102, 'question'), '١٠٢ سؤالاً');
    expect(ar.count(103, 'question'), '١٠٣ أسئلة');
    expect(ar.count(201, 'minute'), '٢٠١ دقيقة');
    expect(ar.count(102, 'day'), '١٠٢ يوماً');
  });

  test('minutes and days follow the same rule', () {
    expect(ar.count(1, 'minute'), 'دقيقة واحدة');
    expect(ar.count(2, 'minute'), 'دقيقتان');
    expect(ar.count(5, 'minute'), '٥ دقائق');
    expect(ar.count(125, 'minute'), '١٢٥ دقيقة');
    expect(ar.count(1, 'day'), 'يوم واحد');
    expect(ar.count(2, 'day'), 'يومان');
    expect(ar.count(7, 'day'), '٧ أيام');
    expect(ar.count(30, 'day'), '٣٠ يوماً');
  });

  test('English keeps its two forms', () {
    final en = Strings('en');
    expect(en.count(1, 'question'), '1 question');
    expect(en.count(2, 'question'), '2 questions');
    expect(en.count(20, 'minute'), '20 minutes');
  });

  test('no count leaves a bare Arabic-Indic one next to a word', () {
    // ١ is a bare stroke and reads like an alef between two words, so one is
    // always spelled out rather than printed as a digit.
    for (final unit in ['question', 'minute', 'day']) {
      expect(ar.count(1, unit).contains('١'), isFalse, reason: 'unit $unit prints a bare ١');
    }
  });
}
