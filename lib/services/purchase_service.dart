/// The one in-app purchase: ad removal, 500 yen, non-consumable
/// (spec on Notion, 5.5).
///
/// TODO(owner): replace [StubPurchaseService] with an implementation using
/// the `in_app_purchase` plugin once the store products exist:
///   - App Store Connect: non-consumable product with id [removeAdsProductId]
///   - Google Play Console: one-time product with the same id
/// The spec says the device's own store purchase info decides ad removal,
/// with no server receipt check, so no store keys are needed in the app.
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
}
