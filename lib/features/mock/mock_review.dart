import '../../core/models/question.dart';

/// A question the student got wrong or left blank, and where they met it.
class MockMistake {
  const MockMistake({required this.section, required this.question, required this.given});

  /// Zero-based section the question came from.
  final int section;
  final Question question;

  /// The option the student picked, or null when the clock ran out.
  final int? given;
}

/// The mistakes of a sitting: only the questions that were actually put in
/// front of the student.
///
/// The bank always draws a full twenty-four-question section, even when the
/// build presents a shorter one (the emulator walk presents two), so walking
/// the drawn sections would list questions the student never saw as mistakes.
/// [perSection] is how many of each section they were shown.
List<MockMistake> mockMistakes({
  required List<List<Question>> sections,
  required Map<String, int> answers,
  required int perSection,
}) {
  final out = <MockMistake>[];
  for (var i = 0; i < sections.length; i++) {
    for (final q in sections[i].take(perSection)) {
      final given = answers[q.id];
      if (given == q.answer) continue;
      out.add(MockMistake(section: i, question: q, given: given));
    }
  }
  return out;
}
