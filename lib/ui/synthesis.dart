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
  final selected = <OwnedBlock>[];
  bool busy = false;
  static const cost = GameState.synthesisCost;

  /// The rarity that [source] turns into. ZR stays a secret until the new
  /// stock is in.
  static String _resultLabel(GameState game, Rarity source, String secret) =>
      source == Rarity.xr && !game.expansionUnlocked
      ? secret
      : source.next!.label;

  Future<void> combine(
    GameState game,
    Rarity source, {
    bool cards = false,
  }) async {
    if (busy) return;
    busy = true;
    final inputs = cards ? selected.toList() : <OwnedBlock>[];
    final message = cards
        ? tr(
            '選んだXRチップを消費します。最後の1枚もなくなります。\n\n${inputs.map((b) => b.type.label).join("・")}',
            'Uses the selected XR chips, even your last copy.\n\n${inputs.map((b) => b.type.label).join(", ")}',
          )
        : tr(
            '${source.label}の欠片を$cost個消費します。',
            'Uses $cost ${source.label} fragments.',
          );
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('合成の確認', 'Confirm synthesis')),
        content: SingleChildScrollView(
          child: Text(
            tr(
              '$message\n\n${_resultLabel(game, source, "？？？")}のチップをランダムに1枚獲得します。',
              '$message\n\nYou get one random ${_resultLabel(game, source, "???")} chip.',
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
      final reward = game.synthesize(
        source,
        chipIds: inputs.map((b) => b.id).toList(),
      );
      setState(selected.clear);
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
          builder: (_) => _Reveal(source, inputs, reward),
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
    final available = game.availableXR.toList();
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
                Tip(
                  'xr-guide',
                  tr('XRの合成', 'XR synthesis'),
                  tr(
                    '未使用・未強化のXRを5枚選べます。最後の1枚も消費するので確定前に確認しましょう。',
                    'Pick 5 unused, unleveled XR chips. Even your last copy is used, so check before you confirm.',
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
                                  _resultLabel(game, r, '???'),
                                  style: TextStyle(
                                    color:
                                        r == Rarity.xr &&
                                            !game.expansionUnlocked
                                        ? p.ink
                                        : p.rarity(r.next!),
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              FilledButton(
                                key: Key('combine-${r.name}'),
                                onPressed: count < cost
                                    ? null
                                    : () => combine(game, r),
                                child: Text(tr('合成', 'Fuse')),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  const SizedBox(height: 14),
                  Text(
                    tr('XRチップ合成', 'XR Chip Synthesis'),
                    key: Key('xr-guide'),
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    tr(
                      '未使用・未強化のXRを5枚選択。種類は混在できます。',
                      'Select 5 unused, unleveled XR chips. Types can be mixed.',
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (available.isEmpty)
                    Text(tr('選択できるXRチップはありません', 'No XR chips to select')),
                  for (final t in available.map((b) => b.type).toSet())
                    Builder(
                      builder: (_) {
                        final free = available.where(
                          (b) => b.type == t && !selected.contains(b),
                        );
                        final picks = selected.where((b) => b.type == t);
                        return Row(
                          children: [
                            Icon(chipGlyph(t), color: p.rarity(Rarity.xr)),
                            const SizedBox(width: 6),
                            Expanded(child: Text(t.label)),
                            IconButton(
                              icon: const Icon(Icons.remove_circle_outline),
                              onPressed: picks.isEmpty
                                  ? null
                                  : () => setState(
                                      () => selected.remove(picks.last),
                                    ),
                            ),
                            Text(
                              '${picks.length}/${picks.length + free.length}',
                            ),
                            IconButton(
                              key: Key('add-${t.name}'),
                              icon: const Icon(Icons.add_circle_outline),
                              onPressed: free.isEmpty || selected.length >= cost
                                  ? null
                                  : () => setState(
                                      () => selected.add(free.first),
                                    ),
                            ),
                          ],
                        );
                      },
                    ),
                  FilledButton(
                    onPressed: selected.length == cost
                        ? () => combine(game, Rarity.xr, cards: true)
                        : null,
                    child: Text(
                      tr(
                        'XRを合成　${selected.length} / $cost',
                        'Synthesize XR  ${selected.length} / $cost',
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

class _Reveal extends StatelessWidget {
  const _Reveal(this.source, this.inputs, this.reward);
  final Rarity source;
  final List<OwnedBlock> inputs;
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
                                    child: inputs.isEmpty
                                        ? Column(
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
                                          )
                                        : SizedBox(
                                            width: 66,
                                            height: 98,
                                            child: ChipCard(
                                              type: inputs[i].type,
                                              raised: true,
                                            ),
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
