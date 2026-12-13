import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/data/bank.dart';
import '../../core/l10n/strings.dart';
import '../../core/models/question.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../practice/practice_page.dart';

class ErrorsPage extends ConsumerWidget {
  const ErrorsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final progress = ref.watch(progressProvider);
    final bankAsync = ref.watch(bankProvider);

    return Scaffold(
      appBar: AppBar(title: Text(s.t('errorsTitle'))),
      body: bankAsync.when(
        loading: () => Center(child: Text(s.t('loading'))),
        error: (e, _) => Center(child: Text('$e')),
        data: (bank) {
          final byId = {for (final q in bank.track(progress.track)) q.id: q};
          final items = progress.wrongIds.map((id) => byId[id]).whereType<Question>().toList();
          if (items.isEmpty) {
            return Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.check_circle_outline, size: 64, color: AppColors.good),
                  const SizedBox(height: 16),
                  Text(s.t('errorsEmpty'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, height: 1.7)),
                ],
              ),
            );
          }
          final byType = <String, int>{};
          for (final q in items) {
            byType[q.type] = (byType[q.type] ?? 0) + 1;
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
            children: [
              Text(s.t('errorsBody'), style: const TextStyle(fontSize: 15, height: 1.6)),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () => context.push('/practice', extra: const PracticeArgs(mode: 'errors')),
                icon: const Icon(Icons.replay),
                label: Text(s.t('reviewErrors')),
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  // Tapping a type drills only those mistakes, so the count
                  // chips are controls rather than decoration.
                  for (final entry in byType.entries)
                    ActionChip(
                      label: Text('${s.typeLabel(entry.key)}${s.t('sep')}${s.d('${entry.value}')}'),
                      backgroundColor: AppColors.sand,
                      side: BorderSide.none,
                      onPressed: () => context.push(
                        '/practice',
                        extra: PracticeArgs(
                          mode: 'errors',
                          ids: [
                            for (final q in items)
                              if (q.type == entry.key) q.id,
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              for (final q in items) _ErrorTile(question: q),
            ],
          );
        },
      ),
    );
  }
}

class _ErrorTile extends ConsumerWidget {
  const _ErrorTile({required this.question});
  final Question question;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        title: Text(
          s.m(question.prompt.replaceAll('\n', ' ')),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, height: 1.5),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(s.typeLabel(question.type), style: const TextStyle(fontSize: 12)),
        ),
        trailing: IconButton(
          tooltip: s.t('done'),
          icon: const Icon(Icons.check, color: AppColors.good),
          onPressed: () => ref.read(progressProvider.notifier).removeFromErrors(question.id),
        ),
        onTap: () => context.push('/practice', extra: PracticeArgs(mode: 'errors', ids: [question.id])),
      ),
    );
  }
}
