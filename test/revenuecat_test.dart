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
  Map<String, String> storePrices = {};

  void _check() {
    if (error != null) throw error!;
  }

  @override
  Future<void> configure(String apiKey) async => configuredKeys.add(apiKey);

  @override
  Future<Set<String>> purchase(String productId) async {
    _check();
    boughtProduct = productId;
    // Each product unlocks the entitlement of the same name.
    active = {...active, productId};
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

  @override
  Future<Map<String, String>> prices(List<String> productIds) async {
    _check();
    return {for (final id in productIds) id: ?storePrices[id]};
  }
}

void main() {
  const config = RevenueCatConfig(apiKey: 'appl_test');

  test('buying unlocks the entitlement and configures the SDK once', () async {
    final api = FakeRevenueCat();
    final service = RevenueCatPurchaseService(config, api: api);
    expect(await service.active(), isEmpty);
    expect(await service.buy(StoreItem.removeAds), isTrue);
    expect(api.boughtProduct, 'remove_ads');
    expect(await service.restore(), {StoreItem.removeAds});
    expect(await service.buy(StoreItem.doubleGold), isTrue);
    expect(api.boughtProduct, 'double_gold');
    expect(await service.active(), {...StoreItem.values});
    expect(api.configuredKeys, ['appl_test']);
  });

  test('a cancelled or failed purchase is not bought', () async {
    final api = FakeRevenueCat()
      ..error = PlatformException(code: '1', message: 'cancelled');
    final service = RevenueCatPurchaseService(config, api: api);
    expect(await service.buy(StoreItem.removeAds), isFalse);
    expect(await service.restore(), isEmpty);
    expect(await service.active(), isNull);
  });

  test('a failed purchase says why, a cancelled one does not', () async {
    final api = FakeRevenueCat();
    final service = RevenueCatPurchaseService(config, api: api);
    api.error = PlatformException(code: 'product_not_found');
    await service.buy(StoreItem.removeAds);
    expect(service.lastError, 'product_not_found');
    api.error = PlatformException(code: '23');
    await service.buy(StoreItem.removeAds);
    expect(service.lastError, 'configurationError');
    api.error = PlatformException(code: '1');
    await service.buy(StoreItem.removeAds);
    expect(service.lastError, isNull);
    api.error = null;
    expect(await service.buy(StoreItem.removeAds), isTrue);
    expect(service.lastError, isNull);
  });

  test('prices come from the store, by product id', () async {
    final api = FakeRevenueCat()
      ..storePrices = {'no_ads': r'$2.99', 'double_gold': '3,49 €'};
    final service = RevenueCatPurchaseService(
      const RevenueCatConfig(
        apiKey: 'k',
        productIds: {StoreItem.removeAds: 'no_ads'},
      ),
      api: api,
    );
    expect(await service.prices(), {
      StoreItem.removeAds: r'$2.99',
      StoreItem.doubleGold: '3,49 €',
    });
    api.storePrices.remove('no_ads'); // not registered in the store
    expect(await service.prices(), {StoreItem.doubleGold: '3,49 €'});
    api.error = PlatformException(code: '10', message: 'offline');
    expect(await service.prices(), isEmpty);
  });

  test('a different entitlement does not remove ads', () async {
    final api = FakeRevenueCat()..active = {'something_else'};
    final service = RevenueCatPurchaseService(
      const RevenueCatConfig(
        apiKey: 'k',
        entitlementIds: {StoreItem.removeAds: 'no_ads'},
      ),
      api: api,
    );
    expect(await service.restore(), isEmpty);
    api.active = {'no_ads'};
    expect(await service.active(), {StoreItem.removeAds});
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
    expect(await store.buy(StoreItem.doubleGold), isFalse);
    expect(await store.restore(), isEmpty);
  });
}
