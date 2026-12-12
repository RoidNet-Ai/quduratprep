import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/question.dart';

/// The whole question bank, bundled as JSON assets and read once at startup.
/// Nothing is downloaded: the app works from the first open without a network.
class Bank {
  Bank(this.byTrack);

  final Map<String, List<Question>> byTrack;

  List<Question> track(String id) => byTrack[id] ?? const [];

  int get total => byTrack.values.fold(0, (sum, list) => sum + list.length);

  List<Question> ofType(String trackId, String type) =>
      track(trackId).where((q) => q.type == type).toList();

  static const _files = [
    'assets/questions/general_verbal.json',
    'assets/questions/general_quant.json',
    'assets/questions/graduates_verbal.json',
    'assets/questions/graduates_quant.json',
  ];

  static Future<Bank> load() async {
    final map = <String, List<Question>>{};
    for (final path in _files) {
      final raw = await rootBundle.loadString(path);
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final items = (data['items'] as List)
          .map((e) => Question.fromJson(e as Map<String, dynamic>))
          .toList();
      final track = data['track'] as String;
      map.putIfAbsent(track, () => <Question>[]).addAll(items);
    }
    return Bank(map);
  }
}

final bankProvider = FutureProvider<Bank>((ref) => Bank.load());
