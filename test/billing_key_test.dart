import 'package:flutter_test/flutter_test.dart';
import 'package:quduratprep/core/billing/billing.dart';

/// The paywall is dead without a RevenueCat key in the build: the SDK never
/// configures, no offering loads, and the screen falls back to its free-plan
/// variant with no price on it. These are this app's own public keys, read
/// from the RevenueCat project (Quduratprep) on 2026-12-17. A public SDK key
/// can only read this app's offerings, so shipping it is what it is for.
void main() {
  test('the build carries this app\'s RevenueCat public keys', () {
    expect(BillingConfig.androidKey, 'goog_ovubBXHeMeBfIoVLDQxRdYxSHWL');
    expect(BillingConfig.iosKey, 'appl_FdwGmeQKyahQqBBOwohwfDCaqtL');
  });

  test('the plan ids are the ones RevenueCat and the stores carry', () {
    expect(BillingConfig.monthly, 'qudurat_monthly');
    expect(BillingConfig.yearly, 'qudurat_yearly');
    expect(BillingConfig.entitlement, 'pro');
  });
}
