// The mock must spread across archetypes: no shape twice in a row and no
// shape dominating a section, so a student never meets the same problem
// twice in one sitting.
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:quduratprep/core/config/app_config.dart';
import 'package:quduratprep/core/data/bank.dart';
import 'package:quduratprep/core/data/session.dart';
import 'package:quduratprep/core/models/question.dart';
import 'package:quduratprep/core/state/app_state.dart';

void main() {
  test('a release build keeps the real exam shape', () {
    // The emulator walk builds with a shorter section through a dart-define so
    // it can reach the results screen in one job. That must never leak into a
    // build a student installs.
    expect(AppConfig.questionsPerSection, 24);
    expect(AppConfig.mockSections, 5);
    expect(AppConfig.sectionSeconds, 25 * 60);
  });

  TestWidgetsFlutterBinding.ensureInitialized();

  for (final track in ['general', 'graduates']) {
    test('$track mock spreads across archetypes', () async {
      final bank = await Bank.load();
      final builder = SessionBuilder(bank, Progress(track: track), Random(7));
      final sections = builder.mockSections();

      expect(sections.length, 5);
      for (final section in sections) {
        expect(section.length, 24);
        final byType = <String, int>{};
        for (final q in section) {
          byType[q.type] = (byType[q.type] ?? 0) + 1;
        }
        for (final entry in byType.entries) {
          expect(entry.value, lessThanOrEqualTo(6), reason: '${entry.key} repeats in one section of $track');
        }
        for (var i = 1; i < section.length; i++) {
          expect(section[i].type == section[i - 1].type, isFalse, reason: 'same archetype twice in a row in $track');
        }
      }
      final ids = sections.expand((s) => s).map((Question q) => q.id).toList();
      expect(ids.toSet().length, ids.length, reason: 'a question repeats inside one mock');
    });
  }
}
