import 'package:aykitap/core/localization/strings/payment_strings.dart';
import 'package:aykitap/core/services/revenue_cat_client.dart';
import 'package:aykitap/core/services/revenue_cat_service.dart';
import 'package:aykitap/modules/payment/store_subscription_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:purchases_ui_flutter/purchases_ui_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_dio_adapter.dart';

const _context = PresentedOfferingContext('default', null, null);
const _yearly = Package(
  'annual',
  PackageType.annual,
  StoreProduct('aykitap_yearly:yearly', '', 'Yearly', 9.99, r'$9.99', 'USD'),
  _context,
);
const _shorter = [
  Package('weekly', PackageType.weekly,
      StoreProduct('w', '', 'W', 1, r'$1.00', 'USD'), _context),
  Package('monthly', PackageType.monthly,
      StoreProduct('m', '', 'M', 3, r'$3.00', 'USD'), _context),
  Package(
      'three',
      PackageType.threeMonth,
      StoreProduct('q', '', 'Q', 6, r'$6.00', 'USD', subscriptionPeriod: 'P3M'),
      _context),
  Package('six', PackageType.sixMonth,
      StoreProduct('h', '', 'H', 10, r'$10.00', 'USD'), _context),
];
const _offering = Offering('default', '', {}, [_yearly]);
const _offerings = Offerings({'default': _offering}, current: _offering);

CustomerInfo _customerInfo({Map<String, EntitlementInfo> active = const {}}) {
  return CustomerInfo(
    EntitlementInfos({...active}, active),
    const {},
    const [],
    const [],
    const [],
    '2024-01-01T00:00:00Z',
    'anonymous',
    const {},
    '2024-01-01T00:00:00Z',
  );
}

EntitlementInfo _entitlement() => const EntitlementInfo(
      RevenueCatService.entitlementId,
      true,
      true,
      '2024-01-01T00:00:00Z',
      '2024-01-01T00:00:00Z',
      'aykitap_pro_month',
      false,
    );

/// Sells one yearly plan; [afterPurchase] is what the store hands back.
class _FakeClient implements RevenueCatClient {
  CustomerInfo info = _customerInfo();
  CustomerInfo afterPurchase = _customerInfo();
  bool cancelled = false;
  Offerings offerings = _offerings;

  @override
  Future<void> configure(String apiKey, {required bool debugLogging}) async {}

  @override
  void addCustomerInfoUpdateListener(void Function(CustomerInfo info) listener) {}

  @override
  Future<CustomerInfo> getCustomerInfo() async => info;

  @override
  Future<CustomerInfo> logIn(String appUserId) async => info;

  @override
  Future<CustomerInfo> logOut() async => info;

  @override
  Future<Offerings?> getOfferings() async => offerings;

  @override
  Future<CustomerInfo?> purchasePackage(Package package) async =>
      cancelled ? null : info = afterPurchase;

  @override
  Future<CustomerInfo> restorePurchases() async => info = afterPurchase;

  @override
  Future<PaywallResult> presentPaywall({Offering? offering}) async => PaywallResult.notPresented;

  @override
  Future<PaywallResult> presentPaywallIfNeeded(String entitlementId, {Offering? offering}) async => PaywallResult.notPresented;

  @override
  Future<void> presentCustomerCenter() async {}
}

final _premium = _customerInfo(
    active: {RevenueCatService.entitlementId: _entitlement()});

Future<void> _pump(WidgetTester tester, _FakeClient client) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final service = RevenueCatService.forTest(client);
  await service.init();
  await tester.pumpWidget(ChangeNotifierProvider<RevenueCatService>.value(
    value: service,
    child: const MaterialApp(home: StoreSubscriptionScreen()),
  ));
  await _drain(tester);
}

Future<void> _drain(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _buy(WidgetTester tester) async {
  await tester.tap(find.textContaining(r'$9.99').last);
  await _drain(tester);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FakeDioAdapter.install();
  });

  testWidgets('a purchase that unlocks premium shows the success dialog',
      (tester) async {
    await _pump(tester, _FakeClient()..afterPurchase = _premium);
    await _buy(tester);
    expect(find.text(PaymentStrings.subscriptionSuccessTitle), findsOneWidget);
    expect(find.text(PaymentStrings.storePurchasePending), findsNothing);
  });

  testWidgets('a paid purchase without premium yet says so', (tester) async {
    await _pump(tester, _FakeClient());
    await _buy(tester);
    expect(find.text(PaymentStrings.storePurchasePending), findsOneWidget);
    expect(find.text(PaymentStrings.subscriptionSuccessTitle), findsNothing);
    await tester.pump(const Duration(seconds: 4));
    await _drain(tester);
  });

  testWidgets('every plan length has its name, longest first', (tester) async {
    const all = Offering('default', '', {}, [..._shorter, _yearly]);
    await _pump(
        tester,
        _FakeClient()
          ..offerings = const Offerings({'default': all}, current: all));
    double top(String label) => tester.getTopLeft(find.text(label)).dy;
    final tops = [
      PaymentStrings.planYearly,
      PaymentStrings.plan6Months,
      PaymentStrings.plan3Months,
      PaymentStrings.planMonthly,
      PaymentStrings.planWeekly,
    ].map(top).toList();
    expect(tops, [...tops]..sort());
    expect(find.text(PaymentStrings.storeMonthlyEquivalent(r'$2.00')),
        findsOneWidget);
  });

  testWidgets('a cancelled purchase shows nothing', (tester) async {
    await _pump(tester, _FakeClient()..cancelled = true);
    await _buy(tester);
    expect(find.text(PaymentStrings.storePurchasePending), findsNothing);
    expect(find.text(PaymentStrings.subscriptionSuccessTitle), findsNothing);
  });

  testWidgets('a restored subscription shows the restored dialog',
      (tester) async {
    await _pump(tester, _FakeClient()..afterPurchase = _premium);
    await tester.tap(find.text(PaymentStrings.restorePurchases));
    await _drain(tester);
    expect(find.text(PaymentStrings.subscriptionRestoredTitle), findsOneWidget);
  });
}
