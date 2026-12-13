import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quduratprep/app.dart';
import 'package:quduratprep/core/billing/billing.dart';
import 'package:quduratprep/core/data/bank.dart';
import 'package:quduratprep/core/models/question.dart';
import 'package:quduratprep/core/state/app_state.dart';

/// The free plan's limits, checked where the work happens.
///
/// The limit used to live on the home cards only, which holds exactly as long
/// as the cards are the only way in. These tests drive the screens directly, the
/// way a notification or a link would, and hold three things: the set does not
/// open on a used-up day, a set that starts with one free question left stops at
/// the twentieth, and a build with no store connection never locks anyone out.
class _FakeBilling extends BillingNotifier {
  _FakeBilling(this.initial);

  final BillingState initial;

  @override
  BillingState build() => initial;
}

const _onePlan = Package(
  'qudurat_monthly_pkg',
  PackageType.monthly,
  StoreProduct(BillingConfig.monthly, 'monthly subscription', 'Monthly', 29.99, '29.99 SAR', 'SAR'),
  PresentedOfferingContext('default', null, null),
);

/// A store that is connected and has not sold anything: the only state in which
/// the free limits exist at all.
const _connected = BillingState(configured: true, offerings: [_onePlan]);

String get _today => ProgressNotifier.dayKey(DateTime.now());
String get _yesterday => ProgressNotifier.dayKey(DateTime.now().subtract(const Duration(days: 1)));

const _mock = MockResult(
  at: '2026-12-13',
  track: 'general',
  correct: 60,
  total: 120,
  sectionCorrect: [12, 12, 12, 12, 12],
  secondsUsed: 5400,
);

Future<ProviderContainer> _pump(
  WidgetTester tester, {
  required Progress progress,
  BillingState billing = const BillingState(),
  String path = '/home',
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final bank = await tester.runAsync(Bank.load);
  SharedPreferences.setMockInitialValues({
    'quduratprep_progress_v1': jsonEncode(progress.toJson()),
  });
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(overrides: [
    prefsProvider.overrideWithValue(prefs),
    bankProvider.overrideWith((ref) => bank!),
    billingProvider.overrideWith(() => _FakeBilling(billing)),
  ]);
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const QuduratApp()));
  await tester.pumpAndSettle();
  container.read(routerProvider).go(path);
  await tester.pumpAndSettle();
  return container;
}

const _limitTitle = 'انتهت أسئلة اليوم المجانية';
const _limitBody = 'أجبت عن ٢٠ سؤالاً مجانياً اليوم. الاشتراك يرفع الحد، أو عد غداً.';
const _checkButton = 'تحقق من الإجابة';

Future<void> _answerFirstOption(WidgetTester tester) async {
  await tester.tap(find.text('أ').first);
  await tester.pumpAndSettle();
  await tester.tap(find.text(_checkButton));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a practice set does not open once the day\'s twenty are used', (tester) async {
    await _pump(
      tester,
      progress: Progress(
        onboarded: true,
        disclaimerAccepted: true,
        localeCode: 'ar',
        dayKey: _today,
        answeredToday: 20,
      ),
      billing: _connected,
      path: '/practice',
    );

    expect(find.text(_limitTitle), findsOneWidget);
    expect(find.text(_limitBody), findsOneWidget);
    expect(find.text(_checkButton), findsNothing, reason: 'a refused set must not show a question to answer');
  });

  testWidgets('a set that starts with one free question left stops at the twentieth', (tester) async {
    final container = await _pump(
      tester,
      progress: Progress(
        onboarded: true,
        disclaimerAccepted: true,
        localeCode: 'ar',
        dayKey: _today,
        answeredToday: 19,
      ),
      billing: _connected,
      path: '/practice',
    );

    expect(find.text(_checkButton), findsOneWidget, reason: 'the nineteenth answer left one question free');
    await _answerFirstOption(tester);
    expect(container.read(progressProvider).answeredToday, 20);

    await tester.tap(find.text('السؤال التالي'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('أ').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(_checkButton));
    await tester.pumpAndSettle();

    expect(find.text(_limitBody), findsOneWidget, reason: 'the twentieth answer must meet the limit, not the twenty-first');
    expect(container.read(progressProvider).answeredToday, 20, reason: 'a refused answer is not recorded');
  });

  // This one holds a defect that shipped: the home card compared against the
  // stored day counter, which only rolls over when the next answer is recorded,
  // so a student who finished twenty yesterday was still blocked this morning.
  // Nothing else in the suite would notice if that came back.
  testWidgets('twenty answered yesterday do not block this morning', (tester) async {
    await _pump(
      tester,
      progress: Progress(
        onboarded: true,
        disclaimerAccepted: true,
        localeCode: 'ar',
        dayKey: _yesterday,
        answeredToday: 20,
      ),
      billing: _connected,
      path: '/practice',
    );

    expect(find.text(_limitTitle), findsNothing, reason: 'the daily counter rolls over at midnight');
    expect(find.text(_checkButton), findsOneWidget);
  });

  testWidgets('with no store connection the limit does not exist', (tester) async {
    await _pump(
      tester,
      progress: Progress(
        onboarded: true,
        disclaimerAccepted: true,
        localeCode: 'ar',
        dayKey: _today,
        answeredToday: 999,
      ),
      path: '/practice',
    );

    expect(find.text(_limitTitle), findsNothing, reason: 'a build without keys has nothing to sell and must not lock a student out');
    expect(find.text(_checkButton), findsOneWidget);
  });

  testWidgets('the mock refuses to start once the free mock is used', (tester) async {
    await _pump(
      tester,
      progress: const Progress(
        onboarded: true,
        disclaimerAccepted: true,
        localeCode: 'ar',
      ).copyWith(mocks: const [_mock]),
      billing: _connected,
      path: '/mock',
    );

    expect(find.text('استُخدمت المحاكاة المجانية'), findsOneWidget, reason: 'the start button says why it will not start');
    await tester.tap(find.text('استُخدمت المحاكاة المجانية'));
    await tester.pumpAndSettle();

    expect(find.text('الخطة المجانية تشمل محاكاة كاملة واحدة. الاشتراك يفتح المحاكاة بلا حد.'), findsOneWidget);
    expect(find.text('القسم ١ من ٥'), findsNothing, reason: 'a refused mock never reaches its first section');
  });

  testWidgets('the mock starts normally with no store connection', (tester) async {
    final container = await _pump(
      tester,
      progress: const Progress(
        onboarded: true,
        disclaimerAccepted: true,
        localeCode: 'ar',
      ).copyWith(mocks: const [_mock]),
      path: '/mock',
    );

    await tester.tap(find.text('ابدأ القسم الأول'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('القسم ١ من ٥'), findsOneWidget);

    // Leave the running sitting so its clock stops with the screen.
    container.read(routerProvider).go('/home');
    await tester.pump();
    await tester.pumpAndSettle();
  });

  testWidgets('the home card still refuses, through the same dialog', (tester) async {
    await _pump(
      tester,
      progress: Progress(
        onboarded: true,
        disclaimerAccepted: true,
        localeCode: 'ar',
        dayKey: _today,
        answeredToday: 20,
      ),
      billing: _connected,
    );

    await tester.tap(find.text('ابدأ التدريب'));
    await tester.pumpAndSettle();
    expect(find.text(_limitBody), findsOneWidget);

    await tester.tap(find.text('اشترك'));
    await tester.pumpAndSettle();
    expect(find.text('استعادة المشتريات'), findsOneWidget, reason: 'the dialog leads to the paywall');
  });
}
