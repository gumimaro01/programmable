import 'package:flutter/material.dart';

import '../battle/blocks.dart';
import '../game/catalog.dart';
import '../game/game_state.dart';
import 'program_edit_screen.dart';
import 'widgets.dart';

/// 04 コード一覧: every owned block type with count, rarity and detail.
/// Fusion (強化合成) happens here: a spare duplicate gives a card +1.
class CodeListScreen extends StatefulWidget {
  const CodeListScreen({super.key});

  @override
  State<CodeListScreen> createState() => _CodeListScreenState();
}

class _CodeListScreenState extends State<CodeListScreen> {
  BlockFilter _filter = BlockFilter.all;
  BlockType? _selected;

  @override
  Widget build(BuildContext context) {
    final game = GameScope.of(context);
    final types = [
      for (final t in BlockType.values)
        if (_filter.matches(t) && game.ownedCount(t) > 0) t,
    ];
    final selected = _selected;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScreenHeader(title: 'コード一覧', trailing: '所持 ${game.inventory.length}個'),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: FilterChips<BlockFilter>(
            options: BlockFilter.options,
            selected: _filter,
            onSelected: (f) => setState(() => _filter = f),
          ),
        ),
        Expanded(
          child: types.isEmpty
              ? const Center(
                  child: Text('コードブロックがありません', style: TextStyle(color: muted)),
                )
              : GridView.count(
                  padding: const EdgeInsets.all(16),
                  crossAxisCount: 3,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 0.85,
                  children: [
                    for (final t in types)
                      _CodeCard(
                        type: t,
                        owned: game.ownedCount(t),
                        level: game.bestLevel(t),
                        selected: t == selected,
                        onTap: () => setState(() => _selected = t),
                      ),
                  ],
                ),
        ),
        if (selected != null && game.ownedCount(selected) > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: _Detail(type: selected, game: game),
          ),
      ],
    );
  }
}

class _CodeCard extends StatelessWidget {
  const _CodeCard({
    required this.type,
    required this.owned,
    this.level = 0,
    required this.selected,
    required this.onTap,
  });

  final BlockType type;
  final int owned;
  final int level;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: selected ? track : Colors.white,
          border: Border.all(color: ink, width: selected ? 2.5 : 1.5),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Tag(blockTag(type)),
                const Spacer(),
                Text(
                  rarityOf(type).label,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const Spacer(),
            Text(
              type.label,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
            if (level > 0)
              Text(
                '+$level',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            Row(
              children: [
                Text(
                  '${gb(type.costGb)}GB',
                  style: const TextStyle(fontSize: 10, color: muted),
                ),
                const Spacer(),
                Text('x$owned', style: const TextStyle(fontSize: 11)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.type, required this.game});
  final BlockType type;
  final GameState game;

  @override
  Widget build(BuildContext context) {
    final owned = game.ownedCount(type);
    final usedBy = {
      for (final b in game.inventory)
        if (b.type == type) game.fileUsing(b.id)?.name,
    }.whereType<String>().toList();
    final copies = game.copiesOf(type);
    final target = game.fusionTarget(type);
    final material = target == null ? null : game.fusionMaterial(type, target);
    final fuseError = target == null
        ? '最大強化値（+$maxBlockLevel）です'
        : game.fuseError(target, material);
    final best = game.bestLevel(type);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                blockName(type, best),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const Spacer(),
              Text(
                '${rarityOf(type).label} ・ ${type.category.label}',
                style: const TextStyle(fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${blockDescription(type)}。コスト ${gb(type.costGb)}GB',
            style: const TextStyle(fontSize: 12),
          ),
          Text(
            '所持 $owned ・ 空き ${game.freeCount(type)}'
            '${usedBy.isEmpty ? '' : '（使用中: ${usedBy.join(', ')}）'}',
            style: const TextStyle(fontSize: 11, color: muted),
          ),
          Text(
            'カード: ${copies.map((b) => '+${b.level}').join(' / ')}'
            '　強化で効果数値 x${_factor(best)}'
            '（+$maxBlockLevelで x${_factor(maxBlockLevel)}）',
            style: const TextStyle(fontSize: 11, color: muted),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            style: secondaryButton(),
            onPressed: fuseError == null
                ? () => game.fuse(target!, material)
                : null,
            child: Text(
              target == null
                  ? '強化合成（最大 +$maxBlockLevel）'
                  : '強化合成 +${target.level} → +${target.level + 1}'
                        '（重複1枚を消費）',
            ),
          ),
          if (fuseError != null && target != null)
            Text(fuseError, style: const TextStyle(fontSize: 11, color: muted)),
        ],
      ),
    );
  }
}

String _factor(int level) {
  final v = levelFactor(level);
  return v.toStringAsFixed(1);
}
