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

/// 強化合成, step 1: which duplicates to use on [type] +[level], and what
/// that changes. The copies picked per fusion level when the player confirms
/// with 強化する, null otherwise.
Future<Map<int, int>?> confirmFusion(
  BuildContext context,
  GameState game,
  BlockType type,
  int level,
) => showDialog<Map<int, int>>(
  // Stays inside the tutorial's screens, under its guide.
  useRootNavigator: false,
  context: context,
  builder: (_) => _FusionPreview(type: type, level: level, game: game),
);

class _FusionPreview extends StatefulWidget {
  const _FusionPreview({
    required this.type,
    required this.level,
    required this.game,
  });
  final BlockType type;
  final int level;
  final GameState game;

  @override
  State<_FusionPreview> createState() => _FusionPreviewState();
}

class _FusionPreviewState extends State<_FusionPreview> {
  /// Copies that can be used up at each fusion level, lowest level first.
  late final Map<int, int> _materials;

  /// The other copies, which only show why they cannot be used: those in a
  /// file, favorites, and spare ones at the highest level.
  final _inUse = <int, int>{}, _favorites = <int, int>{}, _maxed = <int, int>{};

  /// The copy to raise is in a file.
  late final bool _targetInUse;

  /// Copies to use up at each level. With duplicates at only one level there
  /// is nothing to choose between, so the first one is picked already.
  late final Map<int, int> _picks;

  @override
  void initState() {
    super.initState();
    final _FusionPreview(:type, :level, :game) = widget;
    _materials = game.cardFusionMaterials(type, level);
    _picks = {
      for (final l in _materials.keys) l: _materials.length == 1 ? 1 : 0,
    };
    final target = game.cardFusionTarget(type, level);
    _targetInUse = target != null && game.fileUsing(target.id) != null;
    final cap = game.levelCapOf(type);
    for (final b in game.copiesOf(type)) {
      if (b == target) continue;
      final group = game.fileUsing(b.id) != null
          ? _inUse
          : game.isFavorite((type: type, level: b.level))
          ? _favorites
          : b.level >= cap
          ? _maxed
          : null;
      group?.update(b.level, (n) => n + 1, ifAbsent: () => 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final _FusionPreview(:type, :level, :game) = widget;
    final to = game.fusedLevel(type, level, _picks);
    final full = to >= game.levelCapOf(type);
    final inUse = tr('使用中', 'In use');
    final levels = {
      ..._materials.keys,
      ..._inUse.keys,
      ..._favorites.keys,
      ..._maxed.keys,
    }.toList()..sort();
    return AlertDialog(
      key: const Key('fusion-preview'),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      title: Text(tr('強化に使うカードをタップ', 'Tap the cards to use')),
      content: SizedBox(
        width: 290,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // The cards scroll; the numbers below always stay in sight.
            Flexible(
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _PickCard(
                      key: const Key('fuse-target'),
                      type: type,
                      level: level,
                      labels: [
                        tr('強化対象', 'To level up'),
                        if (_targetInUse) inUse,
                      ],
                      color: p.accent,
                      selected: true,
                    ),
                    for (final l in levels) ...[
                      if (_materials[l] case final owned?)
                        _PickCard(
                          key: Key('fuse-material-$l'),
                          type: type,
                          level: l,
                          labels: [
                            if (_picks[l]! > 0)
                              tr('${_picks[l]}枚使う', 'Use ${_picks[l]}'),
                          ],
                          color: _gain,
                          selected: _picks[l]! > 0,
                          usable: true,
                          count: '${_picks[l]} / $owned',
                          onAdd: _picks[l]! < owned && !full
                              ? () => setState(() => _picks[l] = _picks[l]! + 1)
                              : null,
                          onRemove: _picks[l]! > 0
                              ? () => setState(() => _picks[l] = _picks[l]! - 1)
                              : null,
                        ),
                      if (_inUse[l] case final n?)
                        _PickCard(
                          key: Key('fuse-in-use-$l'),
                          type: type,
                          level: l,
                          labels: [inUse],
                          color: Colors.white70,
                          count: 'x$n',
                        ),
                      if (_favorites[l] case final n?)
                        _PickCard(
                          key: Key('fuse-favorite-$l'),
                          type: type,
                          level: l,
                          labels: [tr('お気に入り', 'Favorite')],
                          color: FavoriteMark.color,
                          count: 'x$n',
                        ),
                      if (_maxed[l] case final n?)
                        _PickCard(
                          key: Key('fuse-maxed-$l'),
                          type: type,
                          level: l,
                          labels: [tr('最大', 'Max')],
                          color: Colors.white70,
                          count: 'x$n',
                        ),
                    ],
                  ],
                ),
              ),
            ),
            const Divider(height: 20),
            _Changes(
              type,
              level,
              by: to - level,
              ink: p.ink,
              muted: p.muted,
              gain: p.accent,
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
          onPressed: to == level
              ? null
              : () => Navigator.pop(context, {
                  for (final MapEntry(key: l, value: n) in _picks.entries)
                    if (n > 0) l: n,
                }),
          child: Text(tr('強化する', 'Level up')),
        ),
      ],
    );
  }
}

/// The copies at one fusion level that share a state, as one card with that
/// state across its front. A tap on the card uses one more of them, and the
/// − below it one less.
class _PickCard extends StatelessWidget {
  const _PickCard({
    super.key,
    required this.type,
    required this.level,
    required this.labels,
    required this.color,
    this.selected = false,
    this.usable = false,
    this.count,
    this.onAdd,
    this.onRemove,
  });
  final BlockType type;
  final int level;

  /// What the bands on the card say, and their colour.
  final List<String> labels;
  final Color color;

  /// These copies can be used up; the others are dimmed unless [selected].
  final bool selected, usable;

  /// Shown next to the level: "1 / 3" or "x2".
  final String? count;
  final VoidCallback? onAdd, onRemove;

  static const double _width = 90;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    const bold = TextStyle(fontSize: Fs.title, fontWeight: FontWeight.bold);
    return SizedBox(
      width: _width,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            button: onAdd != null,
            label: '+$level ${labels.join(' ')}',
            child: HoldRepeat(
              key: Key('${(key! as ValueKey<String>).value}-tap'),
              onStep: onAdd,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Opacity(
                    opacity: usable || selected ? 1 : .45,
                    child: SizedBox(
                      width: _width,
                      height: _width / .68,
                      child: ChipCard(
                        type: type,
                        level: level,
                        raised: true,
                        selected: selected,
                      ),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final label in labels)
                        Container(
                          width: _width,
                          margin: const EdgeInsets.symmetric(vertical: 1),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 3,
                          ),
                          color: color,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              label,
                              style: const TextStyle(
                                color: Color(0xff091322),
                                fontSize: Fs.body,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              children: [
                Text('+${withCommas(level)}', style: bold),
                if (count != null) ...[
                  const SizedBox(width: 10),
                  Text(
                    count!,
                    key: Key('${(key! as ValueKey<String>).value}-count'),
                    style: TextStyle(fontSize: Fs.body, color: p.muted),
                  ),
                ],
              ],
            ),
          ),
          // Always there, so that the cards stay put under the finger.
          if (usable)
            Semantics(
              button: true,
              label: tr('+$levelを減らす', 'Fewer +$level'),
              child: HoldRepeat(
                key: Key('fuse-minus-$level'),
                onStep: onRemove,
                child: Container(
                  height: 32,
                  margin: const EdgeInsets.only(top: 4),
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: onRemove == null ? p.line : p.accent,
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Center(
                    child: Icon(
                      Icons.remove,
                      color: onRemove == null ? p.line : p.accent,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 強化合成, step 2: plays the fusion of [type] from +[level] with the
/// duplicates in [picks] and then shows the result until it is tapped. Call
/// it after the fusion is done.
Future<void> showFusionResult(
  BuildContext context,
  GameState game,
  BlockType type,
  int level,
  Map<int, int> picks,
) {
  final to = game.fusedLevel(type, level, picks);
  return showGeneralDialog<void>(
    useRootNavigator: false,
    context: context,
    barrierColor: const Color(0xf0060b16),
    transitionDuration: const Duration(milliseconds: 150),
    transitionBuilder: (_, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
    pageBuilder: (_, _, _) => _FusionResult(
      type: type,
      level: level,
      to: to,
      used: [
        for (final MapEntry(key: l, value: n) in picks.entries)
          for (var i = 0; i < n; i++) l,
      ],
      owned: game.ownedCount(type),
      cap: game.levelCapOf(type),
      materials: game
          .cardFusionMaterials(type, to)
          .values
          .fold(0, (a, b) => a + b),
    ),
  );
}

Widget _card(BlockType type, int level, {double width = 88}) => SizedBox(
  width: width,
  height: width / .68,
  child: ChipCard(type: type, level: level, raised: true),
);

class _FusionResult extends StatefulWidget {
  const _FusionResult({
    required this.type,
    required this.level,
    required this.to,
    required this.used,
    required this.owned,
    required this.cap,
    required this.materials,
  });
  final BlockType type;

  /// The level before and after the fusion, and the highest there is.
  final int level, to, cap;

  /// Fusion levels of the duplicates used up.
  final List<int> used;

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
    final next = widget.to;
    // A few of the duplicates at most, the strongest ones.
    final shown = widget.used.reversed.take(5).toList();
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
              // The duplicates fly in from all sides.
              if (!merged)
                for (var i = 0; i < shown.length; i++)
                  Transform.translate(
                    offset: Offset.fromDirection(
                      i * 2 * math.pi / shown.length,
                      150 * (1 - approach),
                    ),
                    child: Opacity(
                      opacity: 1 - approach * .5,
                      child: _card(type, shown[i], width: 78),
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
                      by: next - widget.level,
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
