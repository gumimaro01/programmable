import 'package:flutter/material.dart';

import '../game/game_state.dart';
import '../services/purchase_service.dart';
import '../services/services.dart';
import 'mining_screen.dart';
import 'parts_shop_screen.dart';
import 'widgets.dart';

class ShopScreen extends StatelessWidget {
  const ShopScreen({super.key});

  static Future<void> buyRemoveAds(BuildContext context, GameState game) async {
    final store = ServicesScope.of(context).purchases;
    final bought = await store.buyRemoveAds();
    if (bought) game.setAdsRemoved(true);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(bought ? '広告除去を購入しました' : '購入できませんでした')),
    );
  }

  static Future<void> restorePurchases(
    BuildContext context,
    GameState game,
  ) async {
    final store = ServicesScope.of(context).purchases;
    final owned = await store.restoreRemoveAds();
    if (owned) game.setAdsRemoved(true);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(owned ? '広告除去を復元しました' : '復元できる購入はありませんでした')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final game = GameScope.of(context);
    void open(GachaKind kind) =>
        Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => MiningScreen(kind: kind)));
    final adNote = game.adsRemoved ? '無料' : '広告';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScreenHeader(title: 'ショップ', gold: game.gold, chips: game.chips),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 16),
            children: [
              Text(
                '$adNoteで回す  1回 あと${game.adSinglePullsLeft}回（今日）・10連 あと${game.adTenPullsLeft}回（今週）',
                style: TextStyle(fontSize: Fs.caption, color: p.muted),
              ),
              const SizedBox(height: 12),
              _ShopItem(
                item: _Item.normal,
                title: 'ノーマルガチャ',
                subtitle: 'ゴールドか$adNoteで回す',
                onTap: () => open(GachaKind.normal),
              ),
              const SizedBox(height: 8),
              _ShopItem(
                item: _Item.rare,
                title: game.isGachaUnlocked(GachaKind.rare)
                    ? 'レアガチャ'
                    : 'レアガチャ（${GachaKind.rare.unlockFloor}F到達で解放）',
                subtitle: 'ゴールドまたはメタル1個で1回',
                onTap: () => open(GachaKind.rare),
              ),
              const SizedBox(height: 8),
              _ShopItem(
                item: _Item.parts,
                title: 'パーツショップ',
                subtitle: 'CPU・RAM・SSD・電源の購入と基板の強化',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const PartsShopScreen()),
                ),
              ),
              const SizedBox(height: 8),
              _ShopItem(
                item: _Item.adFree,
                title: game.adsRemoved ? '広告除去（購入済み）' : '広告除去',
                subtitle: game.adsRemoved
                    ? '広告バーが消え、広告の報酬を広告なしで受け取れます'
                    : '${PurchaseService.removeAdsPriceLabel}（買い切り）'
                          '広告バーを消し、広告の報酬を広告なしで受け取れます',
                onTap: game.adsRemoved
                    ? null
                    : () => buyRemoveAds(context, game),
              ),
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => restorePurchases(context, game),
                  child: const Text('購入を復元'),
                ),
              ),
              Text(
                '広告除去は同じ Apple ID／Google アカウントの「購入を復元」で戻せます。'
                'iPhone と Android の間では引き継げません。',
                style: TextStyle(fontSize: Fs.caption, color: p.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Four sprites in reading order, sharing one transparent texture.
enum _Item {
  normal(Color(0xff4aecc6)),
  rare(Color(0xffc491ff)),
  parts(Color(0xffffb455)),
  adFree(Color(0xff6abbff));

  const _Item(this.tint);
  final Color tint;
}

class _ShopItem extends StatelessWidget {
  const _ShopItem({
    required this.item,
    required this.title,
    required this.subtitle,
    this.onTap,
  });
  final _Item item;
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
                ExcludeSemantics(
                  child: SizedBox.square(
                    dimension: size,
                    child: ClipRect(
                      child: OverflowBox(
                        minWidth: size * 2,
                        maxWidth: size * 2,
                        minHeight: size * 2,
                        maxHeight: size * 2,
                        alignment: Alignment(
                          item.index.isEven ? -1 : 1,
                          item.index < 2 ? -1 : 1,
                        ),
                        child: Image.asset(
                          'assets/shop/items.webp',
                          key: Key('shop-art-${item.name}'),
                          filterQuality: FilterQuality.medium,
                        ),
                      ),
                    ),
                  ),
                ),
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
