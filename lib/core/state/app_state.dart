import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/question.dart';

final prefsProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('prefsProvider must be overridden in main()');
});

/// Everything the app remembers between launches.
class Progress {
  const Progress({
    this.onboarded = false,
    this.disclaimerAccepted = false,
    this.track = 'general',
    this.examDate = '',
    this.localeCode = 'ar',
    this.themeCode = 'system',
    this.dayKey = '',
    this.answeredToday = 0,
    this.answeredTotal = 0,
    this.correctTotal = 0,
    this.wrongIds = const [],
    this.masteredIds = const [],
    this.attemptsByType = const {},
    this.correctByType = const {},
    this.mocks = const [],
  });

  final bool onboarded;
  final bool disclaimerAccepted;
  final String track;
  final String examDate;
  final String localeCode;
  final String themeCode;
  final String dayKey;
  final int answeredToday;
  final int answeredTotal;
  final int correctTotal;

  /// Questions answered wrong and not yet answered right in the notebook.
  final List<String> wrongIds;
  final List<String> masteredIds;
  final Map<String, int> attemptsByType;
  final Map<String, int> correctByType;
  final List<MockResult> mocks;

  Progress copyWith({
    bool? onboarded,
    bool? disclaimerAccepted,
    String? track,
    String? examDate,
    String? localeCode,
    String? themeCode,
    String? dayKey,
    int? answeredToday,
    int? answeredTotal,
    int? correctTotal,
    List<String>? wrongIds,
    List<String>? masteredIds,
    Map<String, int>? attemptsByType,
    Map<String, int>? correctByType,
    List<MockResult>? mocks,
  }) =>
      Progress(
        onboarded: onboarded ?? this.onboarded,
        disclaimerAccepted: disclaimerAccepted ?? this.disclaimerAccepted,
        track: track ?? this.track,
        examDate: examDate ?? this.examDate,
        localeCode: localeCode ?? this.localeCode,
        themeCode: themeCode ?? this.themeCode,
        dayKey: dayKey ?? this.dayKey,
        answeredToday: answeredToday ?? this.answeredToday,
        answeredTotal: answeredTotal ?? this.answeredTotal,
        correctTotal: correctTotal ?? this.correctTotal,
        wrongIds: wrongIds ?? this.wrongIds,
        masteredIds: masteredIds ?? this.masteredIds,
        attemptsByType: attemptsByType ?? this.attemptsByType,
        correctByType: correctByType ?? this.correctByType,
        mocks: mocks ?? this.mocks,
      );

  int get accuracy => answeredTotal == 0 ? 0 : (correctTotal * 100 / answeredTotal).round();

  Map<String, dynamic> toJson() => {
        'onboarded': onboarded,
        'disclaimerAccepted': disclaimerAccepted,
        'track': track,
        'examDate': examDate,
        'localeCode': localeCode,
        'themeCode': themeCode,
        'dayKey': dayKey,
        'answeredToday': answeredToday,
        'answeredTotal': answeredTotal,
        'correctTotal': correctTotal,
        'wrongIds': wrongIds,
        'masteredIds': masteredIds,
        'attemptsByType': attemptsByType,
        'correctByType': correctByType,
        'mocks': mocks.map((m) => m.toJson()).toList(),
      };

  static Progress fromJson(Map<String, dynamic> j) => Progress(
        onboarded: j['onboarded'] as bool? ?? false,
        disclaimerAccepted: j['disclaimerAccepted'] as bool? ?? false,
        track: j['track'] as String? ?? 'general',
        examDate: j['examDate'] as String? ?? '',
        localeCode: j['localeCode'] as String? ?? 'ar',
        themeCode: j['themeCode'] as String? ?? 'system',
        dayKey: j['dayKey'] as String? ?? '',
        answeredToday: j['answeredToday'] as int? ?? 0,
        answeredTotal: j['answeredTotal'] as int? ?? 0,
        correctTotal: j['correctTotal'] as int? ?? 0,
        wrongIds: (j['wrongIds'] as List? ?? const []).cast<String>(),
        masteredIds: (j['masteredIds'] as List? ?? const []).cast<String>(),
        attemptsByType: (j['attemptsByType'] as Map?)?.map((k, v) => MapEntry(k as String, v as int)) ?? const {},
        correctByType: (j['correctByType'] as Map?)?.map((k, v) => MapEntry(k as String, v as int)) ?? const {},
        mocks: (j['mocks'] as List? ?? const [])
            .map((e) => MockResult.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class ProgressNotifier extends Notifier<Progress> {
  static const _key = 'quduratprep_progress_v1';

  @override
  Progress build() {
    final prefs = ref.watch(prefsProvider);
    final raw = prefs.getString(_key);
    if (raw == null) return const Progress();
    try {
      return Progress.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const Progress();
    }
  }

  Future<void> _save() async {
    await ref.read(prefsProvider).setString(_key, jsonEncode(state.toJson()));
  }

  static String dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Resets the daily counter when the calendar day changed.
  void _rollDay() {
    final today = dayKey(DateTime.now());
    if (state.dayKey != today) {
      state = state.copyWith(dayKey: today, answeredToday: 0);
    }
  }

  int get answeredToday {
    if (state.dayKey != dayKey(DateTime.now())) return 0;
    return state.answeredToday;
  }

  Future<void> setOnboarded() async {
    state = state.copyWith(onboarded: true);
    await _save();
  }

  Future<void> acceptDisclaimer() async {
    state = state.copyWith(disclaimerAccepted: true);
    await _save();
  }

  Future<void> setTrack(String track) async {
    state = state.copyWith(track: track);
    await _save();
  }

  Future<void> setExamDate(String date) async {
    state = state.copyWith(examDate: date);
    await _save();
  }

  Future<void> setLocale(String code) async {
    state = state.copyWith(localeCode: code);
    await _save();
  }

  Future<void> setTheme(String code) async {
    state = state.copyWith(themeCode: code);
    await _save();
  }

  /// One answered question: updates counters, per-type accuracy and the
  /// error notebook. A question answered right leaves the notebook.
  Future<void> recordAnswer(Question q, bool correct) async {
    _rollDay();
    final attempts = Map<String, int>.from(state.attemptsByType);
    final correctByType = Map<String, int>.from(state.correctByType);
    attempts[q.type] = (attempts[q.type] ?? 0) + 1;
    if (correct) correctByType[q.type] = (correctByType[q.type] ?? 0) + 1;

    final wrong = List<String>.from(state.wrongIds);
    final mastered = List<String>.from(state.masteredIds);
    if (correct) {
      wrong.remove(q.id);
      if (!mastered.contains(q.id)) mastered.add(q.id);
    } else if (!wrong.contains(q.id)) {
      wrong.add(q.id);
    }

    state = state.copyWith(
      dayKey: dayKey(DateTime.now()),
      answeredToday: state.dayKey == dayKey(DateTime.now()) ? state.answeredToday + 1 : 1,
      answeredTotal: state.answeredTotal + 1,
      correctTotal: state.correctTotal + (correct ? 1 : 0),
      attemptsByType: attempts,
      correctByType: correctByType,
      wrongIds: wrong,
      masteredIds: mastered,
    );
    await _save();
  }

  /// One answered mock question: it feeds the error notebook and the
  /// per-type accuracy, but not the daily free-question counter.
  Future<void> recordMockAnswer(Question q, bool correct) async {
    final attempts = Map<String, int>.from(state.attemptsByType);
    final correctByType = Map<String, int>.from(state.correctByType);
    attempts[q.type] = (attempts[q.type] ?? 0) + 1;
    if (correct) correctByType[q.type] = (correctByType[q.type] ?? 0) + 1;
    final wrong = List<String>.from(state.wrongIds);
    final mastered = List<String>.from(state.masteredIds);
    if (correct) {
      wrong.remove(q.id);
      if (!mastered.contains(q.id)) mastered.add(q.id);
    } else if (!wrong.contains(q.id)) {
      wrong.add(q.id);
    }
    state = state.copyWith(
      attemptsByType: attempts,
      correctByType: correctByType,
      wrongIds: wrong,
      masteredIds: mastered,
    );
    await _save();
  }

  Future<void> removeFromErrors(String id) async {
    final wrong = List<String>.from(state.wrongIds)..remove(id);
    state = state.copyWith(wrongIds: wrong);
    await _save();
  }

  Future<void> addMock(MockResult result) async {
    final list = List<MockResult>.from(state.mocks)..add(result);
    state = state.copyWith(mocks: list);
    await _save();
  }

  Future<void> resetAll() async {
    state = const Progress();
    await _save();
  }
}

final progressProvider = NotifierProvider<ProgressNotifier, Progress>(ProgressNotifier.new);
