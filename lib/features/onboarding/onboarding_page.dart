import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config.dart';
import '../../core/l10n/strings.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';

/// Four steps: what the app is, the real exam shape, the track, the exam date.
class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  final _controller = PageController();
  int _page = 0;
  String _track = 'general';
  DateTime? _examDate;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    final notifier = ref.read(progressProvider.notifier);
    await notifier.setTrack(_track);
    if (_examDate != null) {
      await notifier.setExamDate(ProgressNotifier.dayKey(_examDate!));
    }
    await notifier.setOnboarded();
    if (mounted) context.go('/about');
  }

  void _next() {
    if (_page < 3) {
      _controller.nextPage(duration: const Duration(milliseconds: 260), curve: Curves.easeOut);
    } else {
      _finish();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Row(
                children: [
                  for (var i = 0; i < 4; i++)
                    Expanded(
                      child: Container(
                        height: 5,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(
                          color: i <= _page ? AppColors.amber : AppColors.sand,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _controller,
                onPageChanged: (i) => setState(() => _page = i),
                children: [
                  _Step(
                    icon: Icons.school_outlined,
                    title: s.t('ob1Title'),
                    body: s.t('ob1Body'),
                    footer: Column(
                      children: [
                        _Feature(icon: Icons.menu_book_outlined, text: s.t('featureBank')),
                        _Feature(icon: Icons.timer_outlined, text: s.t('featureMock')),
                        _Feature(icon: Icons.error_outline, text: s.t('featureErrors')),
                      ],
                    ),
                  ),
                  _Step(
                    icon: Icons.timer_outlined,
                    title: s.t('ob2Title'),
                    body: s.t('ob2Body'),
                    footer: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: AppColors.amber.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        s.t('examFormat'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                      ),
                    ),
                  ),
                  _trackStep(s),
                  _dateStep(s),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                children: [
                  FilledButton(
                    onPressed: _next,
                    child: Text(_page == 3 ? s.t('startNow') : s.t('next')),
                  ),
                  if (_page == 3)
                    TextButton(
                      onPressed: _finish,
                      child: Text(s.t('skip')),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _trackStep(Strings s) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(s.t('ob3Title'), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
            const SizedBox(height: 18),
            _TrackCard(
              title: s.t('trackGeneral'),
              subtitle: s.t('trackGeneralSub'),
              selected: _track == 'general',
              onTap: () => setState(() => _track = 'general'),
            ),
            const SizedBox(height: 12),
            _TrackCard(
              title: s.t('trackGraduates'),
              subtitle: s.t('trackGraduatesSub'),
              selected: _track == 'graduates',
              onTap: () => setState(() => _track = 'graduates'),
            ),
          ],
        ),
      );

  Widget _dateStep(Strings s) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(s.t('ob4Title'), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            Text(s.t('examDateBody'), style: const TextStyle(fontSize: 16, height: 1.6)),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: () async {
                final now = DateTime.now();
                final picked = await showDatePicker(
                  context: context,
                  initialDate: now.add(const Duration(days: 30)),
                  firstDate: now,
                  lastDate: now.add(const Duration(days: 365 * 3)),
                );
                if (picked != null) setState(() => _examDate = picked);
              },
              icon: const Icon(Icons.event_outlined),
              label: Text(_examDate == null
                  ? s.t('examDateNone')
                  : s.d('${_examDate!.year}-${_examDate!.month.toString().padLeft(2, '0')}-${_examDate!.day.toString().padLeft(2, '0')}')),
            ),
            const Spacer(),
            Text(
              s.t('examFormat'),
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.tealSoft.withValues(alpha: 0.8), fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
          ],
        ),
      );
}

class _Step extends StatelessWidget {
  const _Step({required this.icon, required this.title, required this.body, this.footer});
  final IconData icon;
  final String title;
  final String body;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 40, 24, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              color: AppColors.teal.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(26),
            ),
            child: Icon(icon, size: 44, color: AppColors.teal),
          ),
          const SizedBox(height: 28),
          Text(title, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, height: 1.25)),
          const SizedBox(height: 16),
          Text(body, style: const TextStyle(fontSize: 17, height: 1.7)),
          const SizedBox(height: 24),
          ?footer,
          const Spacer(),
          Text(
            AppConfig.appNameAr,
            style: TextStyle(color: AppColors.tealSoft.withValues(alpha: 0.7), fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _Feature extends StatelessWidget {
  const _Feature({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            Icon(icon, size: 22, color: AppColors.teal),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: const TextStyle(fontSize: 15, height: 1.5))),
          ],
        ),
      );
}

class _TrackCard extends StatelessWidget {
  const _TrackCard({required this.title, required this.subtitle, required this.selected, required this.onTap});
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: selected ? AppColors.teal.withValues(alpha: 0.1) : Colors.transparent,
          border: Border.all(
            color: selected ? AppColors.teal : AppColors.teal.withValues(alpha: 0.25),
            width: selected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          children: [
            Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off, color: AppColors.teal),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text(subtitle, style: const TextStyle(fontSize: 14, height: 1.5)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
