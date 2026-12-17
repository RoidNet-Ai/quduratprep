import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import '../../core/billing/billing.dart';
import '../../core/l10n/strings.dart';
import '../../core/theme/app_theme.dart';

/// The subscription screen at the end of the intro. Prices always come from
/// the store, never typed here; without a store connection it shows the free
/// plan and lets the student continue. The primary action is pinned to the
/// bottom so it is always in the same place.
class PaywallPage extends ConsumerStatefulWidget {
  const PaywallPage({super.key});

  @override
  ConsumerState<PaywallPage> createState() => _PaywallPageState();
}

class _PaywallPageState extends ConsumerState<PaywallPage> {
  int _selected = 0;

  /// True for a product id whatever the store calls it: Google Play uses the
  /// bare id (plus the base plan after a colon for a subscription) and the App
  /// Store puts the bundle prefix in front.
  static bool _is(Package package, String productId) {
    final id = package.storeProduct.identifier;
    return id == productId ||
        id.startsWith('$productId:') ||
        id.endsWith('.$productId');
  }

  Package? _package(BillingState billing, int index) {
    final list = billing.offerings;
    if (list.isEmpty) return null;
    final monthly = list.where((p) => _is(p, BillingConfig.monthly)).toList();
    final yearly = list.where((p) => _is(p, BillingConfig.yearly)).toList();
    final ordered = [...monthly, ...yearly];
    if (ordered.isEmpty) return list.first;
    return index < ordered.length ? ordered[index] : ordered.first;
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final billing = ref.watch(billingProvider);
    final monthly = _package(billing, 0);
    final yearly = _package(billing, 1);
    final hasPlans = monthly != null;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        actions: [
          TextButton(onPressed: () => context.go('/home'), child: Text(s.t('notNow'))),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 4, 22, 8),
                children: [
                  const Icon(Icons.workspace_premium_outlined, size: 56, color: AppColors.amber),
                  const SizedBox(height: 14),
                  Text(s.t('paywallTitle'), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 12),
                  Text(s.t('paywallBody'), style: const TextStyle(fontSize: 16, height: 1.7)),
                  const SizedBox(height: 22),
                  if (hasPlans) ...[
                    _PlanCard(
                      title: s.t('monthlyLabel'),
                      price: monthly.storeProduct.priceString,
                      selected: _selected == 0,
                      onTap: () => setState(() => _selected = 0),
                    ),
                    const SizedBox(height: 12),
                    _PlanCard(
                      title: s.t('yearlyLabel'),
                      price: yearly?.storeProduct.priceString ?? monthly.storeProduct.priceString,
                      badge: s.t('bestValue'),
                      selected: _selected == 1,
                      onTap: () => setState(() => _selected = 1),
                    ),
                  ] else
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(color: AppColors.sand, borderRadius: BorderRadius.circular(18)),
                      child: Text(s.t('freeNote'), style: const TextStyle(fontSize: 16, height: 1.6)),
                    ),
                  const SizedBox(height: 16),
                  Text(
                    s.t('examFormat'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.tealSoft.withValues(alpha: 0.8), fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 16),
              child: hasPlans
                  ? Column(
                      children: [
                        FilledButton(
                          onPressed: billing.loading
                              ? null
                              : () async {
                                  final pkg = _package(billing, _selected);
                                  if (pkg == null) return;
                                  final ok = await ref.read(billingProvider.notifier).buy(pkg);
                                  if (ok && context.mounted) context.go('/home');
                                },
                          child: Text(s.t('subscribe')),
                        ),
                        TextButton(
                          onPressed: () => ref.read(billingProvider.notifier).restore(),
                          child: Text(s.t('restore')),
                        ),
                      ],
                    )
                  : FilledButton(
                      onPressed: () => context.go('/home'),
                      child: Text(s.t('continueLabel')),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.title,
    required this.price,
    required this.selected,
    required this.onTap,
    this.badge,
  });

  final String title;
  final String price;
  final bool selected;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: selected ? AppColors.teal.withValues(alpha: 0.1) : Colors.transparent,
          border: Border.all(color: selected ? AppColors.teal : AppColors.teal.withValues(alpha: 0.25), width: selected ? 2 : 1),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off, color: AppColors.teal),
            const SizedBox(width: 14),
            Expanded(child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
            if (badge != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                margin: const EdgeInsets.only(left: 8),
                decoration: BoxDecoration(color: AppColors.amber, borderRadius: BorderRadius.circular(10)),
                child: Text(badge!, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
              ),
            const SizedBox(width: 8),
            Text(price, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }
}
