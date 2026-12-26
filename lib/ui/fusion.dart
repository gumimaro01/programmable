import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../battle/blocks.dart';
import '../game/catalog.dart';
import '../game/game_state.dart';
import '../l10n/l10n.dart';
import '../l10n/numbers.dart';
import 'chip_card.dart';
import 'hold_repeat.dart';
import 'theme.dart';

const _gain = Color(0xff65ffdc);

/// 強化合成, step 1: how many duplicates to use on [type] +[level], what that
/// changes and what it uses up. The number of duplicates when the player
/// confirms with 強化する, null otherwise.
Future<int?> confirmFusion(
  BuildContext context,
  GameState game,
  BlockType type,
  int level,
) => showDialog<int>(
  // Stays inside the tutorial's screens, under its guide.
  useRootNavigator: false,
  context: context,
  builder: (_) => _FusionPreview(
    type: type,
    level: level,
    owned: game.ownedCount(type),
    materials: game.cardFusionLevels(type, level),
  ),
);

class _FusionPreview extends StatefulWidget {
  const _FusionPreview({
    required this.type,
    required this.level,
    required this.owned,
    required this.materials,
  });
  final BlockType type;
  final int level, owned;

  /// Levels of the copies that can be used up, in the order they are.
  final List<int> materials;

  @override
  State<_FusionPreview> createState() => _FusionPreviewState();
}

class _FusionPreviewState extends State<_FusionPreview> {
  /// Copies to use up. Each gives +1.
  int _count = 1;

  void _set(int count) => setState(() => _count = count);

  /// What 最大 picks: every +0 copy, or all of them if there is none. The
  /// ones already leveled up go only if the player asks for them with +.
  int get _most {
    final plain = widget.materials.where((l) => l == 0).length;
    return plain > 0 ? plain : widget.materials.length;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final _FusionPreview(:type, :level, :owned, :materials) = widget;
    final spent = materials.take(_count);
    final byLevel = <int, int>{};
    for (final l in spent) {
      byLevel[l] = (byLevel[l] ?? 0) + 1;
    }
    return AlertDialog(
      key: const Key('fusion-preview'),
      title: Text(tr('強化合成', 'Level up')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _card(type, level),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Icon(Icons.arrow_forward, color: p.accent),
                  ),
                  _card(type, level + _count),
                ],
              ),
            ),
            if (materials.length > 1) ...[
              const SizedBox(height: 10),
              _CountPicker(
                count: _count,
                cap: materials.length,
                most: _most,
                onChanged: _set,
              ),
            ],
            const SizedBox(height: 14),
            _Changes(
              type,
              level,
              by: _count,
              ink: p.ink,
              muted: p.muted,
              gain: p.accent,
            ),
            const Divider(height: 20),
            for (final MapEntry(key: l, value: n) in byLevel.entries)
              _Line(
                l == byLevel.keys.first ? tr('消費する素材', 'Material used') : '',
                after: tr(
                  '${blockName(type, l)}　$n枚',
                  '${blockName(type, l)} x$n',
                ),
                ink: p.ink,
                muted: p.muted,
              ),
            _Line(
              tr('所持枚数', 'Owned'),
              before: tr('$owned枚', '$owned'),
              after: tr('${owned - _count}枚', '${owned - _count}'),
              ink: p.ink,
              muted: p.muted,
            ),
            // One copy gives +1 whatever its own level is.
            if (spent.any((l) => l > 0))
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  tr(
                    '強化済みのチップも素材になります。素材1枚につき+1です。',
                    'This uses up chips that are leveled up. Each one still gives +1.',
                  ),
                  key: const Key('fusion-warning'),
                  style: TextStyle(color: p.danger, fontSize: Fs.body),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(tr('キャンセル', 'Cancel')),
        ),
        FilledButton(
          key: const Key('fuse-ok'),
          onPressed: () => Navigator.pop(context, _count),
          child: Text(tr('強化する', 'Level up')),
        ),
      ],
    );
  }
}

/// − 3 / 12枚 + and 最大: how many duplicates to use at once.
class _CountPicker extends StatelessWidget {
  const _CountPicker({
    required this.count,
    required this.cap,
    required this.most,
    required this.onChanged,
  });

  /// Copies to use, how many there are, and what 最大 picks.
  final int count, cap, most;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    Widget button(String name, IconData icon, String label, int? to) =>
        Semantics(
          button: true,
          label: label,
          child: HoldRepeat(
            key: Key('fuse-$name'),
            onStep: to == null ? null : () => onChanged(to),
            child: Container(
              width: 44,
              height: 40,
              decoration: BoxDecoration(
                border: Border.all(color: to == null ? p.line : p.accent),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: to == null ? p.line : p.accent),
            ),
          ),
        );
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          button(
            'minus',
            Icons.remove,
            tr('減らす', 'Fewer'),
            count > 1 ? count - 1 : null,
          ),
          SizedBox(
            width: 92,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                tr('$count / $cap枚', '$count / $cap'),
                key: const Key('fuse-count'),
                style: const TextStyle(
                  fontSize: Fs.title,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          button(
            'plus',
            Icons.add,
            tr('増やす', 'More'),
            count < cap ? count + 1 : null,
          ),
          const SizedBox(width: 6),
          TextButton(
            key: const Key('fuse-most'),
            onPressed: count == most ? null : () => onChanged(most),
            child: Text(tr('最大', 'Max')),
          ),
        ],
      ),
    );
  }
}

/// 強化合成, step 2: plays the fusion of [type] from +[level] with [count]
/// duplicates and then shows the result until it is tapped. Call it after
/// the fusion is done.
Future<void> showFusionResult(
  BuildContext context,
  GameState game,
  BlockType type,
  int level, [
  int count = 1,
]) => showGeneralDialog<void>(
  useRootNavigator: false,
  context: context,
  barrierColor: const Color(0xf0060b16),
  transitionDuration: const Duration(milliseconds: 150),
  transitionBuilder: (_, animation, _, child) =>
      FadeTransition(opacity: animation, child: child),
  pageBuilder: (_, _, _) => _FusionResult(
    type: type,
    level: level,
    count: count,
    owned: game.ownedCount(type),
    cap: game.levelCapOf(type),
    materials: game.cardFusionMaterials(type, level + count),
  ),
);

Widget _card(BlockType type, int level, {double width = 88}) => SizedBox(
  width: width,
  height: width / .68,
  child: ChipCard(type: type, level: level, raised: true),
);

class _FusionResult extends StatefulWidget {
  const _FusionResult({
    required this.type,
    required this.level,
    required this.count,
    required this.owned,
    required this.cap,
    required this.materials,
  });
  final BlockType type;

  /// The level before the fusion, the duplicates used up, and the highest
  /// level there is.
  final int level, count, cap;

  /// Copies left, and how many of them can go into the next fusion.
  final int owned, materials;

  @override
  State<_FusionResult> createState() => _FusionResultState();
}

class _FusionResultState extends State<_FusionResult>
    with SingleTickerProviderStateMixin {
  /// When the material meets the chip: the hit in [Sfx.fuse] (0.45 s).
  static const _hit = .33;
  late final _play = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1350),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_play.value > 0) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _play.value = 1;
    } else {
      _play.forward();
    }
  }

  @override
  void dispose() {
    _play.dispose();
    super.dispose();
  }

  /// The first tap skips the animation, the next one closes the result.
  void _tap() {
    if (_play.isCompleted) {
      // A second tap during the fade-out must not close the screen below.
      if (ModalRoute.of(context)!.isCurrent) Navigator.pop(context);
    } else {
      _play.value = 1;
    }
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    key: const Key('fusion-result'),
    behavior: HitTestBehavior.opaque,
    onTap: _tap,
    child: Material(
      color: Colors.transparent,
      child: SafeArea(
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: 320,
              child: AnimatedBuilder(
                animation: _play,
                builder: (_, _) => _frame(context, _play.value),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _frame(BuildContext context, double t) {
    final type = widget.type;
    final next = widget.level + widget.count;
    final color = context.pal.rarity(type.rarity);
    final approach = Curves.easeInCubic.transform((t / _hit).clamp(0, 1));
    final after = ((t - _hit) / (1 - _hit)).clamp(0.0, 1.0);
    final merged = t >= _hit;
    final flash = merged ? 1 - Curves.easeOut.transform(after) : 0.0;
    final text = ((after - .35) / .45).clamp(0.0, 1.0);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Opacity(
          opacity: text,
          child: Text(
            tr('強化成功', 'Level up complete'),
            style: const TextStyle(
              color: _gain,
              fontSize: Fs.heading,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        SizedBox(
          width: 320,
          height: 250,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 250,
                height: 250,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      color.withValues(alpha: .25 + .35 * approach),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
              // The ring that spreads from the hit.
              if (merged && after < 1)
                Container(
                  width: 120 + 130 * Curves.easeOut.transform(after),
                  height: 120 + 130 * Curves.easeOut.transform(after),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 1 - after),
                      width: 3,
                    ),
                  ),
                ),
              // Sparks fly out behind the chip.
              if (merged && after < 1)
                for (var i = 0; i < 10; i++)
                  Transform.translate(
                    offset: Offset.fromDirection(
                      i * math.pi / 5 + .3,
                      50 + 80 * Curves.easeOut.transform(after),
                    ),
                    child: Icon(
                      Icons.keyboard_arrow_up,
                      size: 22,
                      color: _gain.withValues(alpha: 1 - after),
                    ),
                  ),
              Transform.scale(
                scale: 1 + .18 * flash,
                child: _card(type, merged ? next : widget.level, width: 118),
              ),
              // The duplicates fly in from all sides, a few of them at most.
              if (!merged)
                for (var i = 0; i < math.min(widget.count, 5); i++)
                  Transform.translate(
                    offset: Offset.fromDirection(
                      i * 2 * math.pi / math.min(widget.count, 5),
                      150 * (1 - approach),
                    ),
                    child: Opacity(
                      opacity: 1 - approach * .5,
                      child: _card(type, 0, width: 78),
                    ),
                  ),
              if (flash > 0)
                Container(
                  width: 250,
                  height: 250,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        Colors.white.withValues(alpha: flash),
                        Colors.white.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        Opacity(
          opacity: text,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 320,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    blockName(type, next),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: Fs.title,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xff141f2b),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: color),
                ),
                child: Column(
                  children: [
                    _Changes(
                      type,
                      widget.level,
                      by: widget.count,
                      ink: Colors.white,
                      muted: const Color(0xffb4c3d4),
                      gain: _gain,
                    ),
                    const Divider(height: 18, color: Colors.white24),
                    _Line(
                      tr('残りの所持枚数', 'Copies left'),
                      after: tr('${widget.owned}枚', '${widget.owned}'),
                      ink: Colors.white,
                      muted: const Color(0xffb4c3d4),
                    ),
                    _Line(
                      tr('次の強化', 'Next level-up'),
                      after: next >= widget.cap
                          ? tr('最大まで強化済み', 'Max level reached')
                          : widget.materials == 0
                          ? tr('素材なし', 'No material')
                          : tr(
                              '素材 ${widget.materials}枚',
                              '${widget.materials} material',
                            ),
                      ink: Colors.white,
                      muted: const Color(0xffb4c3d4),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                tr('タップして閉じる', 'Tap to close'),
                style: const TextStyle(color: Colors.white70),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The numbers of [type] at +[level] and [by] levels higher.
class _Changes extends StatelessWidget {
  const _Changes(
    this.type,
    this.level, {
    required this.by,
    required this.ink,
    required this.muted,
    required this.gain,
  });
  final BlockType type;
  final int level, by;
  final Color ink, muted, gain;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      _Line(
        tr('強化値', 'Level'),
        before: '+${withCommas(level)}',
        after: '+${withCommas(level + by)}',
        ink: gain,
        muted: muted,
      ),
      for (final c in fusionChanges(type, level, by: by))
        _Line(
          c.label,
          before: c.before,
          after: c.after,
          ink: c.before == c.after ? ink : gain,
          muted: muted,
        ),
      if (!type.growsWithLevel)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Text(
            tr('このチップは強化しても効果が変わりません', 'Leveling up does not change this chip'),
            style: TextStyle(color: muted, fontSize: Fs.body),
          ),
        ),
    ],
  );
}

class _Line extends StatelessWidget {
  const _Line(
    this.label, {
    this.before,
    required this.after,
    required this.ink,
    required this.muted,
  });
  final String label, after;
  final String? before;
  final Color ink, muted;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Text(
          label,
          style: TextStyle(color: muted, fontSize: Fs.body),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Row(
              children: [
                if (before != null) ...[
                  Text(before!, style: TextStyle(color: muted, fontSize: 14)),
                  Icon(Icons.arrow_right, color: muted, size: 20),
                ],
                Text(
                  after,
                  style: TextStyle(
                    color: ink,
                    fontSize: Fs.title,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
