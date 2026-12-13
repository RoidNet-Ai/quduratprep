import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/billing/billing.dart';
import '../../core/data/bank.dart';
import '../../core/data/session.dart';
import '../../core/l10n/strings.dart';
import '../../core/models/question.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../paywall/free_limits.dart';

class PracticeArgs {
  const PracticeArgs({this.mode = 'daily', this.ids, this.type});

  /// 'daily' builds a mixed set; 'errors' works the notebook; 'type' drills one
  /// question type, which is what a weakest-type chip on the home screen asks for.
  final String mode;
  final List<String>? ids;

  /// The question type to drill when [mode] is 'type'.
  final String? type;
}

/// One question at a time, feedback and explanation after the check, and the
/// primary action pinned to the bottom so it never moves.
class PracticePage extends ConsumerStatefulWidget {
  const PracticePage({super.key, required this.args});
  final PracticeArgs args;

  @override
  ConsumerState<PracticePage> createState() => _PracticePageState();
}

class _PracticePageState extends ConsumerState<PracticePage> {
  List<Question>? _session;
  int _index = 0;
  int? _selected;
  bool _checked = false;
  int _correct = 0;

  void _build(Bank bank) {
    if (_session != null) return;
    final progress = ref.read(progressProvider);
    final builder = SessionBuilder(bank, progress);
    if (widget.args.ids != null) {
      final byId = {for (final q in bank.track(progress.track)) q.id: q};
      _session = widget.args.ids!.map((id) => byId[id]).whereType<Question>().toList();
    } else if (widget.args.mode == 'errors') {
      _session = builder.fromErrors();
    } else if (widget.args.mode == 'type' && widget.args.type != null) {
      _session = builder.ofType(widget.args.type!);
    } else {
      _session = builder.daily();
    }
  }

  Future<void> _check(BuildContext context) async {
    // The free limit is checked here, at the answer, not only on the home card
    // that opened this set: a student who started with nineteen free questions
    // left must not get a whole set out of the twenty-first.
    if (FreeLimits.practiceUsed(ref)) {
      await FreeLimits.showQuestionsUsed(context);
      return;
    }
    final q = _session![_index];
    final correct = _selected == q.answer;
    setState(() {
      _checked = true;
      if (correct) _correct++;
    });
    await ref.read(progressProvider.notifier).recordAnswer(q, correct);
  }

  void _next() {
    final session = _session!;
    if (_index + 1 >= session.length) {
      setState(() => _index = session.length);
      return;
    }
    setState(() {
      _index++;
      _selected = null;
      _checked = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    ref.watch(billingProvider); // the free limit follows the store connection
    final bankAsync = ref.watch(bankProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.args.mode == 'errors' ? s.t('reviewErrors') : s.t('practiceTitle')),
        leading: IconButton(tooltip: s.t('close'), icon: const Icon(Icons.close), onPressed: () => _confirmExit(context, s)),
      ),
      body: bankAsync.when(
        loading: () => Center(child: Text(s.t('loading'))),
        error: (e, _) => Center(child: Text('$e')),
        data: (bank) {
          // Reached from a notification or a link rather than the home card, the
          // set still refuses to open on a used-up day.
          if (_session == null && FreeLimits.practiceUsed(ref)) {
            return _limit(context, s);
          }
          _build(bank);
          final session = _session ?? const <Question>[];
          if (session.isEmpty) {
            return Center(child: Text(s.t('errorsEmpty'), textAlign: TextAlign.center));
          }
          if (_index >= session.length) return _summary(context, s, session.length);
          final q = session[_index];
          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: (_index + 1) / session.length,
                              minHeight: 8,
                              backgroundColor: AppColors.sand,
                              color: AppColors.amber,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          s.t('questionOf', {'i': '${_index + 1}', 'n': '${session.length}'}),
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Chip(
                      label: Text(s.typeLabel(q.type)),
                      backgroundColor: AppColors.teal.withValues(alpha: 0.1),
                      side: BorderSide.none,
                    ),
                    if (q.passage != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(color: AppColors.sand, borderRadius: BorderRadius.circular(18)),
                        child: Text(s.m(q.passage!), style: const TextStyle(fontSize: 15, height: 1.9)),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Text(s.m(q.prompt), style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, height: 1.5)),
                    const SizedBox(height: 18),
                    for (var i = 0; i < q.options.length; i++)
                      _OptionButton(
                        text: q.options[i],
                        index: i,
                        selected: _selected == i,
                        checked: _checked,
                        correct: q.answer == i,
                        onTap: _checked ? null : () => setState(() => _selected = i),
                      ),
                    if (_checked) ...[
                      const SizedBox(height: 6),
                      _Feedback(correct: _selected == q.answer, correctText: s.t('correctLabel'), wrongText: s.t('wrongLabel')),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.sand.withValues(alpha: 0.8),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.t('explanationLabel'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                            const SizedBox(height: 8),
                            Text(s.m(q.explanation), style: const TextStyle(fontSize: 15, height: 1.9)),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
                child: _checked
                    ? FilledButton(
                        onPressed: _next,
                        child: Text(_index + 1 >= session.length ? s.t('seeResults') : s.t('nextQuestion')),
                      )
                    : FilledButton(
                        onPressed: _selected == null ? null : () => _check(context),
                        child: Text(s.t('checkAnswer')),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _summary(BuildContext context, Strings s, int total) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(Icons.insights_outlined, size: 64, color: AppColors.teal),
          const SizedBox(height: 16),
          Text(
            s.t('correctOf', {'c': '$_correct', 'n': '$total'}),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(s.t('accuracy'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16)),
          const SizedBox(height: 28),
          FilledButton(onPressed: () => context.go('/home'), child: Text(s.t('backToHome'))),
        ],
      ),
    );
  }

  /// The day's free questions are used up: the set does not open, and the way
  /// out is the paywall or the home screen, not a question the student answers
  /// and is then refused at.
  Widget _limit(BuildContext context, Strings s) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(Icons.hourglass_empty, size: 64, color: AppColors.amber),
          const SizedBox(height: 18),
          Text(
            s.t('limitTitle'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          Text(s.t('limitBody'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, height: 1.7)),
          const SizedBox(height: 26),
          FilledButton(onPressed: () => context.push('/paywall'), child: Text(s.t('subscribe'))),
          TextButton(onPressed: () => context.go('/home'), child: Text(s.t('backToHome'))),
        ],
      ),
    );
  }

  Future<void> _confirmExit(BuildContext context, Strings s) async {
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
    if (leave == true && context.mounted) context.go('/home');
  }
}

class _OptionButton extends StatelessWidget {
  const _OptionButton({
    required this.text,
    required this.index,
    required this.selected,
    required this.checked,
    required this.correct,
    required this.onTap,
  });

  final String text;
  final int index;
  final bool selected;
  final bool checked;
  final bool correct;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    Color border = AppColors.teal.withValues(alpha: 0.25);
    Color? fill;
    if (checked && correct) {
      border = AppColors.good;
      fill = AppColors.good.withValues(alpha: 0.12);
    } else if (checked && selected && !correct) {
      border = AppColors.bad;
      fill = AppColors.bad.withValues(alpha: 0.1);
    } else if (selected) {
      border = AppColors.teal;
      fill = AppColors.teal.withValues(alpha: 0.08);
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          decoration: BoxDecoration(
            color: fill,
            border: Border.all(color: border, width: selected || (checked && correct) ? 2 : 1),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: AppColors.sand, borderRadius: BorderRadius.circular(10)),
                child: Text(const ['أ', 'ب', 'ج', 'د'][index], style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 14),
              Expanded(child: Text(s.m(text), style: const TextStyle(fontSize: 17, height: 1.5))),
            ],
          ),
        ),
      ),
    );
  }
}

class _Feedback extends StatelessWidget {
  const _Feedback({required this.correct, required this.correctText, required this.wrongText});
  final bool correct;
  final String correctText;
  final String wrongText;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: (correct ? AppColors.good : AppColors.bad).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(correct ? Icons.check_circle : Icons.cancel, color: correct ? AppColors.good : AppColors.bad),
          const SizedBox(width: 10),
          Text(
            correct ? correctText : wrongText,
            style: TextStyle(fontWeight: FontWeight.w800, color: correct ? AppColors.good : AppColors.bad),
          ),
        ],
      ),
    );
  }
}
