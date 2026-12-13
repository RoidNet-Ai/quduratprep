import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/billing/billing.dart';
import '../../core/config/app_config.dart';
import '../../core/data/bank.dart';
import '../../core/data/session.dart';
import '../../core/l10n/strings.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../practice/practice_page.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  int _daysLeft(String date) {
    if (date.isEmpty) return -1;
    final parts = date.split('-');
    if (parts.length != 3) return -1;
    final d = DateTime(int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2]));
    return d.difference(DateTime.now()).inDays;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final progress = ref.watch(progressProvider);
    final billing = ref.watch(billingProvider);
    final bankAsync = ref.watch(bankProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('appName'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
      ),
      body: bankAsync.when(
        loading: () => Center(child: Text(s.t('loading'))),
        error: (e, _) => Center(child: Text('$e')),
        data: (bank) {
          final builder = SessionBuilder(bank, progress);
          final weak = builder.weakestTypes();
          final days = _daysLeft(progress.examDate);
          final freePracticeUsed = billing.gating && progress.answeredToday >= AppConfig.freeQuestionsPerDay;
          final freeMockUsed = billing.gating && progress.mocks.length >= AppConfig.freeMockExams;

          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
            children: [
              if (days >= 0)
                Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                  decoration: BoxDecoration(
                    color: AppColors.amber.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.event_available_outlined, color: AppColors.ink),
                      const SizedBox(width: 12),
                      Text(
                        s.t('daysLeft', {'n': '${days < 0 ? 0 : days}'}),
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                      ),
                    ],
                  ),
                ),
              _ActionCard(
                icon: Icons.edit_note,
                title: s.t('practiceTitle'),
                body: s.t('practiceBody'),
                footer: '${s.d('20')} ${s.t('questionsLabel')}${s.t('sep')}${s.d('10')} ${s.t('minutesLabel')}',
                action: s.t('startPractice'),
                onTap: () async {
                  if (freePracticeUsed) {
                    await _showLimit(context, ref, s.t('limitTitle'), s.t('limitBody'));
                    return;
                  }
                  if (context.mounted) context.push('/practice', extra: const PracticeArgs());
                },
              ),
              const SizedBox(height: 14),
              _ActionCard(
                icon: Icons.timer_outlined,
                title: s.t('mockTitle'),
                body: s.t('mockBody'),
                footer: s.t('examFormat'),
                action: freeMockUsed ? s.t('mockLocked') : s.t('startMock'),
                onTap: () async {
                  if (freeMockUsed) {
                    await _showLimit(context, ref, s.t('mockLimitTitle'), s.t('mockLimitBody'));
                    return;
                  }
                  if (context.mounted) context.push('/mock');
                },
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  _StatCard(label: s.t('accuracy'), value: '${progress.accuracy}%'),
                  const SizedBox(width: 10),
                  _StatCard(label: s.t('answered'), value: '${progress.answeredTotal}'),
                  const SizedBox(width: 10),
                  _StatCard(label: s.t('mocksDone'), value: '${progress.mocks.length}'),
                ],
              ),
              const SizedBox(height: 18),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.t('weakestTypes'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 10),
                      if (weak.isEmpty)
                        Text(s.t('noData'), style: const TextStyle(height: 1.6))
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            // A chip reads as a control, so it acts like one:
                            // it opens a practice set of that type.
                            for (final type in weak)
                              ActionChip(
                                label: Text(s.typeLabel(type)),
                                backgroundColor: AppColors.teal.withValues(alpha: 0.1),
                                side: BorderSide.none,
                                onPressed: () => context.push('/practice', extra: PracticeArgs(mode: 'type', type: type)),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '${s.d('${bank.track(progress.track).length}')} ${s.t('questionsLabel')}${s.t('sep')}${progress.track == 'graduates' ? s.t('trackGraduates') : s.t('trackGeneral')}',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.tealSoft.withValues(alpha: 0.8), fontWeight: FontWeight.w700),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showLimit(BuildContext context, WidgetRef ref, String title, String body) async {
    final s = context.s;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(s.t('notNow'))),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              context.push('/paywall');
            },
            child: Text(s.t('subscribe')),
          ),
        ],
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.icon,
    required this.title,
    required this.body,
    required this.footer,
    required this.action,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String body;
  final String footer;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: AppColors.teal.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(icon, color: AppColors.teal, size: 28),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(title, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(body, style: const TextStyle(fontSize: 15, height: 1.6)),
            const SizedBox(height: 10),
            Text(footer, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.tealSoft.withValues(alpha: 0.9))),
            const SizedBox(height: 14),
            FilledButton(onPressed: onTap, child: Text(action)),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final shown = context.s.d(value);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        decoration: BoxDecoration(
          color: AppColors.sand.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          children: [
            Text(shown, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}
