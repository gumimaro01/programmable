/// The one in-app purchase: ad removal, 500 yen, non-consumable
/// (spec on Notion, 5.5). Goes through RevenueCat
/// ([RevenueCatPurchaseService] in revenuecat_purchase_service.dart) when
/// its API keys are given at build time; otherwise [StubPurchaseService].
abstract class PurchaseService {
  /// Store product id of ad removal.
  static const removeAdsProductId = 'remove_ads';

  /// Price shown in the shop before the store answers.
  static const removeAdsPriceLabel = '¥500';

  /// Opens the store's purchase sheet for ad removal. True if bought.
  Future<bool> buyRemoveAds();

  /// The store's 購入を復元. True if ad removal is owned by this store
  /// account.
  Future<bool> restoreRemoveAds();

  /// Whether ad removal is active right now, checked at startup so a
  /// refund or a purchase made elsewhere shows up. Null when unknown
  /// (offline, or the stub), in which case the saved value stays.
  Future<bool?> removeAdsActive();
}

/// Placeholder store: every purchase succeeds and is remembered for the
/// life of this object, standing in for the store account.
class StubPurchaseService implements PurchaseService {
  StubPurchaseService({this.owned = false, this.succeeds = true});

  /// Whether the "store account" owns ad removal.
  bool owned;

  /// When false, purchases fail (cancelled or store error).
  bool succeeds;

  @override
  Future<bool> buyRemoveAds() async {
    if (!succeeds) return false;
    owned = true;
    return true;
  }

  @override
  Future<bool> restoreRemoveAds() async => owned;

  @override
  Future<bool?> removeAdsActive() async => null;
}
