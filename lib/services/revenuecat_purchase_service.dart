import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import 'purchase_service.dart';

/// RevenueCat settings, passed at build time:
///
/// ```sh
/// flutter build ios \
///   --dart-define=REVENUECAT_IOS_API_KEY=appl_xxx
/// flutter build appbundle \
///   --dart-define=REVENUECAT_ANDROID_API_KEY=goog_xxx
/// ```
///
/// Optional, when the ids in RevenueCat or the stores differ from
/// [StoreItem.id]: `REVENUECAT_ENTITLEMENT` and `REVENUECAT_PRODUCT_ID` for
/// ad removal, `REVENUECAT_GOLD_ENTITLEMENT` and `REVENUECAT_GOLD_PRODUCT_ID`
/// for double gold.
///
/// TODO(owner): in RevenueCat, add the App Store and Google Play apps, a
/// non-consumable product for each [StoreItem] in both stores, and one
/// entitlement per product. Then build with the public SDK key of each
/// platform. Without a key nothing can be bought on Android and iOS
/// ([UnavailablePurchaseService]).
class RevenueCatConfig {
  const RevenueCatConfig({
    required this.apiKey,
    this.entitlementIds = const {},
    this.productIds = const {},
  });

  /// Public SDK key of this platform (appl_... or goog_...).
  final String apiKey;

  /// Ids that differ from [StoreItem.id].
  final Map<StoreItem, String> entitlementIds, productIds;

  /// Entitlement that means [item] is owned.
  String entitlementId(StoreItem item) => entitlementIds[item] ?? item.id;

  /// Store product id of [item] (same id in both stores).
  String productId(StoreItem item) => productIds[item] ?? item.id;

  /// The settings for [platform] from `--dart-define`, or null when its key
  /// is missing (and always on the web build).
  static RevenueCatConfig? fromEnvironment({TargetPlatform? platform}) {
    const iosKey = String.fromEnvironment('REVENUECAT_IOS_API_KEY');
    const androidKey = String.fromEnvironment('REVENUECAT_ANDROID_API_KEY');
    const adsEntitlement = String.fromEnvironment('REVENUECAT_ENTITLEMENT');
    const adsProduct = String.fromEnvironment('REVENUECAT_PRODUCT_ID');
    const goldEntitlement = String.fromEnvironment(
      'REVENUECAT_GOLD_ENTITLEMENT',
    );
    const goldProduct = String.fromEnvironment('REVENUECAT_GOLD_PRODUCT_ID');
    return forKeys(
      iosKey: iosKey,
      androidKey: androidKey,
      entitlementIds: {
        if (adsEntitlement != '') StoreItem.removeAds: adsEntitlement,
        if (goldEntitlement != '') StoreItem.doubleGold: goldEntitlement,
      },
      productIds: {
        if (adsProduct != '') StoreItem.removeAds: adsProduct,
        if (goldProduct != '') StoreItem.doubleGold: goldProduct,
      },
      platform: platform,
    );
  }

  /// Picks the key for [platform] (default: this device).
  static RevenueCatConfig? forKeys({
    required String iosKey,
    required String androidKey,
    Map<StoreItem, String> entitlementIds = const {},
    Map<StoreItem, String> productIds = const {},
    TargetPlatform? platform,
  }) {
    if (kIsWeb) return null;
    final key = switch (platform ?? defaultTargetPlatform) {
      TargetPlatform.iOS || TargetPlatform.macOS => iosKey,
      TargetPlatform.android => androidKey,
      _ => '',
    };
    if (key.isEmpty) return null;
    return RevenueCatConfig(
      apiKey: key,
      entitlementIds: entitlementIds,
      productIds: productIds,
    );
  }
}

/// The RevenueCat calls this app makes, so tests can stand in for the SDK.
abstract class RevenueCatApi {
  Future<void> configure(String apiKey);

  /// Buys [productId] (non-consumable). Returns the active entitlement ids
  /// after the purchase. Throws [PlatformException] on error or cancel.
  Future<Set<String>> purchase(String productId);
  Future<Set<String>> restore();
  Future<Set<String>> activeEntitlements();

  /// Localized price by product id. Products the store does not know are
  /// left out.
  Future<Map<String, String>> prices(List<String> productIds);
}

/// [RevenueCatApi] backed by the `purchases_flutter` SDK.
class PurchasesFlutterApi implements RevenueCatApi {
  @override
  Future<void> configure(String apiKey) =>
      Purchases.configure(PurchasesConfiguration(apiKey));

  @override
  Future<Set<String>> purchase(String productId) async {
    final products = await Purchases.getProducts([
      productId,
    ], productCategory: ProductCategory.nonSubscription);
    if (products.isEmpty) {
      throw PlatformException(code: 'product_not_found', message: productId);
    }
    final result = await Purchases.purchase(
      PurchaseParams.storeProduct(products.first),
    );
    return result.customerInfo.entitlements.active.keys.toSet();
  }

  @override
  Future<Set<String>> restore() async =>
      (await Purchases.restorePurchases()).entitlements.active.keys.toSet();

  @override
  Future<Set<String>> activeEntitlements() async =>
      (await Purchases.getCustomerInfo()).entitlements.active.keys.toSet();

  @override
  Future<Map<String, String>> prices(List<String> productIds) async => {
    for (final product in await Purchases.getProducts(
      productIds,
      productCategory: ProductCategory.nonSubscription,
    ))
      product.identifier: product.priceString,
  };
}

/// Purchases through RevenueCat. The entitlements decide what is owned, so
/// RevenueCat checks the store receipts and no store keys sit in the app.
class RevenueCatPurchaseService implements PurchaseService {
  RevenueCatPurchaseService(this.config, {RevenueCatApi? api})
    : _api = api ?? PurchasesFlutterApi();

  final RevenueCatConfig config;
  final RevenueCatApi _api;
  Future<void>? _configured;

  @override
  String? lastError;

  Future<void> _ready() => _configured ??= _api.configure(config.apiKey);

  Set<StoreItem> _owned(Set<String> active) => {
    for (final item in StoreItem.values)
      if (active.contains(config.entitlementId(item))) item,
  };

  @override
  Future<bool> buy(StoreItem item) async {
    lastError = null;
    try {
      await _ready();
      final active = await _api.purchase(config.productId(item));
      final bought = _owned(active).contains(item);
      // Paid, but the product is not attached to the entitlement.
      if (!bought) lastError = 'entitlement_not_active';
      return bought;
    } on PlatformException catch (e) {
      // Cancelled, not allowed, offline or product missing: not bought.
      debugPrint('RevenueCat purchase failed: ${e.code} ${e.message}');
      final code = PurchasesErrorHelper.getErrorCode(e);
      if (code != PurchasesErrorCode.purchaseCancelledError) {
        // The SDK's codes are numbers; the app's own are already names.
        lastError = num.tryParse(e.code) == null ? e.code : code.name;
      }
      return false;
    }
  }

  @override
  Future<Set<StoreItem>> restore() async {
    try {
      await _ready();
      return _owned(await _api.restore());
    } on PlatformException catch (e) {
      debugPrint('RevenueCat restore failed: ${e.code} ${e.message}');
      return {};
    }
  }

  @override
  Future<Set<StoreItem>?> active() async {
    try {
      await _ready();
      return _owned(await _api.activeEntitlements());
    } on PlatformException catch (e) {
      debugPrint('RevenueCat status unknown: ${e.code} ${e.message}');
      return null;
    }
  }

  @override
  Future<Map<StoreItem, String>> prices() async {
    try {
      await _ready();
      final byId = await _api.prices([
        for (final item in StoreItem.values) config.productId(item),
      ]);
      return {
        for (final item in StoreItem.values)
          item: ?byId[config.productId(item)],
      };
    } on PlatformException catch (e) {
      debugPrint('RevenueCat prices unknown: ${e.code} ${e.message}');
      return {};
    }
  }
}
