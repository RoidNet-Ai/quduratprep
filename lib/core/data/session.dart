import 'dart:math';

import '../models/question.dart';
import '../state/app_state.dart';
import 'bank.dart';

/// Builds practice sets and mock sections from the bundled bank.
class SessionBuilder {
  SessionBuilder(this.bank, this.progress, [Random? random]) : _random = random ?? Random();

  final Bank bank;
  final Progress progress;
  final Random _random;

  List<Question> get _pool => bank.track(progress.track);

  /// Types the student gets wrong most often, most useful first.
  List<String> weakestTypes({int limit = 3}) {
    final scored = <MapEntry<String, double>>[];
    progress.attemptsByType.forEach((type, attempts) {
      if (attempts < 3) return;
      final correct = progress.correctByType[type] ?? 0;
      scored.add(MapEntry(type, correct / attempts));
    });
    scored.sort((a, b) => a.value.compareTo(b.value));
    return scored.take(limit).map((e) => e.key).toList();
  }

  /// A daily set: a few known mistakes first, then a weighted mix.
  List<Question> daily({int count = 20}) {
    final picked = <Question>[];
    final ids = <String>{};
    final byId = {for (final q in _pool) q.id: q};

    for (final id in progress.wrongIds.take(5)) {
      final q = byId[id];
      if (q != null) {
        picked.add(q);
        ids.add(q.id);
      }
    }

    final weak = weakestTypes(limit: 4);
    final weighted = <Question>[];
    for (final q in _pool) {
      if (ids.contains(q.id)) continue;
      final weight = weak.contains(q.type) ? 3 : 1;
      for (var i = 0; i < weight; i++) {
        weighted.add(q);
      }
    }
    weighted.shuffle(_random);
    for (final q in weighted) {
      if (picked.length >= count) break;
      if (ids.add(q.id)) picked.add(q);
    }
    picked.shuffle(_random);
    return picked;
  }

  /// A set from the error notebook only.
  List<Question> fromErrors({int count = 20}) {
    final byId = {for (final q in _pool) q.id: q};
    final list = progress.wrongIds.map((id) => byId[id]).whereType<Question>().toList();
    list.shuffle(_random);
    return list.take(count).toList();
  }

  /// Five sections of 24, mixed verbal and quantitative, no repeats.
  List<List<Question>> mockSections() {
    final verbal = _pool.where((q) => q.isVerbal).toList()..shuffle(_random);
    final quant = _pool.where((q) => !q.isVerbal).toList()..shuffle(_random);
    final total = 5 * 24;
    final verbalTake = min(verbal.length, (total * 0.4).round());
    final chosen = <Question>[
      ...verbal.take(verbalTake),
      ...quant.take(total - verbalTake),
    ]..shuffle(_random);

    final sections = <List<Question>>[];
    for (var i = 0; i < 5; i++) {
      sections.add(chosen.sublist(i * 24, (i + 1) * 24));
    }
    return sections;
  }
}
