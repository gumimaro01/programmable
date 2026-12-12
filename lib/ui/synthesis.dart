import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../audio/sound.dart';

import 'guide.dart';

import '../battle/blocks.dart';
import '../game/game_state.dart';
import 'chip_card.dart';
import 'widgets.dart';

class SynthesisScreen extends StatefulWidget {
  const SynthesisScreen({super.key});
  @override
  State<SynthesisScreen> createState() => _SynthesisState();
}

class _SynthesisState extends State<SynthesisScreen> {
  final selected = <OwnedBlock>[];
  bool busy = false;
  static const cost = GameState.synthesisCost;

  Future<void> combine(
    GameState game,
    Rarity source, {
    bool cards = false,
  }) async {
    if (busy) return;
    busy = true;
    final inputs = cards ? selected.toList() : <OwnedBlock>[];
    final message = cards
        ? '選んだXRチップを消費します。最後の1枚もなくなります。\n\n${inputs.map((b) => b.type.label).join("・")}'
        : '${source.label}の欠片を$cost個消費します。';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('合成の確認'),
        content: SingleChildScrollView(
          child: Text(
            '$message\n\n${source == Rarity.xr ? "？？？" : source.next!.label}のチップをランダムに1枚獲得します。',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('キャンセル'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('合成する'),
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
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('素材が不足しています')));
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
            const ScreenHeader(
              title: 'チップ合成',
              leading: BackButton(),
              help: [
                Tip(
                  'combine-c',
                  '欠片を合成',
                  '同じランクの欠片が5個そろったら、その行の合成をタップ。次のランクからランダムに1枚入手します。',
                ),
                Tip(
                  'xr-guide',
                  'XRの合成',
                  '未使用・未強化のXRを5枚選べます。最後の1枚も消費するので確定前に確認しましょう。',
                ),
              ],
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const Text(
                    '所持欠片',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  const Text('重複チップの「解析」で欠片を獲得。\n同じランクの欠片5個で、1ランク上のチップ1枚に。'),
                  const SizedBox(height: 12),
                  for (final r in Rarity.publicTiers)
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
                                  child: Text('$count 個'),
                                ),
                              ),
                              const Icon(Icons.chevron_right, size: 18),
                              SizedBox(
                                width: 44,
                                child: Text(
                                  r == Rarity.xr ? '???' : r.next!.label,
                                  style: TextStyle(
                                    color: r == Rarity.xr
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
                                child: const Text('合成'),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  const SizedBox(height: 14),
                  const Text(
                    'XRチップ合成',
                    key: Key('xr-guide'),
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const Text('未使用・未強化のXRを5枚選択。種類は混在できます。'),
                  const SizedBox(height: 8),
                  if (available.isEmpty) const Text('選択できるXRチップはありません'),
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
                    child: Text('XRを合成　${selected.length} / $cost'),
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
                            ? 'SECRET  /  ZR'
                            : '合成完了',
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
                      if (reveal > 0)
                        Opacity(
                          opacity: reveal,
                          child: Text(
                            reward.desc,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                      const Spacer(),
                      if (t == 1)
                        FilledButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('閉じる'),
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
