import 'package:flutter/material.dart';

import '../battle/balance.dart';
import '../battle/battle_engine.dart';
import '../game/game_state.dart';
import 'battle_screen.dart';
import 'enemy_painter.dart';
import 'widgets.dart';

String _time(int ms) => '${(ms / 1000).toStringAsFixed(3)}s';

class BossTrials extends StatelessWidget {
  const BossTrials({super.key});

  Future<void> _run(BuildContext context, GameState game, int floor) async {
    final nav = Navigator.of(context);
    while (context.mounted && game.runFiles.isNotEmpty) {
      final best = game.trialBest(floor);
      final result = await nav.push<({BattleState state, int ms})>(
        MaterialPageRoute(
          builder: (_) => BattleScreen(
            hardware: game.runHardware,
            files: game.runFiles,
            startFloor: floor,
            timeTrial: true,
          ),
        ),
      );
      if (result == null ||
          result.state == BattleState.retreated ||
          !context.mounted) {
        return;
      }
      final won = result.state == BattleState.cleared;
      final gained = won ? game.recordTrial(floor, result.ms) : 0;
      final improved = won && (best == null || best > result.ms);
      final repeat = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(
            '${floor}F  ${won
                ? improved
                      ? "自己ベスト！"
                      : "撃破"
                : "時間切れ"}',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (won) ...[
                _Stars(trialStars(result.ms)),
                Text(
                  _time(result.ms),
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 32,
                  ),
                ),
                if (gained > 0)
                  PriceLabel(
                    gained,
                    metal: true,
                    reward: true,
                    prefix: '初獲得報酬',
                  ),
              ] else
                const Text('プログラムを調整して再挑戦しよう'),
              if (best != null) Text('挑戦前のベスト  ${_time(best)}'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('一覧へ'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('再挑戦'),
            ),
          ],
        ),
      );
      if (repeat != true) return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final game = GameScope.of(context);
    final p = context.pal;
    final ready = game.runFiles.isNotEmpty;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeader(
              title: 'タイムアタック',
              leading: const BackButton(),
              chips: game.chips,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'BOSS  /  TIME TRIAL',
                          style: TextStyle(
                            fontSize: 14,
                            letterSpacing: 1.5,
                            fontWeight: FontWeight.bold,
                            color: p.accent,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.star,
                        size: 18,
                        color: Color(0xffffcd63),
                      ),
                      Text(' ${game.totalStars} / ${trialFloors.length * 3}'),
                    ],
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: game.totalStars / (trialFloors.length * 3),
                    minHeight: 4,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    '通常ダイブで撃破すると解放。星1つにつき初回のみメタル1個を獲得。倍速でも記録は同じです。',
                    style: TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      for (final (n, label) in [
                        (1, '撃破'),
                        (2, '15秒以内'),
                        (3, '5秒以内'),
                      ])
                        Column(
                          children: [
                            _Stars(n),
                            Text(label, style: const TextStyle(fontSize: 12)),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    ready
                        ? '実行  /  ${game.selectedProgram!.name}'
                        : 'ホームで実行プログラムをセットしてください',
                    style: TextStyle(color: ready ? p.muted : p.danger),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: 2,
                    mainAxisExtent: 170,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    children: [
                      for (final floor in trialFloors)
                        _TrialTile(
                          floor: floor,
                          best: game.trialBest(floor),
                          locked: game.bestCleared < floor,
                          onPlay: ready
                              ? () => _run(context, game, floor)
                              : null,
                        ),
                    ],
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

class _Stars extends StatelessWidget {
  const _Stars(this.count);
  final int count;
  @override
  Widget build(BuildContext context) => Semantics(
    label: '星$count個',
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (int i = 0; i < 3; i++)
          Icon(
            i < count ? Icons.star : Icons.star_border,
            size: 18,
            color: i < count ? const Color(0xffffcd63) : context.pal.muted,
          ),
      ],
    ),
  );
}

class _TrialTile extends StatelessWidget {
  const _TrialTile({
    required this.floor,
    required this.best,
    required this.locked,
    required this.onPlay,
  });
  final int floor;
  final int? best;
  final bool locked;
  final VoidCallback? onPlay;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final rank = rankForFloor(floor);
    final tint = rank == EnemyRank.midBoss
        ? const Color(0xff58deff)
        : const Color(0xffffb85c);
    return Material(
      color: const Color(0xff0c1220),
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('trial-$floor'),
        onTap: locked ? null : onPlay,
        child: Ink(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              colors: [
                tint.withValues(alpha: locked ? 0.06 : .24),
                Colors.transparent,
              ],
              radius: .64,
            ),
            border: Border.all(
              color: locked ? Colors.white12 : tint.withValues(alpha: .65),
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.all(9),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${floor}F',
                        style: TextStyle(
                          color: locked ? Colors.white54 : tint,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    if (locked)
                      const Icon(
                        Icons.lock_outline,
                        color: Colors.white54,
                        size: 16,
                      )
                    else
                      _Stars(trialStars(best)),
                  ],
                ),
                Expanded(
                  child: Center(
                    child: Opacity(
                      opacity: locked ? 0.32 : 1,
                      child: CustomPaint(
                        size: const Size.square(78),
                        painter: EnemyPainter(
                          floor: floor,
                          rank: rank,
                          hitFlash: 0,
                          palette: p,
                        ),
                      ),
                    ),
                  ),
                ),
                Text(
                  locked
                      ? '通常ダイブで解放'
                      : best == null
                      ? '未挑戦'
                      : 'BEST  ${_time(best!)}',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const SizedBox(height: 3),
                Text(
                  locked ? rank.label : '挑戦する',
                  style: TextStyle(
                    color: locked ? Colors.white54 : tint,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
