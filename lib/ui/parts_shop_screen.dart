import 'package:flutter/material.dart';

import '../game/game_state.dart';
import '../game/parts.dart';
import 'part_icons.dart';
import 'widgets.dart';

/// Hardware parts shop (ハードウェアショップ). Bought parts go to the spare
/// parts; fit them on the カスタマイズ screen.
class PartsShopScreen extends StatefulWidget {
  const PartsShopScreen({super.key});

  @override
  State<PartsShopScreen> createState() => _PartsShopScreenState();
}

/// Kind filter for the shop list; null shows every kind.
const _kindOptions = <PartKind?, String>{
  null: 'すべて',
  PartKind.cpu: 'CPU',
  PartKind.ram: 'RAM',
  PartKind.ssd: 'SSD',
  PartKind.psu: '電源',
};

class _PartsShopScreenState extends State<PartsShopScreen> {
  PartKind? _kind;

  void _toast(BuildContext context, String? error, String ok) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(error ?? ok)));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final game = GameScope.of(context);
    final next = game.rig.nextBoard;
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
              gold: game.gold,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    '買ったパーツはカスタマイズ画面で装着します',
                    style: TextStyle(fontSize: Fs.caption, color: p.muted),
                  ),
                  const SizedBox(height: 8),
                  _ShopRow(
                    title: next == null
                        ? 'HARD Lv${game.rig.board.level}（最大）'
                        : 'HARD Lv${next.level}',
                    detail: next == null
                        ? 'これ以上アップグレードできません'
                        : 'RAM ${next.ramSlots}枚 ・ SSD ${next.ssdSlots}枚まで',
                    note: 'すぐに反映',
                    price: next?.price,
                    enabled: game.upgradeBoardError() == null,
                    onBuy: () => _toast(
                      context,
                      game.upgradeBoard(),
                      'HARDをアップグレードしました',
                    ),
                  ),
                  const SizedBox(height: 8),
                  FilterChips<PartKind?>(
                    options: _kindOptions,
                    selected: _kind,
                    onSelected: (k) => setState(() => _kind = k),
                  ),
                  const SizedBox(height: 8),
                  for (final spec in shopParts)
                    if (_kind == null || spec.kind == _kind) ...[
                      _ShopRow(
                        kind: spec.kind,
                        title: spec.title,
                        detail: spec.detail,
                        note:
                            '${spec.powerText} ・ 所持 ${game.rig.owned.where((p) => p.spec.id == spec.id).length}',
                        price: spec.price,
                        enabled: game.buyPartError(spec) == null,
                        onBuy: () => _toast(
                          context,
                          game.buyPart(spec),
                          '${spec.label}を購入しました',
                        ),
                      ),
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

class _ShopRow extends StatelessWidget {
  const _ShopRow({
    required this.title,
    required this.detail,
    required this.note,
    required this.price,
    required this.enabled,
    required this.onBuy,
    this.kind,
  });

  /// Part kind for the picture on the left; none for the HARD upgrade.
  final PartKind? kind;
  final String title;
  final String detail;
  final String note;
  final int? price;
  final bool enabled;
  final VoidCallback onBuy;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Panel(
      child: Row(
        children: [
          if (kind case final k?) ...[
            Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFF0B1016),
                borderRadius: BorderRadius.circular(8),
              ),
              child: PartIcon(k, size: 44),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(detail, style: const TextStyle(fontSize: Fs.body)),
                Text(
                  note,
                  style: TextStyle(fontSize: Fs.caption, color: p.muted),
                ),
              ],
            ),
          ),
          if (price != null) ...[
            const SizedBox(width: 8),
            FilledButton(
              onPressed: enabled ? onBuy : null,
              child: Text(goldText(price!)),
            ),
          ],
        ],
      ),
    );
  }
}
