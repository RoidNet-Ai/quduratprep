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

  /// A set drawn from one question type, for a weakest-type chip.
  List<Question> ofType(String type, {int count = 20}) {
    final pool = _pool.where((q) => q.type == type).toList()..shuffle(_random);
    return pool.take(count).toList();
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

  /// Five sections of 24, drawn round-robin across archetypes so no shape
  /// repeats twice in a row and none dominates a section.
  List<List<Question>> mockSections() {
    const total = 5 * 24;
    final byType = <String, List<Question>>{};
    for (final q in _pool) {
      byType.putIfAbsent(q.type, () => <Question>[]).add(q);
    }
    for (final list in byType.values) {
      list.shuffle(_random);
    }
    final order = byType.keys.toList()..shuffle(_random);
    final chosen = <Question>[];
    var round = 0;
    while (chosen.length < total) {
      var added = false;
      for (final type in order) {
        final list = byType[type]!;
        if (round < list.length) {
          chosen.add(list[round]);
          added = true;
          if (chosen.length == total) break;
        }
      }
      if (!added) break;
      round++;
    }
    // Anything left over (a thin track) tops up from the pool without repeats.
    if (chosen.length < total) {
      final used = chosen.map((q) => q.id).toSet();
      final rest = _pool.where((q) => !used.contains(q.id)).toList()..shuffle(_random);
      chosen.addAll(rest.take(total - chosen.length));
    }

    final sections = <List<Question>>[];
    for (var i = 0; i < 5; i++) {
      sections.add(chosen.sublist(i * 24, (i + 1) * 24));
    }
    return sections;
  }
}
