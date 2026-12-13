import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/billing/billing.dart';
import '../../core/config/app_config.dart';
import '../../core/data/bank.dart';
import '../../core/data/session.dart';
import '../../core/l10n/digits.dart';
import '../../core/l10n/strings.dart';
import '../../core/models/question.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../practice/practice_page.dart';
import '../paywall/free_limits.dart';
import 'mock_review.dart';

class MockArgs {
  const MockArgs();
}

class MockPage extends ConsumerStatefulWidget {
  const MockPage({super.key, required this.args});
  final MockArgs args;

  @override
  ConsumerState<MockPage> createState() => _MockPageState();
}

enum _Phase { intro, question, pause, done }

class _MockPageState extends ConsumerState<MockPage> {
  _Phase _phase = _Phase.intro;
  List<List<Question>>? _sections;
  int _section = 0;
  int _index = 0;
  int? _selected;
  int _seconds = AppConfig.sectionSeconds;
  Timer? _timer;
  final _answers = <String, int>{};
  final _sectionCorrect = <int>[];
  DateTime? _startedAt;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _start(List<List<Question>> sections) {
    setState(() {
      _sections = sections;
      _phase = _Phase.question;
      _section = 0;
      _index = 0;
      _selected = null;
      _seconds = AppConfig.sectionSeconds;
      _startedAt = DateTime.now();
    });
    _runTimer();
  }

  void _runTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _seconds--);
      if (_seconds <= 0) _finishSection(auto: true);
    });
  }

  void _answer(int option) {
    final q = _sections![_section][_index];
    _answers[q.id] = option;
    setState(() => _selected = option);
  }

  void _next() {
    if (_index + 1 < AppConfig.questionsPerSection) {
      setState(() {
        _index++;
        _selected = _answers[_sections![_section][_index].id];
      });
      return;
    }
    _finishSection();
  }

  Future<void> _finishSection({bool auto = false}) async {
    _timer?.cancel();
    final section = _sections![_section];
    var correct = 0;
    for (final q in section) {
      final answer = _answers[q.id];
      final isCorrect = answer == q.answer;
      if (isCorrect) correct++;
      await ref.read(progressProvider.notifier).recordMockAnswer(q, isCorrect);
    }
    _sectionCorrect.add(correct);
    if (_section + 1 >= AppConfig.mockSections) {
      await _finishMock();
      return;
    }
    setState(() {
      _phase = _Phase.pause;
      _seconds = AppConfig.sectionSeconds;
    });
  }

  Future<void> _finishMock() async {
    final total = _sectionCorrect.fold(0, (a, b) => a + b);
    final used = DateTime.now().difference(_startedAt ?? DateTime.now()).inSeconds;
    await ref.read(progressProvider.notifier).addMock(MockResult(
          at: ProgressNotifier.dayKey(DateTime.now()),
          track: ref.read(progressProvider).track,
          correct: total,
          total: AppConfig.mockSections * AppConfig.questionsPerSection,
          sectionCorrect: List<int>.from(_sectionCorrect),
          secondsUsed: used,
        ));
    setState(() => _phase = _Phase.done);
  }

  void _continueNextSection() {
    setState(() {
      _section++;
      _index = 0;
      _selected = null;
      _seconds = AppConfig.sectionSeconds;
      _phase = _Phase.question;
    });
    _runTimer();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    ref.watch(billingProvider); // the free mock limit follows the store connection
    final bankAsync = ref.watch(bankProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('mockTitle')),
        leading: _phase == _Phase.done
            ? null
            : IconButton(tooltip: s.t('close'), icon: const Icon(Icons.close), onPressed: () => _confirmExit(s)),
        actions: [
          if (_phase == _Phase.question)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Center(
                child: Text(
                  clock(_seconds < 0 ? 0 : _seconds, arabic: Localizations.localeOf(context).languageCode == 'ar'),
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ),
            ),
        ],
      ),
      body: bankAsync.when(
        loading: () => Center(child: Text(s.t('loading'))),
        error: (e, _) => Center(child: Text('$e')),
        data: (bank) {
          switch (_phase) {
            case _Phase.intro:
              return _intro(context, s, bank);
            case _Phase.pause:
              return _pause(context, s);
            case _Phase.done:
              return _results(context, s);
            case _Phase.question:
              return _question(context, s);
          }
        },
      ),
    );
  }

  Widget _intro(BuildContext context, Strings s, Bank bank) {
    // The one free mock is checked here, at the start button, not only on the
    // home card that opens this screen: a link into /mock must meet the same
    // limit as a tap on the card.
    final locked = FreeLimits.mockUsed(ref);
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 12),
          const Icon(Icons.timer_outlined, size: 64, color: AppColors.teal),
          const SizedBox(height: 18),
          Text(s.t('mockIntroTitle'), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          Text(s.t('mockIntroBody'), style: const TextStyle(fontSize: 16, height: 1.8)),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppColors.amber.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(18)),
            child: Text(s.t('examFormat'), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
          const Spacer(),
          FilledButton(
            onPressed: () {
              if (locked) {
                FreeLimits.showMockUsed(context);
                return;
              }
              final builder = SessionBuilder(
                bank,
                ref.read(progressProvider),
                AppConfig.mockSeed > 0 ? Random(AppConfig.mockSeed) : null,
              );
              _start(builder.mockSections());
            },
            child: Text(locked ? s.t('mockLocked') : s.t('mockStart')),
          ),
        ],
      ),
    );
  }

  Widget _pause(BuildContext context, Strings s) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(Icons.local_cafe_outlined, size: 64, color: AppColors.amber),
          const SizedBox(height: 18),
          Text(s.t('sectionBreakTitle'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          Text(s.t('sectionBreakBody'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, height: 1.7)),
          const SizedBox(height: 28),
          FilledButton(onPressed: _continueNextSection, child: Text(s.t('continueSection'))),
        ],
      ),
    );
  }

  Widget _question(BuildContext context, Strings s) {
    final q = _sections![_section][_index];
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                s.t('sectionOf', {'i': '${_section + 1}', 'n': '${AppConfig.mockSections}'}),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            Text(
              s.t('questionOf', {'i': '${_index + 1}', 'n': '${AppConfig.questionsPerSection}'}),
              style: const TextStyle(fontSize: 13),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: (_index + 1) / AppConfig.questionsPerSection,
            minHeight: 8,
            backgroundColor: AppColors.sand,
            color: AppColors.amber,
          ),
        ),
        const SizedBox(height: 18),
        if (q.passage != null)
          Container(
            padding: const EdgeInsets.all(16),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(color: AppColors.sand, borderRadius: BorderRadius.circular(18)),
            child: Text(s.m(q.passage!), style: const TextStyle(fontSize: 15, height: 1.9)),
          ),
        Text(s.m(q.prompt), style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, height: 1.5)),
        const SizedBox(height: 18),
        for (var i = 0; i < q.options.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              onTap: () => _answer(i),
              borderRadius: BorderRadius.circular(18),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                decoration: BoxDecoration(
                  color: _selected == i ? AppColors.teal.withValues(alpha: 0.1) : null,
                  border: Border.all(
                    color: _selected == i ? AppColors.teal : AppColors.teal.withValues(alpha: 0.25),
                    width: _selected == i ? 2 : 1,
                  ),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    Text(
                      const ['أ', 'ب', 'ج', 'د'][i],
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                    ),
                    const SizedBox(width: 14),
                    Expanded(child: Text(s.m(q.options[i]), style: const TextStyle(fontSize: 17, height: 1.5))),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 10),
        FilledButton(
          onPressed: _selected == null ? null : _next,
          child: Text(
            _index + 1 < AppConfig.questionsPerSection
                ? s.t('nextQuestion')
                : (_section + 1 >= AppConfig.mockSections ? s.t('submitMock') : s.t('endSection')),
          ),
        ),
      ],
    );
  }

  Widget _results(BuildContext context, Strings s) {
    final total = _sectionCorrect.fold(0, (a, b) => a + b);
    final all = AppConfig.mockSections * AppConfig.questionsPerSection;
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
      children: [
        const Icon(Icons.emoji_events_outlined, size: 64, color: AppColors.amber),
        const SizedBox(height: 14),
        Text(s.t('mockResultsTitle'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        Text(s.t('correctOf', {'c': '$total', 'n': '$all'}),
            textAlign: TextAlign.center, style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w800)),
        Text(s.t('scoreLabel'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 15)),
        const SizedBox(height: 22),
        Text(s.t('perSection'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        for (var i = 0; i < _sectionCorrect.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                SizedBox(
                  width: 96,
                  child: Text(s.t('sectionOf', {'i': '${i + 1}', 'n': '${AppConfig.mockSections}'}),
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: _sectionCorrect[i] / AppConfig.questionsPerSection,
                      minHeight: 10,
                      backgroundColor: AppColors.sand,
                      color: AppColors.teal,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                // A score reads numerator first. Left to the paragraph's
                // direction it comes out as "٢/٠" for nought of two, which
                // reads as two of nought.
                Text(
                  s.d('${_sectionCorrect[i]}/${AppConfig.questionsPerSection}'),
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
        const SizedBox(height: 22),
        ..._mistakes(context, s),
        const SizedBox(height: 16),
        Text(s.t('mockNote'), style: TextStyle(fontSize: 13, color: AppColors.tealSoft.withValues(alpha: 0.9), height: 1.6)),
        const SizedBox(height: 20),
        FilledButton(onPressed: () => context.go('/home'), child: Text(s.t('backToHome'))),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () {
            _sectionCorrect.clear();
            _answers.clear();
            setState(() => _phase = _Phase.intro);
          },
          child: Text(s.t('retryMock')),
        ),
      ],
    );
  }

  /// The mistakes list: every question the student got wrong or left blank, in
  /// the order they met it, with the answer they gave, the right one, and the
  /// worked explanation. This is the screen's real job; a score alone tells a
  /// student where they stand and not what to do next.
  List<Widget> _mistakes(BuildContext context, Strings s) {
    final mistakes = mockMistakes(
      sections: _sections ?? const <List<Question>>[],
      answers: _answers,
      perSection: AppConfig.questionsPerSection,
    );
    final wrong = <int, List<MockMistake>>{};
    for (final m in mistakes) {
      wrong.putIfAbsent(m.section, () => <MockMistake>[]).add(m);
    }
    final count = mistakes.length;
    final widgets = <Widget>[
      Text(s.t('mistakesTitle'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      Text(
        count == 0 ? s.t('mistakesNone') : s.count(count, 'question'),
        style: TextStyle(fontSize: 14, color: AppColors.tealSoft.withValues(alpha: 0.9)),
      ),
    ];
    for (final entry in wrong.entries) {
      widgets.add(const SizedBox(height: 14));
      widgets.add(Row(
        children: [
          Expanded(
            child: Text(
              s.t('sectionOf', {'i': '${entry.key + 1}', 'n': '${AppConfig.mockSections}'}),
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
          ),
          TextButton(
            onPressed: () => context.go('/practice', extra: PracticeArgs(ids: entry.value.map((m) => m.question.id).toList())),
            child: Text(s.t('reviewSection')),
          ),
        ],
      ));
      for (final m in entry.value) {
        final q = m.question;
        widgets.add(Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppColors.sand, borderRadius: BorderRadius.circular(18)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(s.m(q.prompt), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, height: 1.6)),
                const SizedBox(height: 10),
                Text(
                  s.t('yourAnswer', {'a': _answerText(s, q, m.given)}),
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  s.t('correctAnswerLabel', {'a': _answerText(s, q, q.answer)}),
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                Text(s.t('explanationLabel'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                const SizedBox(height: 4),
                Text(s.m(q.explanation), style: const TextStyle(fontSize: 14, height: 1.8)),
              ],
            ),
          ),
        ));
      }
    }
    return widgets;
  }

  /// An option as the student reads it: its letter and its text, or the blank
  /// they left when the clock ran out.
  String _answerText(Strings s, Question q, int? option) {
    if (option == null || option < 0 || option >= q.options.length) return s.t('notAnswered');
    return '${const ['أ', 'ب', 'ج', 'د'][option]} · ${s.m(q.options[option])}';
  }

  Future<void> _confirmExit(Strings s) async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.t('exitPractice')),
        content: Text(s.t('exitConfirm')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.t('cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(s.t('back'))),
        ],
      ),
    );
    if (leave == true && mounted) context.go('/home');
  }
}
