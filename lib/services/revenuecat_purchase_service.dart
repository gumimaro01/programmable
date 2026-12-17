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
/// Optional: `REVENUECAT_ENTITLEMENT` (default `remove_ads`) and
/// `REVENUECAT_PRODUCT_ID` (default [PurchaseService.removeAdsProductId]).
///
/// TODO(owner): in RevenueCat, add the App Store and Google Play apps, a
/// non-consumable product for ad removal in both stores, and an entitlement
/// that the product unlocks. Then build with the public SDK key of each
/// platform. Without a key nothing can be bought on Android and iOS
/// ([UnavailablePurchaseService]).
class RevenueCatConfig {
  const RevenueCatConfig({
    required this.apiKey,
    this.entitlementId = 'remove_ads',
    this.productId = PurchaseService.removeAdsProductId,
  });

  /// Public SDK key of this platform (appl_... or goog_...).
  final String apiKey;

  /// Entitlement that means ads are removed.
  final String entitlementId;

  /// Store product id of ad removal (same id in both stores).
  final String productId;

  /// The settings for [platform] from `--dart-define`, or null when its key
  /// is missing (and always on the web build).
  static RevenueCatConfig? fromEnvironment({TargetPlatform? platform}) {
    const iosKey = String.fromEnvironment('REVENUECAT_IOS_API_KEY');
    const androidKey = String.fromEnvironment('REVENUECAT_ANDROID_API_KEY');
    const entitlement = String.fromEnvironment(
      'REVENUECAT_ENTITLEMENT',
      defaultValue: 'remove_ads',
    );
    const product = String.fromEnvironment(
      'REVENUECAT_PRODUCT_ID',
      defaultValue: PurchaseService.removeAdsProductId,
    );
    return forKeys(
      iosKey: iosKey,
      androidKey: androidKey,
      entitlementId: entitlement,
      productId: product,
      platform: platform,
    );
  }

  /// Picks the key for [platform] (default: this device).
  static RevenueCatConfig? forKeys({
    required String iosKey,
    required String androidKey,
    String entitlementId = 'remove_ads',
    String productId = PurchaseService.removeAdsProductId,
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
      entitlementId: entitlementId,
      productId: productId,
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
}

/// Ad removal through RevenueCat. The entitlement decides whether ads are
/// removed, so RevenueCat checks the store receipts and no store keys sit
/// in the app.
class RevenueCatPurchaseService implements PurchaseService {
  RevenueCatPurchaseService(this.config, {RevenueCatApi? api})
    : _api = api ?? PurchasesFlutterApi();

  final RevenueCatConfig config;
  final RevenueCatApi _api;
  Future<void>? _configured;

  Future<void> _ready() => _configured ??= _api.configure(config.apiKey);

  bool _owned(Set<String> active) => active.contains(config.entitlementId);

  @override
  Future<bool> buyRemoveAds() async {
    try {
      await _ready();
      return _owned(await _api.purchase(config.productId));
    } on PlatformException catch (e) {
      // Cancelled, not allowed, offline or product missing: not bought.
      debugPrint('RevenueCat purchase failed: ${e.code} ${e.message}');
      return false;
    }
  }

  @override
  Future<bool> restoreRemoveAds() async {
    try {
      await _ready();
      return _owned(await _api.restore());
    } on PlatformException catch (e) {
      debugPrint('RevenueCat restore failed: ${e.code} ${e.message}');
      return false;
    }
  }

  @override
  Future<bool?> removeAdsActive() async {
    try {
      await _ready();
      return _owned(await _api.activeEntitlements());
    } on PlatformException catch (e) {
      debugPrint('RevenueCat status unknown: ${e.code} ${e.message}');
      return null;
    }
  }
}
