import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../audio/sound.dart';

import 'guide.dart';

import '../battle/blocks.dart';
import '../game/chip_text.dart';
import '../game/game_state.dart';
import 'chip_card.dart';
import 'widgets.dart';
import '../l10n/l10n.dart';

class SynthesisScreen extends StatefulWidget {
  const SynthesisScreen({super.key});
  @override
  State<SynthesisScreen> createState() => _SynthesisState();
}

class _SynthesisState extends State<SynthesisScreen> {
  bool busy = false;
  static const cost = GameState.synthesisCost;

  /// The rarity that [source] turns into, or null while it is a secret: ZR
  /// until the first one is found, UR until the new stock brings it in.
  static Rarity? _resultOf(GameState game, Rarity source) {
    final next = source.next!;
    final known = switch (next) {
      Rarity.zr => game.fragmentTiers.contains(next),
      Rarity.ur => game.expansionUnlocked,
      _ => true,
    };
    return known ? next : null;
  }

  Future<void> combine(GameState game, Rarity source) async {
    if (busy) return;
    busy = true;
    final result = _resultOf(game, source)?.label;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('合成の確認', 'Confirm synthesis')),
        content: SingleChildScrollView(
          child: Text(
            tr(
              '${source.label}の欠片を$cost個消費します。\n\n${result ?? "？？？"}のチップをランダムに1枚獲得します。',
              'Uses $cost ${source.label} fragments.\n\nYou get one random ${result ?? "???"} chip.',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr('キャンセル', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('合成する', 'Synthesize')),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (ok == true) {
      final reward = game.synthesize(source);
      Sound.fx(reward == null ? Sfx.error : Sfx.fuse);
      if (reward != null) {
        final rarity = reward.rarity;
        Sound.instance.play(
          revealFor(rarity),
          delay: const Duration(milliseconds: 650),
        );
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          barrierColor: const Color(0xf0060b16),
          builder: (_) => _Reveal(source, reward),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('素材が不足しています', 'Not enough material'))),
        );
      }
    }
    busy = false;
  }

  @override
  Widget build(BuildContext context) {
    final game = GameScope.of(context);
    final p = context.pal;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeader(
              title: tr('チップ合成', 'Chip Synthesis'),
              leading: BackButton(),
              help: [
                Tip(
                  'combine-c',
                  tr('欠片を合成', 'Synthesize fragments'),
                  tr(
                    '同じランクの欠片が5個そろったら、その行の合成をタップ。次のランクからランダムに1枚入手します。',
                    'With 5 fragments of one rank, tap Synthesize on that row to get a random chip of the next rank.',
                  ),
                ),
              ],
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    tr('所持欠片', 'Fragments'),
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    tr(
                      'チップの「解析」で欠片を獲得。\n同じランクの欠片5個で、1ランク上のチップ1枚に。',
                      '"Analyze" chips to get fragments.\n5 fragments of one rank make 1 chip of the next rank.',
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (final r in game.fragmentTiers)
                    Builder(
                      builder: (_) {
                        final count = game.fragments(r);
                        final color = p.rarity(r);
                        final result = _resultOf(game, r);
                        return Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: .08),
                            border: Border(
                              left: BorderSide(width: 3, color: color),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.diamond, color: color, size: 18),
                              const SizedBox(width: 6),
                              SizedBox(
                                width: 36,
                                child: Text(
                                  r.label,
                                  style: TextStyle(
                                    color: color,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(tr('$count 個', '$count')),
                                ),
                              ),
                              const Icon(Icons.chevron_right, size: 18),
                              SizedBox(
                                width: 44,
                                child: Text(
                                  result?.label ?? '???',
                                  style: TextStyle(
                                    color: result == null
                                        ? p.ink
                                        : p.rarity(result),
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              FilledButton(
                                key: Key('combine-${r.name}'),
                                onPressed:
                                    count < cost || !game.canSynthesize(r)
                                    ? null
                                    : () => combine(game, r),
                                child: Text(tr('合成', 'Fuse')),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  if (game.fragmentTiers.contains(Rarity.zr) &&
                      !game.canSynthesize(Rarity.zr))
                    Text(
                      tr(
                        'ZRの欠片は、今は図鑑でZRチップを複製するのに使えます。',
                        'For now, ZR fragments can copy ZR chips in the Archive.',
                      ),
                      key: const Key('zr-fragments-note'),
                      style: TextStyle(fontSize: 12, color: p.ink),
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

class _Reveal extends StatelessWidget {
  const _Reveal(this.source, this.reward);
  final Rarity source;
  final BlockType reward;
  @override
  Widget build(BuildContext context) {
    final color = context.pal.rarity(source);
    final still = MediaQuery.disableAnimationsOf(context);
    return Material(
      color: Colors.transparent,
      child: SafeArea(
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: 320,
              height: 464,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: still ? 1.0 : 0.0, end: 1.0),
                duration: const Duration(milliseconds: 1850),
                builder: (context, t, _) {
                  final collapse = Curves.easeInCubic.transform(
                    (t / .63).clamp(0, 1),
                  );
                  final reveal = ((t - .63) / .37).clamp(0.0, 1.0);
                  final flash = math.sin(reveal * math.pi);
                  return Column(
                    children: [
                      Text(
                        reveal == 0
                            ? 'SYNTHESIS'
                            : reward.secret
                            ? 'SECRET  /  ${reward.rarity.label}'
                            : tr('合成完了', 'Synthesis complete'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          letterSpacing: 3,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox.square(
                        dimension: 310,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Container(
                              width: 290,
                              height: 290,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  colors: [
                                    Colors.white,
                                    color.withValues(alpha: .4 + flash * .5),
                                    Colors.transparent,
                                  ],
                                  stops: [0, .18 + flash * .5, 1],
                                ),
                              ),
                            ),
                            if (reveal == 0)
                              for (int i = 0; i < GameState.synthesisCost; i++)
                                Transform.translate(
                                  offset: Offset.fromDirection(
                                    i * math.pi * 2 / GameState.synthesisCost -
                                        math.pi / 2 +
                                        t * 5,
                                    106 * (1 - collapse),
                                  ),
                                  child: Transform.scale(
                                    scale: 1 - collapse * .65,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.diamond,
                                          size: 48,
                                          color: color,
                                        ),
                                        Text(
                                          source.label,
                                          style: const TextStyle(
                                            color: Colors.white,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            if (reveal > 0)
                              Transform.scale(
                                scale: Curves.easeOutBack.transform(reveal),
                                child: SizedBox(
                                  width: 144,
                                  height: 212,
                                  child: ChipCard(type: reward, raised: true),
                                ),
                              ),
                            if (flash > 0)
                              Opacity(
                                opacity: flash,
                                child: Container(
                                  width: 290,
                                  height: 290,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 2,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      // A long text gets smaller instead of running over.
                      Expanded(
                        child: Opacity(
                          opacity: reveal,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.topCenter,
                            child: SizedBox(
                              width: 320,
                              child: Text(
                                reveal > 0 ? blockDescription(reward) : '',
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.white),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      // Its place is kept free until the end.
                      Visibility(
                        visible: t == 1,
                        maintainSize: true,
                        maintainAnimation: true,
                        maintainState: true,
                        child: FilledButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text(tr('閉じる', 'Close')),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
