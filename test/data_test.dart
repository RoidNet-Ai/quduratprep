// The bank is the product: every question must be answerable, explained and
// unique, and every track must be able to fill a real-format mock.
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quduratprep/core/l10n/strings.dart';

const _files = [
  'assets/questions/general_verbal.json',
  'assets/questions/general_quant.json',
  'assets/questions/graduates_verbal.json',
  'assets/questions/graduates_quant.json',
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every bank file is well formed', () async {
    for (final path in _files) {
      final raw = await rootBundle.loadString(path);
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final items = (data['items'] as List).cast<Map<String, dynamic>>();
      expect(items, isNotEmpty, reason: path);

      final ids = <String>{};
      final prompts = <String>{};
      for (final q in items) {
        final id = q['id'] as String;
        expect(ids.add(id), isTrue, reason: 'duplicate id $id in $path');
        // Reading questions legitimately repeat wording across passages, so the
        // uniqueness key for them is the passage plus the prompt.
        final key = q['type'] == 'reading' ? '${q['passage']}|${q['prompt']}' : '${q['prompt']}';
        expect(prompts.add(key), isTrue, reason: 'duplicate prompt in $path: ${q['prompt']}');

        final options = (q['options'] as List).cast<String>();
        expect(options.length, 4, reason: 'id $id');
        expect(options.toSet().length, 4, reason: 'repeated option in $id');
        final answer = q['answer'] as int;
        expect(answer, inInclusiveRange(0, 3), reason: 'id $id');
        expect((q['explanation'] as String).trim().length, greaterThan(12), reason: 'thin explanation in $id');
        expect(q['section'], anyOf('verbal', 'quant'), reason: 'id $id');
        expect(q['track'], anyOf('general', 'graduates'), reason: 'id $id');
      }
    }
  });

  test('each track can fill a real-format mock', () async {
    final counts = <String, int>{};
    for (final path in _files) {
      final data = jsonDecode(await rootBundle.loadString(path)) as Map<String, dynamic>;
      final items = (data['items'] as List).cast<Map<String, dynamic>>();
      final track = data['track'] as String;
      counts[track] = (counts[track] ?? 0) + items.length;
    }
    expect(counts['general'], greaterThanOrEqualTo(120));
    expect(counts['graduates'], greaterThanOrEqualTo(120));
  });

  test('no quantitative archetype exceeds the cap in any track', () async {
    // Generated archetypes are capped so the bank grows by shapes, not by
    // re-running one template with new numbers. Verbal items are written one
    // by one, so they are held to a share of their own section instead.
    const cap = 24;
    for (final track in ['general', 'graduates']) {
      final data = jsonDecode(await rootBundle.loadString('assets/questions/${track}_quant.json')) as Map<String, dynamic>;
      final counts = <String, int>{};
      for (final q in (data['items'] as List).cast<Map<String, dynamic>>()) {
        final type = q['type'] as String;
        counts[type] = (counts[type] ?? 0) + 1;
      }
      for (final entry in counts.entries) {
        expect(entry.value, lessThanOrEqualTo(cap), reason: '${entry.key} in $track');
      }
    }
  });

  test('no verbal type dominates its section', () async {
    for (final track in ['general', 'graduates']) {
      final data = jsonDecode(await rootBundle.loadString('assets/questions/${track}_verbal.json')) as Map<String, dynamic>;
      final items = (data['items'] as List).cast<Map<String, dynamic>>();
      final counts = <String, int>{};
      for (final q in items) {
        final type = q['type'] as String;
        counts[type] = (counts[type] ?? 0) + 1;
      }
      expect(counts.length, greaterThanOrEqualTo(5), reason: 'verbal formats in $track');
      for (final entry in counts.entries) {
        expect(entry.value / items.length, lessThanOrEqualTo(0.35), reason: '${entry.key} share in $track');
      }
    }
  });

  test('both sections exist in both tracks', () async {
    for (final track in ['general', 'graduates']) {
      for (final section in ['verbal', 'quant']) {
        final data = jsonDecode(await rootBundle.loadString('assets/questions/${track}_$section.json')) as Map<String, dynamic>;
        expect((data['items'] as List), isNotEmpty, reason: '$track $section');
      }
    }
  });

  test('every question type has its own label', () async {
    // A type without a label renders its raw key in the chips, which is how
    // "type_clock_angle" reached a screen once.
    final types = <String>{};
    for (final path in _files) {
      final raw = await rootBundle.loadString(path);
      final items = (jsonDecode(raw) as Map<String, dynamic>)['items'] as List;
      for (final item in items) {
        types.add((item as Map<String, dynamic>)['type'] as String);
      }
    }
    expect(types, isNotEmpty);
    for (final type in types) {
      final arabic = Strings.arabicTable['type_$type'];
      final english = Strings.englishTable['type_$type'];
      expect(arabic, isNotNull, reason: 'no Arabic label for question type $type');
      expect(arabic, isNot('type_$type'), reason: 'the Arabic label for $type is its own key');
      expect(english, isNotNull, reason: 'no English label for question type $type');
    }
  });
}
