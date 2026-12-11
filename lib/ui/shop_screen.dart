import 'package:flutter/material.dart';

import '../game/game_state.dart';
import '../services/purchase_service.dart';
import '../services/services.dart';
import 'mining_screen.dart';
import 'widgets.dart';

/// ショップ tab (replaces the old ガチャ tab): normal gacha, rare gacha and
/// ad removal, top to bottom (spec on Notion, 5.8). Parts are still sold
/// on the customize screen.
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
        ScreenHeader(
          title: 'ショップ',
          trailing: '${goldText(game.gold)}  ${chipText(game.chips)}',
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                '$adNoteで回せるノーマルガチャ：1回 あと${game.adSinglePullsLeft}回（今日）'
                ' ／ 10連 あと${game.adTenPullsLeft}回（今週）',
                style: TextStyle(fontSize: Fs.caption, color: p.muted),
              ),
              const SizedBox(height: 12),
              _ShopItem(
                title: 'ノーマルガチャ',
                subtitle: 'ゴールドか$adNoteで回す',
                onTap: () => open(GachaKind.normal),
              ),
              const SizedBox(height: 8),
              _ShopItem(
                title: game.isGachaUnlocked(GachaKind.rare)
                    ? 'レアガチャ'
                    : 'レアガチャ（${GachaKind.rare.unlockFloor}F到達で解放）',
                subtitle: 'ゴールドかチップで回す（チップ1個で1回）',
                onTap: () => open(GachaKind.rare),
              ),
              const SizedBox(height: 8),
              _ShopItem(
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

class _ShopItem extends StatelessWidget {
  const _ShopItem({required this.title, required this.subtitle, this.onTap});

  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return InkWell(
      onTap: onTap,
      borderRadius: p.br,
      child: Panel(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: Fs.caption, color: p.muted),
                  ),
                ],
              ),
            ),
            if (onTap != null) const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}
