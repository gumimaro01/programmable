import 'package:flutter/material.dart';

import '../battle/balance.dart';
import '../battle/blocks.dart';
import '../game/game_state.dart';
import '../game/parts.dart';
import '../l10n/l10n.dart';
import 'widgets.dart';

/// Something a run opened up for good. The result screen tells about each in
/// a popup of its own ([showUnlock]), so the rewards keep their place.
enum Unlock {
  /// 裏, after the first B1000 clear.
  reverse,

  /// 無限, after the first 裏B1000 clear.
  endless,

  /// The new stock, after the first dive into 裏.
  newStock,
}

typedef _Point = ({IconData icon, String title, String text});

/// Shows what [unlock] brings, until the player closes it.
Future<void> showUnlock(BuildContext context, Unlock unlock) {
  final (icon, title, points) = _content(unlock);
  return showDialog<void>(
    context: context,
    useRootNavigator: false,
    builder: (ctx) {
      final p = ctx.pal;
      return AlertDialog(
        key: Key('unlock-${unlock.name}'),
        icon: Icon(icon, color: p.accent, size: 34),
        // One line, also on a narrow phone.
        title: FittedBox(fit: BoxFit.scaleDown, child: Text(title)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final point in points)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(point.icon, color: p.accent, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              point.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              point.text,
                              style: TextStyle(
                                fontSize: Fs.body,
                                height: 1.4,
                                color: p.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        actions: [
          FilledButton(
            key: const Key('unlock-ok'),
            style: primaryButton(),
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr('閉じる', 'Close')),
          ),
        ],
      );
    },
  );
}

(IconData, String, List<_Point>) _content(Unlock unlock) => switch (unlock) {
  Unlock.reverse => (
    Icons.flip,
    tr('裏への道が開きました', 'The reverse side is open'),
    [
      (
        icon: Icons.swap_horiz,
        title: tr('裏の$maxFloor層', '$maxFloor reverse floors'),
        text: tr('ホームで表と裏を切り替え', 'Switch sides on the Home screen'),
      ),
      (
        icon: Icons.trending_up,
        title: tr('報酬とドロップがアップ', 'Better rewards and drops'),
        text: tr('その分、敵もはるかに強い', 'But far tougher enemies'),
      ),
    ],
  ),
  Unlock.endless => (
    Icons.all_inclusive,
    tr('無限への道が開きました', 'Endless is open'),
    [
      (
        icon: Icons.south,
        title: tr('終わりのないダイブ', 'A dive with no last floor'),
        text: tr('ホームから挑戦', 'Start it from the Home screen'),
      ),
      (
        icon: Icons.upgrade,
        title: tr('強化の上限アップ', 'Higher fusion levels'),
        text: tr('チップを+$maxBlockLevelより上まで', 'Chips go past +$maxBlockLevel'),
      ),
    ],
  ),
  Unlock.newStock => (
    Icons.local_shipping,
    tr('ショップに新商品が入荷しました', 'New stock is in at the Shop'),
    [
      (
        icon: Icons.sd_card,
        title: tr('新しいチップ $newChipCount種類', '$newChipCount new kinds of chips'),
        text: tr('SSR〜UR', 'SSR to UR'),
      ),
      (
        icon: Icons.auto_awesome,
        title: tr('究極ガチャ', 'Ultimate Gacha'),
        text: tr('SR〜ZR、メタル1個でも1回', 'SR to ZR, also for 1 metal'),
      ),
      (icon: Icons.memory, title: 'GPU', text: _gpuRange),
      (
        icon: Icons.diamond,
        title: tr('URの合成', 'UR synthesis'),
        text: tr(
          'ZRの欠片${GameState.synthesisCost}個で1枚',
          '${GameState.synthesisCost} ZR fragments make one',
        ),
      ),
    ],
  ),
};

/// Kinds of chips that come in with the new stock.
final int newChipCount = BlockType.values.where((t) => t.expansion).length;

/// What GPUs do, from the first to the last model: "攻撃力×1.2〜×2.0".
String get _gpuRange {
  final [first, ..., last] = [
    for (final p in shopParts)
      if (p.kind == PartKind.gpu) p.value.toStringAsFixed(1),
  ];
  return tr('攻撃力×$first〜×$last', 'Attack ×$first to ×$last');
}
