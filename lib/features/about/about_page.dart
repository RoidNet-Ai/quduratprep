import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config.dart';
import '../../core/l10n/strings.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';

/// The independence note. Shown once before the app is used, and reachable
/// later from settings.
class AboutPage extends ConsumerWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final accepted = ref.watch(progressProvider).disclaimerAccepted;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('disclaimerTitle'))),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.verified_outlined, size: 56, color: AppColors.teal),
              const SizedBox(height: 18),
              Text(s.t('disclaimerTitle'), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
              const SizedBox(height: 14),
              Text(s.t('disclaimerBody'), style: const TextStyle(fontSize: 17, height: 1.8)),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.sand,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(
                  AppConfig.appNameAr,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
                ),
              ),
              const Spacer(),
              if (!accepted)
                FilledButton(
                  onPressed: () async {
                    await ref.read(progressProvider.notifier).acceptDisclaimer();
                    if (context.mounted) context.go('/paywall');
                  },
                  child: Text(s.t('accept')),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
