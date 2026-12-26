import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../audio/sound.dart';
import '../battle/blocks.dart';
import '../game/catalog.dart';
import '../game/game_state.dart';
import '../l10n/l10n.dart';
import 'block_query.dart';
import 'chip_card.dart';
import 'widgets.dart';

/// 一括解析: pick any number of chip kinds, how many copies of each, and
/// analyze them all at once. Chips used in a program and synthesis-only
/// chips are not listed, because they cannot be analyzed.
class BulkAnalyzeScreen extends StatefulWidget {
  const BulkAnalyzeScreen({super.key});

  @override
  State<BulkAnalyzeScreen> createState() => _BulkAnalyzeScreenState();
}

class _BulkAnalyzeScreenState extends State<BulkAnalyzeScreen> {
  /// Low rarities first: those are what players clear out.
  BlockQuery _query = const BlockQuery(sort: BlockSort.rarityAsc);

  /// Copies picked per card; cards with none are left out.
  final Map<CardKind, int> _picks = {};

  void _set(CardKind c, int count) => setState(() {
    if (count <= 0) {
      _picks.remove(c);
    } else {
      _picks[c] = count;
    }
  });

  /// Picks every spare +0 copy of [cards], leaving at least one copy of
  /// each chip. Levelled chips are left alone.
  void _pickSpares(GameState game, List<CardKind> cards) => setState(() {
    for (final c in cards) {
      if (c.level > 0) continue;
      final spare = math.min(
        game.analyzable(c.type),
        game.ownedCount(c.type) - 1,
      );
      if (spare > 0) _picks[c] = spare;
    }
  });

  /// Whether the picks use up every copy of some chip.
  bool _usesLast(GameState game) {
    final byType = <BlockType, int>{};
    _picks.forEach((c, n) => byType[c.type] = (byType[c.type] ?? 0) + n);
    return byType.entries.any((e) => e.value >= game.ownedCount(e.key));
  }

  Future<void> _analyze(GameState game) async {
    final total = _picks.values.fold(0, (a, b) => a + b);
    final gain = GameState.fragmentsFor(_picks);
    final last = _usesLast(game);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('$total枚を解析しますか？', 'Analyze $total chips?')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr(
                  '${_picks.length}種類のチップがなくなり、欠片になります。',
                  '${_picks.length} kinds of chips turn into fragments.',
                ),
              ),
              const SizedBox(height: 8),
              _Gains(gain),
              if (last) ...[
                const SizedBox(height: 8),
                Text(
                  tr(
                    '最後の1枚まで解析するチップがあります。図鑑の登録は残ります。',
                    'Some chips lose their last copy. They stay in the archive.',
                  ),
                  key: const Key('bulk-last'),
                  style: TextStyle(color: ctx.pal.danger),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('キャンセル', 'Cancel')),
          ),
          FilledButton(
            key: const Key('bulk-ok'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('解析する', 'Analyze')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final done = game.analyzeMany({..._picks});
    Sound.fx(done ? Sfx.fuse : Sfx.error);
    if (!done) return;
    setState(_picks.clear);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            tr(
              '$total枚を解析しました　${_gainText(gain)}',
              'Analyzed $total chips  ${_gainText(gain)}',
            ),
          ),
        ),
      );
  }

  static String _gainText(Map<Rarity, int> gain) => [
    for (final r in Rarity.values)
      if (gain[r] case final n?) '${r.label} +$n',
  ].join('  ');

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final game = GameScope.of(context);
    final cards = [
      for (final c in _query.apply(game))
        if (game.analyzable(c.type, c.level) > 0) c,
    ];
    final total = _picks.values.fold(0, (a, b) => a + b);
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ScreenHeader(
              title: tr('一括解析', 'Bulk analysis'),
              leading: BackButton(onPressed: () => Navigator.pop(context)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: BlockQueryBar(
                  query: _query,
                  onChanged: (q) => setState(() => _query = q),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Wrap(
                children: [
                  TextButton(
                    key: const Key('bulk-spares'),
                    onPressed: cards.isEmpty
                        ? null
                        : () => _pickSpares(game, cards),
                    child: Text(tr('1枚残して余りを選択', 'Pick spares, keep one each')),
                  ),
                  TextButton(
                    key: const Key('bulk-clear'),
                    onPressed: _picks.isEmpty
                        ? null
                        : () => setState(_picks.clear),
                    child: Text(tr('選択をクリア', 'Clear')),
                  ),
                ],
              ),
            ),
            Expanded(
              child: cards.isEmpty
                  ? Center(
                      child: Text(
                        tr('解析できるチップがありません', 'No chips to analyze'),
                        style: TextStyle(color: p.muted),
                      ),
                    )
                  : LayoutBuilder(
                      builder: (_, box) => GridView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          // One list on a phone, side by side on a tablet.
                          crossAxisCount: columnsFor(
                            box.maxWidth - 32,
                            itemWidth: 340,
                            gap: 8,
                            min: 1,
                          ),
                          mainAxisExtent: 60,
                          mainAxisSpacing: 6,
                          crossAxisSpacing: 8,
                        ),
                        itemCount: cards.length,
                        itemBuilder: (_, i) => _PickRow(
                          key: Key(
                            'bulk-${cards[i].type.name}-${cards[i].level}',
                          ),
                          card: cards[i],
                          cap: game.analyzable(cards[i].type, cards[i].level),
                          count: _picks[cards[i]] ?? 0,
                          onChanged: (n) => _set(cards[i], n),
                        ),
                      ),
                    ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              decoration: BoxDecoration(
                color: p.navBar,
                border: Border(top: BorderSide(color: p.line)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_picks.isEmpty)
                    Text(
                      tr(
                        'チップをタップして選び、枚数を決めてください',
                        'Tap chips to pick them, then set how many',
                      ),
                      style: TextStyle(color: p.muted, fontSize: Fs.caption),
                    )
                  else
                    _Gains(GameState.fragmentsFor(_picks)),
                  const SizedBox(height: 8),
                  FilledButton(
                    key: const Key('bulk-analyze'),
                    style: primaryButton(),
                    onPressed: _picks.isEmpty ? null : () => _analyze(game),
                    child: Text(
                      _picks.isEmpty
                          ? tr('解析', 'Analyze')
                          : tr(
                              '${_picks.length}種類・$total枚を解析',
                              'Analyze $total (${_picks.length} kinds)',
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "C の欠片 +12" and so on, one per rarity.
class _Gains extends StatelessWidget {
  const _Gains(this.gain);
  final Map<Rarity, int> gain;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Wrap(
      key: const Key('bulk-gains'),
      spacing: 12,
      runSpacing: 2,
      children: [
        Text(tr('獲得する欠片', 'Fragments')),
        for (final r in Rarity.values)
          if (gain[r] case final n?)
            Text(
              '${r.label} +$n',
              style: TextStyle(color: p.rarity(r), fontWeight: FontWeight.bold),
            ),
      ],
    );
  }
}

/// One chip kind: tap to pick all copies or none, − / + to set the count.
class _PickRow extends StatelessWidget {
  const _PickRow({
    super.key,
    required this.card,
    required this.cap,
    required this.count,
    required this.onChanged,
  });
  final CardKind card;

  /// Copies that can be analyzed, and how many are picked.
  final int cap, count;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final on = count > 0;
    final id = '${card.type.name}-${card.level}';
    return Material(
      color: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: p.br,
        side: BorderSide(color: on ? p.accent : p.line, width: on ? 2 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          Sound.fx(Sfx.toggle);
          onChanged(on ? 0 : cap);
        },
        child: Padding(
          padding: const EdgeInsets.only(left: 10),
          child: Row(
            children: [
              ChipBadge(card.type, rank: true),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  blockName(card.type, card.level),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                key: Key('bulk-minus-$id'),
                visualDensity: VisualDensity.compact,
                tooltip: tr('減らす', 'Fewer'),
                onPressed: on ? () => onChanged(count - 1) : null,
                icon: const Icon(Icons.remove),
              ),
              SizedBox(
                width: 56,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '$count / $cap',
                    style: TextStyle(
                      color: on ? p.accent : p.muted,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              IconButton(
                key: Key('bulk-plus-$id'),
                visualDensity: VisualDensity.compact,
                tooltip: tr('増やす', 'More'),
                onPressed: count < cap ? () => onChanged(count + 1) : null,
                icon: const Icon(Icons.add),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
