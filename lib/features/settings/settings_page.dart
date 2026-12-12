import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/billing/billing.dart';
import '../../core/config/app_config.dart';
import '../../core/l10n/strings.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final progress = ref.watch(progressProvider);
    final billing = ref.watch(billingProvider);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('settingsTitle'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
        children: [
          _Section(title: s.t('language')),
          SegmentedButton<String>(
            segments: [
              ButtonSegment(value: 'ar', label: Text(s.t('arabicLang'))),
              ButtonSegment(value: 'en', label: Text(s.t('englishLang'))),
            ],
            selected: {progress.localeCode == 'system' ? (s.code) : progress.localeCode},
            onSelectionChanged: (v) => ref.read(progressProvider.notifier).setLocale(v.first),
          ),
          const SizedBox(height: 18),
          _Section(title: s.t('trackLabel')),
          SegmentedButton<String>(
            segments: [
              ButtonSegment(value: 'general', label: Text(s.t('trackGeneral'))),
              ButtonSegment(value: 'graduates', label: Text(s.t('trackGraduates'))),
            ],
            selected: {progress.track},
            onSelectionChanged: (v) => ref.read(progressProvider.notifier).setTrack(v.first),
          ),
          const SizedBox(height: 18),
          _Section(title: s.t('theme')),
          SegmentedButton<String>(
            segments: [
              ButtonSegment(value: 'system', label: Text(s.t('themeSystem'))),
              ButtonSegment(value: 'light', label: Text(s.t('themeLight'))),
              ButtonSegment(value: 'dark', label: Text(s.t('themeDark'))),
            ],
            selected: {progress.themeCode},
            onSelectionChanged: (v) => ref.read(progressProvider.notifier).setTheme(v.first),
          ),
          const SizedBox(height: 22),
          if (billing.configured && !billing.pro)
            Card(
              child: ListTile(
                leading: const Icon(Icons.workspace_premium_outlined, color: AppColors.amber),
                title: Text(s.t('paywallTitle'), style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text(s.t('freeNote')),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/paywall'),
              ),
            ),
          _Tile(
            icon: Icons.info_outline,
            title: s.t('disclaimerLink'),
            onTap: () => context.push('/about'),
          ),
          _Tile(
            icon: Icons.shield_outlined,
            title: s.t('privacy'),
            onTap: () => launchUrl(Uri.parse(AppConfig.privacyPolicyUrl), mode: LaunchMode.externalApplication),
          ),
          _Tile(
            icon: Icons.description_outlined,
            title: s.t('terms'),
            onTap: () => launchUrl(Uri.parse(AppConfig.termsOfUseUrl), mode: LaunchMode.externalApplication),
          ),
          _Tile(
            icon: Icons.apps_outlined,
            title: s.t('ourApps'),
            onTap: () => launchUrl(Uri.parse(AppConfig.ourAppsUrl), mode: LaunchMode.externalApplication),
          ),
          _Tile(
            icon: Icons.mail_outline,
            title: s.t('support'),
            onTap: () => launchUrl(Uri.parse('mailto:${AppConfig.supportEmail}')),
          ),
          _Tile(
            icon: Icons.share_outlined,
            title: s.t('share'),
            onTap: () => SharePlus.instance.share(ShareParams(text: AppConfig.playStoreUrl)),
          ),
          _Tile(
            icon: Icons.star_outline,
            title: s.t('rate'),
            onTap: () async {
              final r = InAppReview.instance;
              if (await r.isAvailable()) await r.requestReview();
            },
          ),
          _Tile(
            icon: Icons.restart_alt,
            title: s.t('resetProgress'),
            onTap: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: Text(s.t('resetProgress')),
                  content: Text(s.t('resetBody')),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.t('cancel'))),
                    FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(s.t('resetProgress'))),
                  ],
                ),
              );
              if (ok == true) {
                await ref.read(progressProvider.notifier).resetAll();
                if (context.mounted) context.go('/onboarding');
              }
            },
          ),
          const SizedBox(height: 16),
          FutureBuilder<PackageInfo>(
            future: PackageInfo.fromPlatform(),
            builder: (context, snap) => Text(
              '${s.t('version')} ${s.d(snap.data?.version ?? '1.0.0')}',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.tealSoft.withValues(alpha: 0.8)),
            ),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 14, 4, 10),
        child: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
      );
}

class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.title, required this.onTap});
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 6),
        leading: Icon(icon, color: AppColors.teal),
        title: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        trailing: const Icon(Icons.chevron_right, size: 20),
        onTap: onTap,
      );
}
