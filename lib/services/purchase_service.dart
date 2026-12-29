/// What the store sells: one-time (non-consumable) purchases, 500 yen each
/// in Japan (spec on Notion, 5.5). Other countries get the store's own price.
enum StoreItem {
  /// No ad banner, and ad rewards without ads.
  removeAds('remove_ads'),

  /// Twice the gold from dives and the daily bonus.
  doubleGold('double_gold');

  const StoreItem(this.id);

  /// Store product id (same in both stores), and by default also the
  /// RevenueCat entitlement that the product unlocks.
  final String id;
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

  /// The store's price of each item, written in the currency of the player's
  /// store account ("¥500", "$2.99"). Items whose price is unknown (offline,
  /// not registered in the store) are left out.
  Future<Map<StoreItem, String>> prices();

  /// Short reason why the last [buy] failed, shown with the failure message
  /// so a report says what went wrong. Null after a success or a cancel.
  String? get lastError;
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

  @override
  Future<Map<StoreItem, String>> prices() async => {};

  @override
  String? get lastError => 'no_store_key';
}

/// Placeholder store for the web build and tests: every purchase succeeds and is remembered for the
/// life of this object, standing in for the store account.
class StubPurchaseService implements PurchaseService {
  StubPurchaseService({
    Set<StoreItem> owned = const {},
    this.succeeds = true,
    this.priceLabels = const {
      StoreItem.removeAds: '¥500',
      StoreItem.doubleGold: '¥500',
    },
  }) : owned = {...owned};

  /// What [prices] answers.
  Map<StoreItem, String> priceLabels;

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

  @override
  Future<Map<StoreItem, String>> prices() async => priceLabels;

  @override
  String? lastError;
}
