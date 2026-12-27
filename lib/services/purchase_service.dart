/// What the store sells: one-time (non-consumable) purchases, 500 yen each
/// (spec on Notion, 5.5).
enum StoreItem {
  /// No ad banner, and ad rewards without ads.
  removeAds('remove_ads'),

  /// Twice the gold from dives and the daily bonus.
  doubleGold('double_gold');

  const StoreItem(this.id);

  /// Store product id (same in both stores), and by default also the
  /// RevenueCat entitlement that the product unlocks.
  final String id;

  /// Price shown in the shop. PLACEHOLDER until the store's own price is
  /// read.
  String get priceLabel => '¥500';
}

/// In-app purchases. Goes through RevenueCat
/// ([RevenueCatPurchaseService] in revenuecat_purchase_service.dart) when
/// its API keys are given at build time. Without a key, Android and iOS use
/// [UnavailablePurchaseService] (nothing can be bought) and the web build
/// uses [StubPurchaseService].
abstract class PurchaseService {
  /// Opens the store's purchase sheet for [item]. True if bought.
  Future<bool> buy(StoreItem item);

  /// The store's 購入を復元. Everything this store account owns.
  Future<Set<StoreItem>> restore();

  /// What is owned right now, checked at startup so a refund or a purchase
  /// made elsewhere shows up. Null when unknown (offline, or the stub), in
  /// which case the saved values stay.
  Future<Set<StoreItem>?> active();
}

/// No store connected (an Android or iOS build without a RevenueCat key):
/// purchases and restores always fail, so nothing is ever given away.
class UnavailablePurchaseService implements PurchaseService {
  @override
  Future<bool> buy(StoreItem item) async => false;

  @override
  Future<Set<StoreItem>> restore() async => {};

  @override
  Future<Set<StoreItem>?> active() async => null;
}

/// Placeholder store for the web build and tests: every purchase succeeds and is remembered for the
/// life of this object, standing in for the store account.
class StubPurchaseService implements PurchaseService {
  StubPurchaseService({Set<StoreItem> owned = const {}, this.succeeds = true})
    : owned = {...owned};

  /// What the "store account" owns.
  final Set<StoreItem> owned;

  /// When false, purchases fail (cancelled or store error).
  bool succeeds;

  @override
  Future<bool> buy(StoreItem item) async {
    if (!succeeds) return false;
    owned.add(item);
    return true;
  }

  @override
  Future<Set<StoreItem>> restore() async => {...owned};

  @override
  Future<Set<StoreItem>?> active() async => null;
}
