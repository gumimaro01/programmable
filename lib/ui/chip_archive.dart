import 'package:flutter/material.dart';

import '../audio/sound.dart';

import 'guide.dart';

import '../battle/blocks.dart';
import '../game/catalog.dart';
import '../game/game_state.dart';
import 'chip_card.dart';
import 'widgets.dart';
import '../l10n/l10n.dart';

class CategoryBar extends StatelessWidget {
  const CategoryBar(this.category, {super.key, required this.count});
  final BlockCategory category;
  final int count;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final tint = p.category(category);
    final name = switch (category) {
      BlockCategory.attack => tr(category.label, 'ATK  /  Attack'),
      BlockCategory.special => tr(category.label, 'SP  /  Special'),
      BlockCategory.mod => tr(category.label, 'MOD  /  Support'),
    };
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 10),
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: tint, width: 3)),
        gradient: LinearGradient(
          colors: [tint.withValues(alpha: .17), tint.withValues(alpha: .025)],
        ),
      ),
      child: Row(
        children: [
          Text(
            name,
            style: TextStyle(
              color: tint,
              fontWeight: FontWeight.bold,
              fontSize: 13,
              letterSpacing: 1,
            ),
          ),
          const Spacer(),
          Text(
            '$count',
            style: TextStyle(color: p.ink, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}

/// Asks how many copies of [type] at [level] to analyze, and does it.
/// Returns whether any were analyzed.
Future<bool> analyzeDialog(
  BuildContext context,
  GameState game,
  BlockType type,
  int level,
) async {
  final cap = game.analyzable(type, level);
  if (cap == 0) return false;
  final name = blockName(type, level);
  final per = GameState.fragmentsPerChip(level);
  final owned = game.ownedCount(type);
  var count = 1;
  final ok = await showDialog<bool>(
    // Stays inside the tutorial's screens, under its guide.
    useRootNavigator: false,
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (_, update) => AlertDialog(
        title: Text(tr('$nameを解析', 'Analyze $name')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                tr(
                  '解析したチップはなくなり、1枚につき欠片$per個になります。\n同レアの欠片${GameState.copyCost}個で図鑑から1枚複製できます。',
                  'Analyzed chips are gone. Each gives $per fragment${per == 1 ? '' : 's'}.\n${GameState.copyCost} fragments of the same rarity copy one chip from the archive.',
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    onPressed: count > 1 ? () => update(() => count--) : null,
                    icon: const Icon(Icons.remove),
                  ),
                  Text(tr('$count / $cap 枚', '$count / $cap')),
                  IconButton(
                    onPressed: count < cap ? () => update(() => count++) : null,
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
              if (cap > 1)
                TextButton(
                  onPressed: () => update(() => count = cap),
                  child: Text(tr('最大', 'Max')),
                ),
              if (count == owned)
                Text(
                  tr(
                    '最後の1枚まで解析します。図鑑の登録は残ります。',
                    'This uses your last copy. It stays in the archive.',
                  ),
                  key: const Key('analyze-last'),
                  style: TextStyle(color: context.pal.danger),
                ),
              Text(
                tr(
                  '${type.rarity.label}の欠片  +${count * per}',
                  '${type.rarity.label} fragments  +${count * per}',
                ),
                style: TextStyle(
                  color: context.pal.accent,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('キャンセル', 'Cancel')),
          ),
          FilledButton(
            key: const Key('analyze-ok'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('$count枚を解析', 'Analyze $count')),
          ),
        ],
      ),
    ),
  );
  if (ok != true || !context.mounted) return false;
  final success = game.analyzeChips(type, count, level);
  Sound.fx(success ? Sfx.fuse : Sfx.error);
  if (!success) return false;
  PracticeScope.done(context, 'analyze-ok');
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          tr(
            '${type.rarity.label}の欠片を${count * per}個獲得　所持 ${game.fragments(type.rarity)}個',
            'Got ${count * per} ${type.rarity.label} fragments  (own ${game.fragments(type.rarity)})',
          ),
        ),
      ),
    );
  return true;
}

class ChipArchive extends StatelessWidget {
  const ChipArchive({super.key});
  static String _number(GameState game, BlockType t) =>
      '${game.archiveNo(t)}'.padLeft(3, '0');
  Future<void> _detail(
    BuildContext context,
    GameState game,
    BlockType type,
  ) async {
    final r = type.rarity;
    final balance = game.fragments(r);
    final copy = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => SingleChildScrollView(
        padding: const EdgeInsets.all(14),
        child: BlockDetailBody(
          type: type,
          owned: game.ownedCount(type),
          onClose: () => Navigator.pop(ctx),
          footer: !game.fragmentTiers.contains(type.rarity)
              ? Text(
                  tr('合成限定', 'Synthesis only'),
                  style: TextStyle(color: Colors.white),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      tr(
                        '${r.label}の欠片  $balance / ${GameState.copyCost}個',
                        '${r.label} fragments  $balance / ${GameState.copyCost}',
                      ),
                      style: const TextStyle(color: Colors.white),
                    ),
                    const SizedBox(height: 6),
                    FilledButton(
                      onPressed: balance >= GameState.copyCost
                          ? () => Navigator.pop(ctx, true)
                          : null,
                      style: FilledButton.styleFrom(
                        disabledForegroundColor: Colors.white60,
                        disabledBackgroundColor: Colors.white12,
                      ),
                      child: Text(
                        tr(
                          '欠片${GameState.copyCost}個で複製',
                          'Copy for ${GameState.copyCost} fragments',
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
    if (copy != true || !context.mounted) return;
    final copied = game.duplicateChip(type);
    Sound.fx(copied ? Sfx.reward : Sfx.error);
    if (copied) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              tr('${type.label}を1枚複製しました', 'Copied one ${type.label}'),
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final game = GameScope.of(context);
    final p = context.pal;
    final entries = game.archiveEntries;
    final groups = {
      for (final category in BlockCategory.values)
        category: entries.where((b) => b.category == category).toList(),
    };
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ScreenHeader(
              title: tr('チップ図鑑', 'Chip Archive'),
              help: [
                Tip(
                  'archive-progress',
                  tr('登録状況', 'Registered'),
                  tr(
                    '通常チップは未入手の間、番号だけが見えます。登録したチップをタップすると能力を確認できます。',
                    'Chips you have not found show only their number. Tap a registered chip to see what it does.',
                  ),
                ),
                Tip(
                  'fragments',
                  tr('所持欠片', 'Fragments'),
                  tr(
                    '登録したチップは、同じランクの欠片5個で複製できます。詳細に「合成限定」と出るチップは複製できません。',
                    'Registered chips can be copied with 5 fragments of the same rank. Chips marked "Synthesis only" cannot be copied.',
                  ),
                ),
              ],
              trailing: '${game.discoveredCount} / ${entries.length}',
              leading: BackButton(onPressed: () => Navigator.pop(context)),
            ),
            LinearProgressIndicator(
              key: const Key('archive-progress'),
              value: game.discoveredCount / entries.length,
              minHeight: 3,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
              child: Text(
                tr(
                  '一覧でチップを解析すると、同レアの欠片${GameState.copyCost}個で登録済みのチップを複製できます。',
                  'Analyze chips on the chip list, then use ${GameState.copyCost} fragments of the same rarity to copy a registered chip.',
                ),
                style: TextStyle(fontSize: 12, color: p.ink),
              ),
            ),
            Row(
              key: const Key('fragments'),
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (final r in game.fragmentTiers)
                  Column(
                    children: [
                      Text(
                        r.label,
                        style: TextStyle(
                          color: p.rarity(r),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text('${game.fragments(r)}'),
                    ],
                  ),
              ],
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) => CustomScrollView(
                  slivers: [
                    for (final category in BlockCategory.values) ...[
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        sliver: SliverToBoxAdapter(
                          child: CategoryBar(
                            category,
                            count: groups[category]!.length,
                          ),
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        sliver: SliverGrid.builder(
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: columnsFor(
                                  box.maxWidth - 20,
                                  itemWidth: chipCardWidth,
                                  gap: 6,
                                  min: 4,
                                ),
                                mainAxisSpacing: 8,
                                crossAxisSpacing: 6,
                                childAspectRatio: .59,
                              ),
                          itemCount: groups[category]!.length,
                          itemBuilder: (ctx, i) {
                            final type = groups[category]![i];
                            final id = _number(game, type);
                            if (!game.discovered(type)) {
                              return Container(
                                key: Key('unknown-$id'),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: p.surface,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: p.line),
                                ),
                                child: Text(
                                  'No.$id',
                                  style: TextStyle(
                                    color: p.muted,
                                    fontSize: 12,
                                  ),
                                ),
                              );
                            }
                            return Column(
                              children: [
                                Text(
                                  'No.$id',
                                  style: TextStyle(
                                    color: p.muted,
                                    fontSize: 11,
                                  ),
                                ),
                                Expanded(
                                  child: ChipCard(
                                    key: Key('registered-$id'),
                                    type: type,
                                    raised: true,
                                    onTap: () => _detail(ctx, game, type),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
