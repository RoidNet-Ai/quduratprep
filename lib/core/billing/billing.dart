import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

/// RevenueCat public SDK keys. A public key is made to ship inside the app:
/// it can only read this project's offerings, never the account, so the app's
/// own key is built in and `--dart-define` still overrides it for a test-store
/// build. Without a key for the platform billing stays off, nothing is gated
/// and no paywall is shown, so a build with no key never locks a student out.
class BillingConfig {
  BillingConfig._();

  static const String _androidDefine = String.fromEnvironment('RC_ANDROID_KEY');
  static const String _iosDefine = String.fromEnvironment('RC_IOS_KEY');
  static const String _androidBuiltIn = 'goog_ovubBXHeMeBfIoVLDQxRdYxSHWL';
  static const String _iosBuiltIn = 'appl_FdwGmeQKyahQqBBOwohwfDCaqtL';

  /// An empty `--dart-define` (a workflow passing an unset secret) must not
  /// blank the key: it falls back to the built-in one.
  static const String androidKey =
      _androidDefine == '' ? _androidBuiltIn : _androidDefine;
  static const String iosKey = _iosDefine == '' ? _iosBuiltIn : _iosDefine;
  static const String entitlement = 'pro';

  /// Product ids (Play, App Store and RevenueCat must match).
  static const String monthly = 'qudurat_monthly';
  static const String yearly = 'qudurat_yearly';

  static String get apiKey {
    if (kIsWeb) return '';
    return defaultTargetPlatform == TargetPlatform.iOS ? iosKey : androidKey;
  }
}

class BillingState {
  const BillingState({
    this.configured = false,
    this.pro = false,
    this.offerings = const [],
    this.loading = false,
    this.error,
  });

  final bool configured;
  final bool pro;
  final List<Package> offerings;
  final bool loading;
  final String? error;

  bool get gating => configured && !pro;

  BillingState copyWith({
    bool? configured,
    bool? pro,
    List<Package>? offerings,
    bool? loading,
    String? error,
  }) =>
      BillingState(
        configured: configured ?? this.configured,
        pro: pro ?? this.pro,
        offerings: offerings ?? this.offerings,
        loading: loading ?? this.loading,
        error: error ?? this.error,
      );
}

class BillingNotifier extends Notifier<BillingState> {
  @override
  BillingState build() {
    Future.microtask(_init);
    return const BillingState();
  }

  Future<void> _init() async {
    final key = BillingConfig.apiKey;
    if (key.isEmpty) return; // no key: billing off, nothing gated
    try {
      await Purchases.setLogLevel(LogLevel.error);
      await Purchases.configure(PurchasesConfiguration(key));
      final info = await Purchases.getCustomerInfo();
      final offerings = await Purchases.getOfferings();
      state = state.copyWith(
        configured: true,
        pro: info.entitlements.active.containsKey(BillingConfig.entitlement),
        offerings: offerings.current?.availablePackages ?? const [],
      );
    } catch (e) {
      state = state.copyWith(configured: false, error: '$e');
    }
  }

  Future<bool> buy(Package package) async {
    try {
      state = state.copyWith(loading: true);
      final result = await Purchases.purchase(PurchaseParams.package(package));
      final pro = result.customerInfo.entitlements.active.containsKey(BillingConfig.entitlement);
      state = state.copyWith(loading: false, pro: pro);
      return pro;
    } catch (e) {
      state = state.copyWith(loading: false, error: '$e');
      return false;
    }
  }

  Future<bool> restore() async {
    try {
      state = state.copyWith(loading: true);
      final info = await Purchases.restorePurchases();
      final pro = info.entitlements.active.containsKey(BillingConfig.entitlement);
      state = state.copyWith(loading: false, pro: pro);
      return pro;
    } catch (e) {
      state = state.copyWith(loading: false, error: '$e');
      return false;
    }
  }
}

final billingProvider = NotifierProvider<BillingNotifier, BillingState>(BillingNotifier.new);
