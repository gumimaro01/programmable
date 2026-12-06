import 'package:flutter/material.dart';

import '../game/game_state.dart';
import '../game/shop.dart';
import 'widgets.dart';

/// Hardware parts shop (ハードウェアショップ).
class PartsShopScreen extends StatelessWidget {
  const PartsShopScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final game = GameScope.of(context);
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ScreenHeader(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                tooltip: '戻る',
                onPressed: () => Navigator.of(context).pop(),
              ),
              title: 'パーツショップ',
              trailing: goldText(game.gold),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Meter(
                label: '構成コスト',
                valueText: '${game.hardCost} / ${game.hardCostLimit}',
                value: game.hardCost / game.hardCostLimit,
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  for (final item in shopItems) ...[
                    _ItemRow(item: item, game: game),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item, required this.game});
  final ShopItem item;
  final GameState game;

  @override
  Widget build(BuildContext context) {
    final error = game.buyError(item);
    final bought = game.purchased.contains(item.id);
    final cost = item.hardCostLimitDelta != 0
        ? '上限 +${item.hardCostLimitDelta}'
        : 'コスト +${item.hardCostDelta}';
    return Panel(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.label,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(item.detail, style: const TextStyle(fontSize: 12)),
                Text(
                  '$cost${error != null && !bought ? ' ・ $error' : ''}',
                  style: const TextStyle(fontSize: 11, color: muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ink,
              foregroundColor: Colors.white,
            ),
            onPressed: error == null ? () => game.buy(item) : null,
            child: Text(bought ? '購入済み' : goldText(item.price)),
          ),
        ],
      ),
    );
  }
}
