import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'core/billing/billing.dart';
import 'core/l10n/strings.dart';
import 'core/state/app_state.dart';
import 'core/theme/app_theme.dart';
import 'features/about/about_page.dart';
import 'features/errors/errors_page.dart';
import 'features/home/home_page.dart';
import 'features/mock/mock_page.dart';
import 'features/onboarding/onboarding_page.dart';
import 'features/paywall/paywall_page.dart';
import 'features/practice/practice_page.dart';
import 'features/settings/settings_page.dart';

GoRouter _buildRouter() => GoRouter(
  initialLocation: '/home',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => _Shell(shell: shell),
      branches: [
        StatefulShellBranch(routes: [
          GoRoute(path: '/home', builder: (_, _) => const HomePage()),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/errors', builder: (_, _) => const ErrorsPage()),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/settings', builder: (_, _) => const SettingsPage()),
        ]),
      ],
    ),
    GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingPage()),
    GoRoute(path: '/about', builder: (_, _) => const AboutPage()),
    GoRoute(path: '/paywall', builder: (_, _) => const PaywallPage()),
    GoRoute(
      path: '/practice',
      builder: (_, state) => PracticePage(args: state.extra as PracticeArgs? ?? const PracticeArgs()),
    ),
    GoRoute(
      path: '/mock',
      builder: (_, state) => MockPage(args: state.extra as MockArgs? ?? const MockArgs()),
    ),
  ],
);

final routerProvider = Provider<GoRouter>((ref) => _buildRouter());

class QuduratApp extends ConsumerWidget {
  const QuduratApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(progressProvider);
    final router = ref.watch(routerProvider);
    ref.watch(billingProvider); // starts billing; the free limits follow it
    final systemLang = WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    final lang = progress.localeCode == 'system' ? systemLang : progress.localeCode;
    final arabic = lang == 'ar';
    final mode = switch (progress.themeCode) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    return MaterialApp.router(
      routerConfig: router,
      onGenerateTitle: (ctx) => ctx.tr('appName'),
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(Brightness.light, arabic: arabic),
      darkTheme: AppTheme.build(Brightness.dark, arabic: arabic),
      themeMode: mode,
      locale: progress.localeCode == 'system' ? null : Locale(progress.localeCode),
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => _FirstRunGate(child: child!),
    );
  }
}

/// Sends a first-time student through the intro once, then to the note.
class _FirstRunGate extends ConsumerWidget {
  const _FirstRunGate({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(progressProvider);
    final router = ref.watch(routerProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final loc = router.routeInformationProvider.value.uri.path;
      if (!progress.onboarded) {
        if (loc != '/onboarding' && loc != '/about') router.go('/onboarding');
      } else if (!progress.disclaimerAccepted) {
        if (loc != '/about') router.go('/about');
      }
    });
    return child;
  }
}

class _Shell extends StatefulWidget {
  const _Shell({required this.shell});
  final StatefulNavigationShell shell;

  @override
  State<_Shell> createState() => _ShellState();
}

class _ShellState extends State<_Shell> {
  DateTime? _lastBack;
  StatefulNavigationShell get shell => widget.shell;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (shell.currentIndex != 0) {
          shell.goBranch(0);
          return;
        }
        final now = DateTime.now();
        if (_lastBack != null && now.difference(_lastBack!) < const Duration(seconds: 2)) {
          SystemNavigator.pop();
          return;
        }
        _lastBack = now;
      },
      child: Scaffold(
        body: shell,
        bottomNavigationBar: NavigationBar(
          selectedIndex: shell.currentIndex,
          onDestinationSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.today_outlined),
              selectedIcon: const Icon(Icons.today),
              label: context.tr('tabHome'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.error_outline),
              selectedIcon: const Icon(Icons.error),
              label: context.tr('tabErrors'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.settings_outlined),
              selectedIcon: const Icon(Icons.settings),
              label: context.tr('tabSettings'),
            ),
          ],
        ),
      ),
    );
  }
}
