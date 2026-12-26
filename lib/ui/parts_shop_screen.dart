import 'package:flutter/material.dart';

import '../audio/sound.dart';

import '../game/game_state.dart';
import '../game/parts.dart';
import 'part_icons.dart';
import 'widgets.dart';
import 'shop_art.dart';
import '../l10n/l10n.dart';

/// Hardware parts shop (ハードウェアショップ). Bought parts go to the spare
/// parts; fit them on the カスタマイズ screen.
class PartsShopScreen extends StatefulWidget {
  const PartsShopScreen({super.key});

  @override
  State<PartsShopScreen> createState() => _PartsShopScreenState();
}

/// Kind filter for the shop list; null shows every kind.
Map<PartKind?, String> _kindOptions({required bool gpu}) => {
  null: tr('すべて', 'All'),
  PartKind.cpu: 'CPU',
  PartKind.ram: 'RAM',
  PartKind.ssd: 'SSD',
  PartKind.psu: tr('電源', 'PSU'),
  if (gpu) PartKind.gpu: 'GPU',
};

class _PartsShopScreenState extends State<PartsShopScreen> {
  PartKind? _kind;
  static final _catalog = [...shopParts]
    ..sort(
      (a, b) => a.kind == b.kind
          ? a.value.compareTo(b.value)
          : a.kind.index.compareTo(b.kind.index),
    );

  void _toast(BuildContext context, String? error, String ok) {
    Sound.fx(error == null ? Sfx.buy : Sfx.error);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(error ?? ok)));
  }

  @override
  Widget build(BuildContext context) {
    final game = GameScope.of(context);
    final next = game.nextBoard;
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ScreenHeader(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                tooltip: tr('戻る', 'Back'),
                onPressed: () => Navigator.of(context).pop(),
              ),
              title: tr('パーツショップ', 'Parts Shop'),
              gold: game.gold,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _ShopRow(
                    title: 'ATLAS Mrk-${next?.level ?? game.rig.board.level}',
                    stats: [
                      (
                        tr('スペック', 'Spec'),
                        next == null
                            ? 'MAX'
                            : 'RAM ×${next.ramSlots}  SSD ×${next.ssdSlots}'
                                  '${next.gpuSlots > 0 ? '  GPU ×${next.gpuSlots}' : ''}',
                      ),
                      ('', ''),
                      (tr('所持', 'Owned'), 'Lv${game.rig.board.level}'),
                    ],
                    price: next?.price,
                    enabled: game.upgradeBoardError() == null,
                    onBuy: () => _toast(
                      context,
                      game.upgradeBoard(),
                      tr('HARDをアップグレードしました', 'Upgraded the HARD'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  FilterChips<PartKind?>(
                    options: _kindOptions(gpu: game.expansionUnlocked),
                    selected: _kind,
                    onSelected: (k) => setState(() => _kind = k),
                  ),
                  const SizedBox(height: 8),
                  for (final spec in _catalog)
                    if ((_kind == null || spec.kind == _kind) &&
                        (!spec.expansion || game.expansionUnlocked)) ...[
                      _ShopRow(
                        spec: spec,
                        title: spec.model,
                        stats: [
                          (tr('スペック', 'Spec'), spec.label),
                          // A power supply uses no power, so the column
                          // stays empty to keep the rows aligned.
                          spec.kind == PartKind.psu
                              ? ('', '')
                              : (tr('消費電力', 'Power'), '${spec.power}W'),
                          (
                            tr('所持', 'Owned'),
                            '${game.rig.owned.where((p) => p.spec.id == spec.id).length}',
                          ),
                        ],
                        price: spec.price,
                        soldOut: game.isPartSoldOut(spec),
                        enabled: game.buyPartError(spec) == null,
                        onBuy: () => _toast(
                          context,
                          game.buyPart(spec),
                          tr('${spec.model}を購入しました', 'Bought ${spec.model}'),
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
    required this.stats,
    required this.price,
    required this.enabled,
    required this.onBuy,
    this.spec,
    this.soldOut = false,
  });
  final bool soldOut;
  final PartSpec? spec;
  final String title;
  final List<(String, String)> stats;
  final int? price;
  final bool enabled;
  final VoidCallback onBuy;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final part = spec;
    final tint = switch (part?.kind) {
      PartKind.cpu => const Color(0xff66dcff),
      PartKind.ram => const Color(0xff6bec9f),
      PartKind.ssd => const Color(0xffcc91ff),
      PartKind.gpu => const Color(0xffff7ab8),
      _ => ShopArt.parts.tint,
    };
    final accent = Color.lerp(p.ink, tint, p.dark ? 0.85 : .37)!;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Color.lerp(p.line, tint, .48)!),
        gradient: LinearGradient(
          colors: [Color.lerp(p.surface, tint, .24)!, p.surface],
          stops: const [0, .6],
        ),
      ),
      child: Row(
        children: [
          if (part == null)
            const ShopPicture(ShopArt.parts, 62)
          else
            Column(
              children: [
                PartIcon(part.kind, spec: part, size: 62),
                Row(
                  children: [
                    for (var i = 0; i < 4; i++)
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        width: 12,
                        height: 3,
                        color: i <= part.grade ? accent : p.line,
                      ),
                  ],
                ),
              ],
            ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            title,
                            style: TextStyle(
                              color: accent,
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              letterSpacing: .5,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (price != null)
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: tint,
                            foregroundColor: const Color(0xff101923),
                            minimumSize: const Size(0, 36),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: enabled ? onBuy : null,
                          child: soldOut
                              ? Text(
                                  tr('購入済み', 'Bought'),
                                  key: Key('bought-${part?.id}'),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                )
                              : PriceLabel(
                                  price!,
                                  key: Key('buy-${part?.id ?? "board"}'),
                                ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    // Spec, power (blank for the HARD and a PSU), owned.
                    for (final (i, (label, value)) in stats.indexed)
                      Expanded(
                        flex: i == 0
                            ? 5
                            : i == 2
                            ? 2
                            : 3,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                label,
                                style: TextStyle(color: p.muted, fontSize: 11),
                              ),
                            ),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                value,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
