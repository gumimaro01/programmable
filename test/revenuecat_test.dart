import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/services/purchase_service.dart';
import 'package:programmable/services/revenuecat_purchase_service.dart';
import 'package:programmable/services/services.dart';

class FakeRevenueCat implements RevenueCatApi {
  final configuredKeys = <String>[];
  Set<String> active = {};
  PlatformException? error;
  String? boughtProduct;

  void _check() {
    if (error != null) throw error!;
  }

  @override
  Future<void> configure(String apiKey) async => configuredKeys.add(apiKey);

  @override
  Future<Set<String>> purchase(String productId) async {
    _check();
    boughtProduct = productId;
    active = {...active, 'remove_ads'};
    return active;
  }

  @override
  Future<Set<String>> restore() async {
    _check();
    return active;
  }

  @override
  Future<Set<String>> activeEntitlements() async {
    _check();
    return active;
  }
}

void main() {
  const config = RevenueCatConfig(apiKey: 'appl_test');

  test('buying unlocks the entitlement and configures the SDK once', () async {
    final api = FakeRevenueCat();
    final service = RevenueCatPurchaseService(config, api: api);
    expect(await service.removeAdsActive(), isFalse);
    expect(await service.buyRemoveAds(), isTrue);
    expect(api.boughtProduct, PurchaseService.removeAdsProductId);
    expect(await service.restoreRemoveAds(), isTrue);
    expect(api.configuredKeys, ['appl_test']);
  });

  test('a cancelled or failed purchase is not bought', () async {
    final api = FakeRevenueCat()
      ..error = PlatformException(code: '1', message: 'cancelled');
    final service = RevenueCatPurchaseService(config, api: api);
    expect(await service.buyRemoveAds(), isFalse);
    expect(await service.restoreRemoveAds(), isFalse);
    expect(await service.removeAdsActive(), isNull);
  });

  test('a different entitlement does not remove ads', () async {
    final api = FakeRevenueCat()..active = {'something_else'};
    final service = RevenueCatPurchaseService(
      const RevenueCatConfig(apiKey: 'k', entitlementId: 'no_ads'),
      api: api,
    );
    expect(await service.restoreRemoveAds(), isFalse);
    api.active = {'no_ads'};
    expect(await service.removeAdsActive(), isTrue);
  });

  test('the key is picked per platform', () {
    RevenueCatConfig? pick(TargetPlatform p) => RevenueCatConfig.forKeys(
      iosKey: 'appl_x',
      androidKey: 'goog_x',
      platform: p,
    );
    expect(pick(TargetPlatform.iOS)!.apiKey, 'appl_x');
    expect(pick(TargetPlatform.android)!.apiKey, 'goog_x');
    expect(pick(TargetPlatform.linux), isNull);
    expect(
      RevenueCatConfig.forKeys(
        iosKey: '',
        androidKey: 'goog_x',
        platform: TargetPlatform.iOS,
      ),
      isNull,
    );
  });

  test('without dart-defines nothing can be bought on a phone', () async {
    expect(RevenueCatConfig.fromEnvironment(), isNull);
    final store = AppServices.fromEnvironment().purchases;
    expect(store, isA<UnavailablePurchaseService>());
    expect(await store.buyRemoveAds(), isFalse);
    expect(await store.restoreRemoveAds(), isFalse);
  });
}
