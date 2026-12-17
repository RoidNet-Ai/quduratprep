import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quduratprep/app.dart';
import 'package:quduratprep/core/billing/billing.dart';
import 'package:quduratprep/core/data/bank.dart';
import 'package:quduratprep/core/state/app_state.dart';

/// The paywall is the one screen in the app that has never rendered with a
/// price on it, because no store key exists yet: without a key billing stays
/// off, nothing is gated and the screen shows its free-plan variant. These
/// tests build the billing state by hand, so the screen's own logic is provable
/// without a key, a product or a network call.
///
/// What they cannot prove, and only the real key can: that qudurat_monthly and
/// qudurat_yearly exist in Play and in RevenueCat, that the current offering
/// carries them, and that the pro entitlement arrives attached to a purchase.
class _FakeBilling extends BillingNotifier {
  _FakeBilling(this.initial, {this.buySucceeds = true});

  final BillingState initial;
  final bool buySucceeds;
  final List<String> bought = [];
  int restores = 0;

  @override
  BillingState build() => initial;

  @override
  Future<bool> buy(Package package) async {
    bought.add(package.storeProduct.identifier);
    if (!buySucceeds) {
      state = state.copyWith(error: 'declined');
      return false;
    }
    state = state.copyWith(pro: true);
    return true;
  }

  @override
  Future<bool> restore() async {
    restores++;
    return true;
  }
}

// Two plans whose prices cannot be mistaken for each other, so a card that
// shows its neighbour's price fails instead of reading as plausible.
const _monthly = Package(
  'qudurat_monthly_pkg',
  PackageType.monthly,
  StoreProduct(BillingConfig.monthly, 'monthly subscription', 'Monthly', 29.99, '29.99 SAR', 'SAR'),
  PresentedOfferingContext('default', null, null),
);
const _yearly = Package(
  'qudurat_yearly_pkg',
  PackageType.annual,
  StoreProduct(BillingConfig.yearly, 'yearly subscription', 'Yearly', 199.99, '199.99 SAR', 'SAR'),
  PresentedOfferingContext('default', null, null),
);

const _monthlyIos = Package(
  'qudurat_monthly_pkg',
  PackageType.monthly,
  StoreProduct(
    'com.roidnet.quduratprep.qudurat_monthly',
    'monthly subscription',
    'Monthly',
    29.99,
    '29.99 SAR',
    'SAR',
  ),
  PresentedOfferingContext('default', null, null),
);
const _yearlyIos = Package(
  'qudurat_yearly_pkg',
  PackageType.annual,
  StoreProduct(
    'com.roidnet.quduratprep.qudurat_yearly',
    'yearly subscription',
    'Yearly',
    199.99,
    '199.99 SAR',
    'SAR',
  ),
  PresentedOfferingContext('default', null, null),
);

Future<_FakeBilling> _pump(
  WidgetTester tester,
  BillingState billing, {
  bool buySucceeds = true,
  String path = '/paywall',
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final bank = await tester.runAsync(Bank.load);
  SharedPreferences.setMockInitialValues({
    'quduratprep_progress_v1': jsonEncode(const Progress(
      onboarded: true,
      disclaimerAccepted: true,
      localeCode: 'ar',
    ).toJson()),
  });
  final prefs = await SharedPreferences.getInstance();
  final fake = _FakeBilling(billing, buySucceeds: buySucceeds);
  final container = ProviderContainer(overrides: [
    prefsProvider.overrideWithValue(prefs),
    bankProvider.overrideWith((ref) => bank!),
    billingProvider.overrideWith(() => fake),
  ]);
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const QuduratApp()));
  await tester.pumpAndSettle();
  container.read(routerProvider).go(path);
  await tester.pumpAndSettle();
  return fake;
}

Finder _cardHolding(String text) =>
    find.ancestor(of: find.text(text), matching: find.byType(InkWell)).first;

void main() {
  testWidgets('the App Store product ids land on the right plan', (
    tester,
  ) async {
    // On iOS the store id carries the bundle prefix, so a paywall that only
    // compares bare ids would show the monthly price on both cards.
    await _pump(
      tester,
      const BillingState(
        configured: true,
        offerings: [_monthlyIos, _yearlyIos],
      ),
    );

    expect(find.text('29.99 SAR'), findsOneWidget);
    expect(find.text('199.99 SAR'), findsOneWidget);
  });

  testWidgets('each plan card carries its own store price', (tester) async {
    await _pump(tester, const BillingState(configured: true, offerings: [_monthly, _yearly]));

    expect(find.text('شهري'), findsOneWidget);
    expect(find.text('سنوي'), findsOneWidget);
    expect(find.text('29.99 SAR'), findsOneWidget);
    expect(find.text('199.99 SAR'), findsOneWidget);

    // The pairing, not just the presence: the monthly price belongs to the
    // monthly card, the yearly price and the badge to the yearly one.
    final monthlyCard = _cardHolding('29.99 SAR');
    expect(find.descendant(of: monthlyCard, matching: find.text('شهري')), findsOneWidget);
    expect(find.descendant(of: monthlyCard, matching: find.text('سنوي')), findsNothing);
    expect(find.descendant(of: monthlyCard, matching: find.text('الأفضل قيمة')), findsNothing);

    final yearlyCard = _cardHolding('199.99 SAR');
    expect(find.descendant(of: yearlyCard, matching: find.text('سنوي')), findsOneWidget);
    expect(find.descendant(of: yearlyCard, matching: find.text('شهري')), findsNothing);
    expect(find.descendant(of: yearlyCard, matching: find.text('الأفضل قيمة')), findsOneWidget);

    // A badge on both cards would read as no badge at all.
    expect(find.text('الأفضل قيمة'), findsOneWidget);
  });

  testWidgets('subscribing buys the plan the student picked, then lands on home', (tester) async {
    final fake = await _pump(tester, const BillingState(configured: true, offerings: [_monthly, _yearly]));

    await tester.tap(find.text('سنوي'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('اشترك'));
    await tester.pumpAndSettle();

    expect(fake.bought, [BillingConfig.yearly], reason: 'the yearly plan was the one selected');
    expect(find.text('أضعف الأنواع'), findsOneWidget, reason: 'a completed purchase goes on to the app');
  });

  testWidgets('a purchase that does not go through leaves the student on the paywall', (tester) async {
    final fake = await _pump(
      tester,
      const BillingState(configured: true, offerings: [_monthly, _yearly]),
      buySucceeds: false,
    );

    await tester.tap(find.text('اشترك'));
    await tester.pumpAndSettle();

    expect(fake.bought, [BillingConfig.monthly], reason: 'the monthly plan is the default selection');
    expect(find.text('اشترك'), findsOneWidget, reason: 'a refused purchase must not pretend to have worked');
    expect(find.text('أضعف الأنواع'), findsNothing);
  });

  testWidgets('restore asks the store and buys nothing', (tester) async {
    final fake = await _pump(tester, const BillingState(configured: true, offerings: [_monthly, _yearly]));

    await tester.tap(find.text('استعادة المشتريات'));
    await tester.pumpAndSettle();

    expect(fake.restores, 1);
    expect(fake.bought, isEmpty, reason: 'restoring a purchase must never charge for a new one');
    expect(find.text('اشترك'), findsOneWidget);
  });

  testWidgets('a connected store with no offering offers the free plan, not a blank price', (tester) async {
    await _pump(tester, const BillingState(configured: true));

    expect(find.text('شهري'), findsNothing);
    expect(find.text('سنوي'), findsNothing);
    expect(
      find.text('يمكنك أن تبقى في الخطة المجانية: ٢٠ سؤالاً يومياً ومحاكاة واحدة.'),
      findsOneWidget,
    );

    await tester.tap(find.text('متابعة'));
    await tester.pumpAndSettle();
    expect(find.text('أضعف الأنواع'), findsOneWidget);
  });

  testWidgets('settings offers the subscription only while the free plan is active', (tester) async {
    await _pump(
      tester,
      const BillingState(configured: true, offerings: [_monthly, _yearly]),
      path: '/settings',
    );

    expect(find.text('تابع بلا حدود'), findsOneWidget);
    await tester.tap(find.text('تابع بلا حدود'));
    await tester.pumpAndSettle();
    expect(find.text('اشترك'), findsOneWidget, reason: 'the settings tile opens the paywall');
  });

  testWidgets('settings drops the subscription once the entitlement is active', (tester) async {
    await _pump(
      tester,
      const BillingState(configured: true, pro: true, offerings: [_monthly, _yearly]),
      path: '/settings',
    );

    expect(find.text('تابع بلا حدود'), findsNothing);
  });
}
