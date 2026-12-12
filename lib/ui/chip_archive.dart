import 'package:flutter/material.dart';

import '../audio/sound.dart';

import 'guide.dart';

import '../battle/blocks.dart';
import '../game/game_state.dart';
import 'chip_card.dart';
import 'widgets.dart';

class CategoryBar extends StatelessWidget {
  const CategoryBar(this.category, {super.key, required this.count});
  final BlockCategory category;
  final int count;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final tint = p.category(category);
    final name = switch (category) {
      BlockCategory.attack => 'ATK  /  攻撃',
      BlockCategory.special => 'SP  /  必殺',
      BlockCategory.mod => 'MOD  /  補助',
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

Future<void> analyzeDialog(
  BuildContext context,
  GameState game,
  BlockType type,
) async {
  final cap = game.analyzable(type);
  if (cap == 0) return;
  var count = 1;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (_, update) => AlertDialog(
        title: Text('${type.label}を解析'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '未使用・未強化の重複分が対象です。解析したチップはなくなります。\n同レアの欠片${GameState.copyCost}個で図鑑から1枚複製できます。',
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    onPressed: count > 1 ? () => update(() => count--) : null,
                    icon: const Icon(Icons.remove),
                  ),
                  Text('$count / $cap 枚'),
                  IconButton(
                    onPressed: count < cap ? () => update(() => count++) : null,
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
              if (cap > 1)
                TextButton(
                  onPressed: () => update(() => count = cap),
                  child: const Text('最大'),
                ),
              Text(
                '${type.rarity.label}の欠片  +$count',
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
            child: const Text('キャンセル'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('$count枚を解析'),
          ),
        ],
      ),
    ),
  );
  if (ok != true || !context.mounted) return;
  final success = game.analyzeChips(type, count);
  Sound.fx(success ? Sfx.fuse : Sfx.error);
  if (!success) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          '${type.rarity.label}の欠片を$count個獲得　所持 ${game.fragments(type.rarity)}個',
        ),
      ),
    );
}

class ChipArchive extends StatelessWidget {
  const ChipArchive({super.key});
  String number(BlockType t) => '${t.index + 1}'.padLeft(3, '0');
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
          footer: type.secret
              ? const Text('合成限定', style: TextStyle(color: Colors.white))
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${r.label}の欠片  $balance / ${GameState.copyCost}個',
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
                      child: Text('欠片${GameState.copyCost}個で複製'),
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
        ..showSnackBar(SnackBar(content: Text('${type.label}を1枚複製しました')));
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
              title: 'チップ図鑑',
              help: const [
                Tip(
                  'archive-progress',
                  '登録状況',
                  '通常チップは未入手の間、番号だけが見えます。登録したチップをタップすると能力を確認できます。',
                ),
                Tip(
                  'fragments',
                  '所持欠片',
                  '通常チップは同じランクの欠片5個で複製できます。合成限定チップは複製できません。',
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
                '一覧で重複チップを解析すると、同レアの欠片${GameState.copyCost}個で登録済みの通常チップを複製できます。',
                style: TextStyle(fontSize: 12, color: p.ink),
              ),
            ),
            Row(
              key: const Key('fragments'),
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (final r in Rarity.publicTiers)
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
              child: CustomScrollView(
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
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 4,
                              mainAxisSpacing: 8,
                              crossAxisSpacing: 6,
                              childAspectRatio: .59,
                            ),
                        itemCount: groups[category]!.length,
                        itemBuilder: (ctx, i) {
                          final type = groups[category]![i];
                          final id = number(type);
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
                                style: TextStyle(color: p.muted, fontSize: 12),
                              ),
                            );
                          }
                          return Column(
                            children: [
                              Text(
                                'No.$id',
                                style: TextStyle(color: p.muted, fontSize: 11),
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
          ],
        ),
      ),
    );
  }
}
