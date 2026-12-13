import 'package:flutter_test/flutter_test.dart';
import 'package:quduratprep/core/models/question.dart';
import 'package:quduratprep/features/mock/mock_review.dart';

/// The bank draws a full twenty-four-question section even when the build
/// presents fewer, so the mistakes list has to be told how many of each section
/// the student actually saw. Walking the drawn sections instead lists questions
/// nobody was shown, which the emulator caught and no widget test could: at the
/// release shape the two numbers are both twenty-four.
Question _q(String section, int index) => Question(
      id: '$section-$index',
      track: 'general',
      section: 'quant',
      type: 'data',
      difficulty: 2,
      prompt: 'سؤال $section $index',
      options: const ['أ١', 'ب٢', 'ج٣', 'د٤'],
      answer: (index + int.parse(section.substring(1))) % 4,
      explanation: 'شرح $section $index',
    );

List<List<Question>> _sections() => [
      for (var s = 0; s < 5; s++) [for (var i = 0; i < 24; i++) _q('s$s', i)],
    ];

void main() {
  test('only the questions presented count as mistakes, not the whole drawn section', () {
    final sections = _sections();
    // The student answered the first option on the first two questions of every
    // section. The right answer moves with the section, so the pattern of right
    // and wrong differs section by section: a list that mixed sections up or
    // dropped one cannot match the sequence below.
    final answers = <String, int>{};
    for (final section in sections) {
      for (final q in section.take(2)) {
        answers[q.id] = 0;
      }
    }

    final mistakes = mockMistakes(sections: sections, answers: answers, perSection: 2);

    expect(mistakes.map((m) => m.question.id).toList(),
        ['s0-1', 's1-0', 's1-1', 's2-0', 's2-1', 's3-0', 's4-1'],
        reason: 'the wrong answers of the ten presented, section by section, in the order they were met');
    // Nothing from beyond the second question of a section: those were drawn but
    // never shown, and listing them as mistakes is the defect this guards.
    expect(mistakes.every((m) => int.parse(m.question.id.split('-').last) < 2), isTrue,
        reason: 'a question the student never saw was listed as a mistake');
  });

  test('a blank answer counts as a mistake and keeps its blank', () {
    final sections = _sections();
    final mistakes = mockMistakes(sections: sections, answers: const {}, perSection: 2);
    expect(mistakes.length, 10, reason: 'two blank questions from each of five sections');
    expect(mistakes.first.given, isNull);
    expect(mistakes.map((m) => m.section).toSet(), {0, 1, 2, 3, 4});
  });

  test('at the release shape every drawn question is presented and none is lost', () {
    final sections = _sections();
    final answers = {for (final s in sections) for (final q in s) q.id: q.answer};
    expect(mockMistakes(sections: sections, answers: answers, perSection: 24), isEmpty);
    final allWrong = {for (final s in sections) for (final q in s) q.id: (q.answer + 1) % 4};
    expect(mockMistakes(sections: sections, answers: allWrong, perSection: 24).length, 120);
  });
}
