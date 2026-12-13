import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quduratprep/core/config/app_config.dart';
import 'package:quduratprep/core/data/bank.dart';
import 'package:quduratprep/core/data/session.dart';
import 'package:quduratprep/core/models/question.dart';
import 'package:quduratprep/core/state/app_state.dart';

/// The emulator walk photographs a mock, so its draw has to be the same on every
/// run: otherwise two builds produce frames of two different sittings, and a
/// screenshot cannot show what changed between them. A release build keeps
/// drawing a fresh sitting, which this also holds.
Question _q(int n) => Question(
      id: 'q-$n',
      track: 'general',
      section: 'quant',
      type: 'data',
      difficulty: 2,
      prompt: 'سؤال $n',
      options: const ['١', '٢', '٣', '٤'],
      answer: 0,
      explanation: 'شرح $n',
    );

Future<List<List<String>>> _draw(Random? random) async {
  final bank = Bank({
    'general': List.generate(200, _q),
    'graduates': List.generate(200, _q),
  });
  SharedPreferences.setMockInitialValues({'quduratprep_progress_v1': jsonEncode(const Progress().toJson())});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
  addTearDown(container.dispose);
  final builder = SessionBuilder(bank, container.read(progressProvider), random);
  return builder.mockSections().map((s) => s.map((q) => q.id).toList()).toList();
}

void main() {
  test('the same seed draws the same sitting, so two runs are comparable', () async {
    final first = await _draw(Random(7));
    final second = await _draw(Random(7));
    expect(first.length, 5);
    expect(first.first.length, 24);
    expect(second, first, reason: 'the walk seed did not reproduce the same sitting');
  });

  test('a different seed draws a different sitting', () async {
    final a = await _draw(Random(7));
    final b = await _draw(Random(8));
    expect(b, isNot(equals(a)), reason: 'the seed is not reaching the draw at all');
  });

  test('without a seed two sittings differ, which is what a student gets', () async {
    final a = await _draw(null);
    final b = await _draw(null);
    expect(b, isNot(equals(a)), reason: 'an unseeded build is repeating one sitting');
  });

  test('a release build leaves the walk seed off', () {
    expect(AppConfig.mockSeed, 0, reason: 'a release build must draw a fresh sitting');
  });
}
