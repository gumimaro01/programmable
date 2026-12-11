import 'package:flutter/material.dart';

import '../battle/blocks.dart';
import '../game/catalog.dart';
import '../game/game_state.dart';
import 'block_query.dart';
import 'chip_card.dart';
import 'widgets.dart';

/// 04 チップ一覧: every owned chip, drawn as a cartridge, with count, rarity and detail. Each
/// block and fusion level is its own card (重撃 and 重撃 +3 are listed
/// apart). Fusion (強化合成) happens here: a spare duplicate gives a card +1.
class CodeListScreen extends StatefulWidget {
  const CodeListScreen({super.key});

  @override
  State<CodeListScreen> createState() => _CodeListScreenState();
}

class _CodeListScreenState extends State<CodeListScreen> {
  BlockQuery _query = const BlockQuery();
  CardKind? _selected;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final game = GameScope.of(context);
    final cards = _query.apply(game);
    final selected = _selected;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScreenHeader(title: 'チップ一覧', trailing: '所持 ${game.inventory.length}個'),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: BlockQueryBar(
              query: _query,
              onChanged: (q) => setState(() => _query = q),
            ),
          ),
        ),
        Expanded(
          child: cards.isEmpty
              ? Center(
                  child: Text(
                    game.cardKinds.isEmpty ? 'チップがありません' : '条件に合うチップがありません',
                    style: TextStyle(color: p.muted),
                  ),
                )
              : GridView.count(
                  padding: const EdgeInsets.all(16),
                  crossAxisCount: 3,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 0.62,
                  children: [
                    for (final c in cards)
                      ChipCard(
                        raised: true,
                        key: Key('chip-${c.type.name}-${c.level}'),
                        type: c.type,
                        count: game.ownedCountAt(c.type, c.level),
                        level: c.level,
                        selected: c == selected,
                        onTap: () => setState(() => _selected = c),
                      ),
                  ],
                ),
        ),
        if (selected != null &&
            game.ownedCountAt(selected.type, selected.level) > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: _Detail(
              type: selected.type,
              level: selected.level,
              game: game,
              // The fused copy is now a +1 card, so follow it there.
              onFuse: () {
                final err = game.fuseCard(selected.type, selected.level);
                if (err == null) {
                  setState(
                    () => _selected = (
                      type: selected.type,
                      level: selected.level + 1,
                    ),
                  );
                }
              },
            ),
          ),
      ],
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({
    required this.type,
    required this.level,
    required this.game,
    required this.onFuse,
  });
  final BlockType type;
  final int level;
  final GameState game;
  final VoidCallback onFuse;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final copies = game.copiesAt(type, level);
    final usedBy = {for (final b in copies) game.fileUsing(b.id)?.name}
        .whereType<String>()
        .toList();
    final others = [
      for (final c in game.cardKinds)
        if (c.type == type && c.level != level)
          '+${c.level} x${game.ownedCountAt(type, c.level)}',
    ];
    final target = game.cardFusionTarget(type, level);
    final material = target == null ? null : game.fusionMaterial(type, target);
    final fuseError = target == null
        ? '${blockName(type, level)}を持っていません'
        : game.fuseError(target, material);
    final maxed = level >= maxBlockLevel;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                blockName(type, level),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const Spacer(),
              Text(
                '${rarityOf(type).label} ・ ${type.category.label}',
                style: const TextStyle(fontSize: Fs.caption),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${blockDescription(type)}。コスト ${gb(type.costGb)}GB'
            '・範囲 ${blockRange(type)}',
            style: const TextStyle(fontSize: Fs.body),
          ),
          Text(
            '所持 ${copies.length} ・ 空き ${game.freeCountAt(type, level)}'
            '${usedBy.isEmpty ? '' : '（使用中: ${usedBy.join(', ')}）'}',
            style: TextStyle(fontSize: Fs.caption, color: p.muted),
          ),
          Text(
            '効果数値 x${_factor(level)}'
            '（+$maxBlockLevelで x${_factor(maxBlockLevel)}）'
            '${others.isEmpty ? '' : '　他の強化値: ${others.join(' / ')}'}',
            style: TextStyle(fontSize: Fs.caption, color: p.muted),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            style: secondaryButton(),
            onPressed: fuseError == null ? onFuse : null,
            child: Text(
              maxed
                  ? '強化合成（最大 +$maxBlockLevel）'
                  : '強化合成 +$level → +${level + 1}'
                        '（${material == null ? '重複' : '+${material.level}'}を1枚消費）',
            ),
          ),
          if (fuseError != null && !maxed)
            Text(
              fuseError,
              style: TextStyle(fontSize: Fs.caption, color: p.muted),
            ),
        ],
      ),
    );
  }
}

String _factor(int level) {
  final v = levelFactor(level);
  return v.toStringAsFixed(1);
}
