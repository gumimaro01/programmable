import 'package:flutter/material.dart';

import '../battle/balance.dart';

import '../audio/sound.dart';

import '../game/game_state.dart';
import '../services/purchase_service.dart';
import '../services/services.dart';
import 'mining_screen.dart';
import 'parts_shop_screen.dart';
import 'widgets.dart';
import 'shop_art.dart';
import '../l10n/l10n.dart';

/// Text on the gold banner of the new stock.
const _onGold = Color(0xff101629);

class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key, this.active = true});

  /// Whether this tab is showing. The tab bar keeps every screen built.
  final bool active;

  static String _name(StoreItem item) => switch (item) {
    StoreItem.removeAds => tr('広告除去', 'Remove Ads'),
    StoreItem.doubleGold => tr('獲得ゴールド2倍', 'Double Gold'),
  };

  static void _grant(GameState game, StoreItem item) => switch (item) {
    StoreItem.removeAds => game.setAdsRemoved(true),
    StoreItem.doubleGold => game.setDoubleGold(true),
  };

  static Future<void> buy(
    BuildContext context,
    GameState game,
    StoreItem item,
  ) async {
    final store = ServicesScope.of(context).purchases;
    final bought = await store.buy(item);
    if (bought) _grant(game, item);
    Sound.fx(bought ? Sfx.buy : Sfx.error);
    if (!context.mounted) return;
    final reason = store.lastError == null ? '' : ' (${store.lastError})';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          bought
              ? tr('${_name(item)}を購入しました', '${_name(item)} purchased')
              : tr('購入できませんでした$reason', 'Purchase failed$reason'),
        ),
      ),
    );
  }

  static Future<void> restorePurchases(
    BuildContext context,
    GameState game,
  ) async {
    final store = ServicesScope.of(context).purchases;
    final owned = await store.restore();
    for (final item in owned) {
      _grant(game, item);
    }
    Sound.fx(owned.isNotEmpty ? Sfx.reward : Sfx.error);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          owned.isNotEmpty
              ? tr(
                  '${owned.map(_name).join('・')}を復元しました',
                  '${owned.map(_name).join(', ')} restored',
                )
              : tr('復元できる購入はありませんでした', 'No purchases to restore'),
        ),
      ),
    );
  }

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  PurchaseService? _store;

  /// Prices from the store. Empty until they arrive.
  Map<StoreItem, String> _prices = const {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final store = ServicesScope.of(context).purchases;
    if (store == _store) return;
    _store = store;
    _prices = const {};
    _loadPrices(store);
  }

  /// Tries again for prices that were missing (offline at launch) when the
  /// tab is opened.
  @override
  void didUpdateWidget(ShopScreen old) {
    super.didUpdateWidget(old);
    if (widget.active &&
        !old.active &&
        _prices.length < StoreItem.values.length) {
      _loadPrices(_store!);
    }
  }

  Future<void> _loadPrices(PurchaseService store) async {
    final prices = await store.prices();
    if (mounted && store == _store) {
      setState(() => _prices = {..._prices, ...prices});
    }
  }

  /// "¥500（買い切り）". Without a price from the store no amount is shown,
  /// so it never differs from what the store charges.
  String _priceNote(StoreItem item) {
    final price = _prices[item];
    return price == null
        ? tr('買い切り。', 'One-time purchase. ')
        : tr('$price（買い切り）', '$price (one-time). ');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final game = GameScope.of(context);
    void open(GachaKind kind) {
      if (kind == GachaKind.ultimate) game.markNewStockSeen();
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => MiningScreen(kind: kind)));
    }

    final adNote = game.adsRemoved ? tr('無料', 'free') : tr('広告', 'an ad');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScreenHeader(
          title: tr('ショップ', 'Shop'),
          gold: game.gold,
          chips: game.chips,
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 16),
            children: [
              Text(
                tr(
                  '$adNoteで回す  1回 あと${game.adSinglePullsLeft}回（今日）・10連 あと${game.adTenPullsLeft}回（今週）',
                  'Pull with $adNote: 1-pull ${game.adSinglePullsLeft} left (today), 10-pull ${game.adTenPullsLeft} left (this week)',
                ),
                style: TextStyle(fontSize: Fs.caption, color: p.muted),
              ),
              const SizedBox(height: 12),
              if (game.hasNewStock) ...[
                Container(
                  key: const Key('new-stock'),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: ShopArt.ultimate.tint,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.local_shipping, color: _onGold),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          tr(
                            '新商品が入荷しました\n新しいチップ50種類・究極ガチャ・GPU',
                            'New stock is in\n50 new chips, Ultimate Gacha, GPUs',
                          ),
                          style: const TextStyle(
                            color: _onGold,
                            fontWeight: FontWeight.bold,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
              if (game.expansionUnlocked) ...[
                _ShopItem(
                  key: const Key('shop-ultimate'),
                  item: ShopArt.ultimate,
                  title: tr('究極ガチャ', 'Ultimate Gacha'),
                  subtitle: tr(
                    'SR〜ZRと新チップ50種類。メタル1個でも1回',
                    'SR to ZR, 50 new chips. Gold, or 1 metal per pull',
                  ),
                  onTap: () => open(GachaKind.ultimate),
                ),
                const SizedBox(height: 8),
              ],
              _ShopItem(
                item: ShopArt.normal,
                title: tr('ノーマルガチャ', 'Normal Gacha'),
                subtitle: tr('ゴールドか$adNoteで回す', 'Pull with gold or $adNote'),
                onTap: () => open(GachaKind.normal),
              ),
              const SizedBox(height: 8),
              _ShopItem(
                key: const Key('shop-rare'),
                item: ShopArt.rare,
                title: game.isGachaUnlocked(GachaKind.rare)
                    ? tr('レアガチャ', 'Rare Gacha')
                    : tr(
                        'レアガチャ（${floorLabel(GachaKind.rare.unlockFloor)}到達で解放）',
                        'Rare Gacha (unlocks at ${floorLabel(GachaKind.rare.unlockFloor)})',
                      ),
                subtitle: tr('ゴールドまたはメタル1個で1回', 'Gold, or 1 metal per pull'),
                onTap: () => open(GachaKind.rare),
              ),
              const SizedBox(height: 8),
              _ShopItem(
                item: ShopArt.parts,
                title: tr('パーツショップ', 'Parts Shop'),
                subtitle: game.expansionUnlocked
                    ? tr(
                        'CPU・RAM・SSD・電源・GPUの購入と基板の強化',
                        'Buy CPU, RAM, SSD, PSU and GPU, and upgrade the board',
                      )
                    : tr(
                        'CPU・RAM・SSD・電源の購入と基板の強化',
                        'Buy CPU, RAM, SSD and PSU, and upgrade the board',
                      ),
                onTap: () {
                  game.markNewStockSeen();
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const PartsShopScreen()),
                  );
                },
              ),
              const SizedBox(height: 8),
              _ShopItem(
                item: ShopArt.adFree,
                title: game.adsRemoved
                    ? tr('広告除去（購入済み）', 'Remove Ads (purchased)')
                    : tr('広告除去', 'Remove Ads'),
                subtitle: game.adsRemoved
                    ? tr(
                        '広告バーが消え、ダイブの報酬は自動で2倍、ほかの広告の報酬も広告なしで受け取れます',
                        'The ad banner is gone, dive rewards double by themselves, and other ad rewards come without ads',
                      )
                    : tr(
                        '${_priceNote(StoreItem.removeAds)}'
                            '広告バーを消し、ダイブの報酬を自動で2倍に。ほかの広告の報酬も広告なしで受け取れます',
                        '${_priceNote(StoreItem.removeAds)}'
                            'Removes the ad banner, doubles dive rewards automatically, and gives other ad rewards without ads',
                      ),
                onTap: game.adsRemoved
                    ? null
                    : () => ShopScreen.buy(context, game, StoreItem.removeAds),
              ),
              const SizedBox(height: 8),
              _ShopItem(
                key: const Key('shop-double-gold'),
                item: ShopArt.doubleGold,
                title: game.doubleGold
                    ? tr('獲得ゴールド2倍（購入済み）', 'Double Gold (purchased)')
                    : tr('獲得ゴールド2倍', 'Double Gold'),
                subtitle: game.doubleGold
                    ? tr(
                        'ダイブとデイリーボーナスのゴールドがずっと2倍になります',
                        'Gold from dives and the daily bonus is doubled for good',
                      )
                    : tr(
                        '${_priceNote(StoreItem.doubleGold)}'
                            'ダイブとデイリーボーナスのゴールドがずっと2倍になります',
                        '${_priceNote(StoreItem.doubleGold)}'
                            'Doubles gold from dives and the daily bonus for good',
                      ),
                onTap: game.doubleGold
                    ? null
                    : () => ShopScreen.buy(context, game, StoreItem.doubleGold),
              ),
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => ShopScreen.restorePurchases(context, game),
                  child: Text(tr('購入を復元', 'Restore purchases')),
                ),
              ),
              Text(
                tr(
                  '購入したものは同じ Apple ID／Google アカウントの「購入を復元」で戻せます。'
                      'iPhone と Android の間では引き継げません。',
                  'Purchases come back with "Restore purchases" on the same Apple ID / '
                      'Google account. They cannot move between iPhone and Android.',
                ),
                style: TextStyle(fontSize: Fs.caption, color: p.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ShopItem extends StatelessWidget {
  const _ShopItem({
    super.key,
    required this.item,
    required this.title,
    required this.subtitle,
    this.onTap,
  });
  final ShopArt item;
  final String title, subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final tint = item.tint;
    final size = MediaQuery.sizeOf(context).height < 700 ? 60.0 : 88.0;
    return Material(
      color: p.surface,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Color.lerp(p.line, tint, .48)!),
          gradient: LinearGradient(
            colors: [
              Color.lerp(p.surface, tint, p.dark ? .28 : .35)!,
              Color.lerp(p.surface, tint, .05)!,
              p.surface,
            ],
            stops: const [0, .55, 1],
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 9),
            child: Row(
              children: [
                ShopPicture(item, size),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: p.ink,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: Fs.caption,
                          color: p.muted,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onTap != null)
                  Icon(
                    Icons.chevron_right,
                    color: p.dark ? tint : p.ink,
                    size: 19,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
