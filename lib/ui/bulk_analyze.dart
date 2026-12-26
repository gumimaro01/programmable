import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../battle/blocks.dart';
import '../game/game_state.dart';
import '../l10n/l10n.dart';
import 'hold_repeat.dart';
import 'widgets.dart';

/// 一括解析: copies picked per card on the chip list. Cards with none picked
/// are left out. The chips used in a program and the synthesis-only ones
/// cannot be picked ([GameState.analyzable]).
class BulkPicks {
  final Map<CardKind, int> _counts = {};
  Map<CardKind, int> get counts => Map.unmodifiable(_counts);

  int operator [](CardKind c) => _counts[c] ?? 0;
  bool get isEmpty => _counts.isEmpty;

  /// Kinds and copies picked, and the fragments they turn into.
  int get kinds => _counts.length;
  int get total => _counts.values.fold(0, (a, b) => a + b);
  Map<Rarity, int> get gain => GameState.fragmentsFor(_counts);

  void set(CardKind c, int count) {
    if (count <= 0) {
      _counts.remove(c);
    } else {
      _counts[c] = count;
    }
  }

  void clear() => _counts.clear();

  /// Picks [c]: every copy that can go, but one copy of the chip is left if
  /// there is more than one. The player can still add it with +.
  void pick(GameState game, CardKind c) {
    final cap = game.analyzable(c.type, c.level);
    final all = cap == game.ownedCount(c.type);
    set(c, all && cap > 1 ? cap - 1 : cap);
  }

  /// Picks every spare +0 copy of [cards], leaving at least one copy of
  /// each chip. Levelled chips are left alone.
  void pickSpares(GameState game, Iterable<CardKind> cards) {
    for (final c in cards) {
      if (c.level > 0) continue;
      final spare = math.min(
        game.analyzable(c.type),
        game.ownedCount(c.type) - 1,
      );
      if (spare > 0) _counts[c] = spare;
    }
  }

  /// Whether the picks use up every copy of some chip.
  bool usesLast(GameState game) {
    final byType = <BlockType, int>{};
    _counts.forEach((c, n) => byType[c.type] = (byType[c.type] ?? 0) + n);
    return byType.entries.any((e) => e.value >= game.ownedCount(e.key));
  }
}

/// "C +12  UC +3", one per rarity.
String gainText(Map<Rarity, int> gain) => [
  for (final r in Rarity.values)
    if (gain[r] case final n?) '${r.label} +${withCommas(n)}',
].join('  ');

/// Asks before the picks are gone for good. True with 決定.
Future<bool> confirmBulkAnalyze(
  BuildContext context,
  GameState game,
  BulkPicks picks,
) async {
  final ok = await showDialog<bool>(
    context: context,
    useRootNavigator: false,
    builder: (ctx) => AlertDialog(
      key: const Key('bulk-confirm'),
      title: Text(
        tr('${picks.total}枚を解析しますか？', 'Analyze ${picks.total} chips?'),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tr(
                '選んだ${picks.kinds}種類・${picks.total}枚のチップがなくなり、欠片になります。',
                '${picks.total} chips of ${picks.kinds} kinds turn into fragments.',
              ),
            ),
            const SizedBox(height: 8),
            _Gains(picks.gain),
            if (picks.usesLast(game)) ...[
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
          child: Text(tr('決定', 'Confirm')),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// The bar under the chip list while chips are being picked: what they turn
/// into and 解析, once there is something to analyze.
class BulkAnalyzeBar extends StatelessWidget {
  const BulkAnalyzeBar({
    super.key,
    required this.picks,
    required this.onAnalyze,
  });
  final BulkPicks picks;
  final VoidCallback onAnalyze;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      decoration: BoxDecoration(
        color: p.navBar,
        border: Border(top: BorderSide(color: p.line)),
      ),
      child: picks.isEmpty
          ? Text(
              tr('解析するチップをタップして選んでください', 'Tap the chips to analyze'),
              textAlign: TextAlign.center,
              style: TextStyle(color: p.muted, fontSize: Fs.caption),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                _Gains(picks.gain),
                const SizedBox(height: 6),
                FilledButton(
                  key: const Key('bulk-go'),
                  style: primaryButton(),
                  onPressed: onAnalyze,
                  child: Text(
                    tr(
                      '解析（${picks.kinds}種類・${picks.total}枚）',
                      'Analyze ${picks.total} (${picks.kinds} kinds)',
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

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
              '${r.label} +${withCommas(n)}',
              style: TextStyle(color: p.rarity(r), fontWeight: FontWeight.bold),
            ),
      ],
    );
  }
}

/// − count + along the bottom of a picked chip card, under its name.
class PickStepper extends StatelessWidget {
  const PickStepper({
    super.key,
    required this.id,
    required this.count,
    required this.cap,
    required this.onChanged,
  });

  /// Tells the buttons of the cards apart ("bulk-minus-$id").
  final String id;

  /// Copies picked, and how many can be.
  final int count, cap;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xff65ffdc);
    Widget button(String name, IconData icon, String label, int? to) =>
        Expanded(
          child: Semantics(
            button: true,
            label: label,
            child: HoldRepeat(
              key: Key('bulk-$name-$id'),
              onStep: to == null ? null : () => onChanged(to),
              child: Center(
                child: Icon(
                  icon,
                  size: 24,
                  color: to == null ? Colors.white24 : Colors.white,
                ),
              ),
            ),
          ),
        );
    Widget number(String text, double size, {Key? key}) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        text,
        key: key,
        style: TextStyle(
          color: accent,
          fontSize: size,
          height: 1.15,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        height: 42,
        margin: const EdgeInsets.all(2.5),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: const Color(0xf5071018),
          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(6)),
          border: Border.all(color: accent, width: 1.2),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            button(
              'minus',
              Icons.remove,
              tr('減らす', 'Fewer'),
              // Down to 0, which drops the card from the picks.
              count > 0 ? count - 1 : null,
            ),
            SizedBox(
              width: 24,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  number('$count', 17, key: Key('bulk-count-$id')),
                  number('/$cap', 10),
                ],
              ),
            ),
            button(
              'plus',
              Icons.add,
              tr('増やす', 'More'),
              count < cap ? count + 1 : null,
            ),
          ],
        ),
      ),
    );
  }
}
