// The bank is the product: every question must be answerable, explained and
// unique, and every track must be able to fill a real-format mock.
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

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
        expect(prompts.add('${q['prompt']}'), isTrue, reason: 'duplicate prompt in $path: ${q['prompt']}');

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

  test('both sections exist in both tracks', () async {
    for (final track in ['general', 'graduates']) {
      for (final section in ['verbal', 'quant']) {
        final data = jsonDecode(await rootBundle.loadString('assets/questions/${track}_$section.json')) as Map<String, dynamic>;
        expect((data['items'] as List), isNotEmpty, reason: '$track $section');
      }
    }
  });
}
