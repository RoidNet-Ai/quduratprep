import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/billing/billing.dart';
import '../../core/config/app_config.dart';
import '../../core/l10n/strings.dart';
import '../../core/state/app_state.dart';

/// The free plan's two limits, and the one dialog that states them.
///
/// The limit is checked where the work happens, not only on the home card that
/// opens it. A card is one entrance to a route; a notification or a deep link
/// is another, and a gate that leans on its only entrance stops being a gate
/// the moment a second one appears.
///
/// Everything here is inert when billing is off, because a build without store
/// keys has no store to sell from and must never lock a student out.
class FreeLimits {
  FreeLimits._();

  /// Today's free questions are used up. The count comes from the notifier,
  /// which rolls it over at midnight; the stored field does not, and reading it
  /// left a student who finished twenty yesterday still blocked this morning.
  static bool practiceUsed(WidgetRef ref) =>
      ref.read(billingProvider).gating &&
      ref.read(progressProvider.notifier).answeredToday >= AppConfig.freeQuestionsPerDay;

  /// The one free mock is used.
  static bool mockUsed(WidgetRef ref) =>
      ref.read(billingProvider).gating &&
      ref.read(progressProvider).mocks.length >= AppConfig.freeMockExams;

  static Future<void> showQuestionsUsed(BuildContext context) =>
      _show(context, context.s.t('limitTitle'), context.s.t('limitBody'));

  static Future<void> showMockUsed(BuildContext context) =>
      _show(context, context.s.t('mockLimitTitle'), context.s.t('mockLimitBody'));

  /// Not now, or the paywall. One dialog for the home card and for the screen
  /// behind it, so the two cannot drift apart.
  static Future<void> _show(BuildContext context, String title, String body) async {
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
