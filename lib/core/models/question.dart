/// One question from the bundled bank.
class Question {
  const Question({
    required this.id,
    required this.track,
    required this.section,
    required this.type,
    required this.difficulty,
    required this.prompt,
    required this.options,
    required this.answer,
    required this.explanation,
    this.passage,
  });

  final String id;
  final String track;
  final String section;
  final String type;
  final int difficulty;
  final String prompt;
  final List<String> options;
  final int answer;
  final String explanation;
  final String? passage;

  bool get isVerbal => section == 'verbal';

  factory Question.fromJson(Map<String, dynamic> j) => Question(
        id: j['id'] as String,
        track: j['track'] as String,
        section: j['section'] as String,
        type: j['type'] as String,
        difficulty: j['difficulty'] as int? ?? 1,
        prompt: j['prompt'] as String,
        options: (j['options'] as List).cast<String>(),
        answer: j['answer'] as int,
        explanation: j['explanation'] as String,
        passage: j['passage'] as String?,
      );
}

/// The result of one finished mock exam.
class MockResult {
  const MockResult({
    required this.at,
    required this.track,
    required this.correct,
    required this.total,
    required this.sectionCorrect,
    required this.secondsUsed,
  });

  final String at;
  final String track;
  final int correct;
  final int total;
  final List<int> sectionCorrect;
  final int secondsUsed;

  int get percent => total == 0 ? 0 : (correct * 100 / total).round();

  Map<String, dynamic> toJson() => {
        'at': at,
        'track': track,
        'correct': correct,
        'total': total,
        'sectionCorrect': sectionCorrect,
        'secondsUsed': secondsUsed,
      };

  static MockResult fromJson(Map<String, dynamic> j) => MockResult(
        at: j['at'] as String? ?? '',
        track: j['track'] as String? ?? 'general',
        correct: j['correct'] as int? ?? 0,
        total: j['total'] as int? ?? 0,
        sectionCorrect: (j['sectionCorrect'] as List? ?? const []).cast<int>(),
        secondsUsed: j['secondsUsed'] as int? ?? 0,
      );
}
