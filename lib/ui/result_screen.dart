import 'package:flutter/material.dart';

import '../battle/balance.dart';

import '../audio/sound.dart';
import 'guide.dart';

import '../battle/battle_engine.dart';
import '../battle/blocks.dart';
import '../battle/hardware.dart';
import '../battle/program.dart';
import '../game/game_state.dart';
import 'ad_reward.dart';
import 'battle_screen.dart';
import 'chip_card.dart';
import 'cyber_space.dart';
import 'widgets.dart';

/// 08 リザルト screen. Debug runs show no reward.
class ResultScreen extends StatefulWidget {
  const ResultScreen({
    super.key,
    required this.floorReached,
    required this.state,
    required this.hardware,
    required this.files,
    this.startFloor = 1,
    this.goldEarned,
    this.chipsEarned,
    this.chipDrops = const [],
    this.onRunEnd,
  });

  final int floorReached;
  final BattleState state;
  final Hardware hardware;
  final List<ProgramFile> files;

  /// Floor the run started on; もう一度 starts there again.
  final int startFloor;
  final int? goldEarned;

  /// Chips from first big boss clears; shown only when above zero.
  final int? chipsEarned;

  /// Code chips that dropped in this run, already in the inventory.
  final List<BlockType> chipDrops;
  final RunEnd? onRunEnd;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> with MusicZone {
  @override
  Bgm get music => Bgm.lobby;

  /// 報酬2倍 can be claimed once per run.
  bool _doubled = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // After the battle's end sound has had its moment.
    if ((widget.goldEarned ?? 0) > 0 ||
        (widget.chipsEarned ?? 0) > 0 ||
        widget.chipDrops.isNotEmpty) {
      Sound.instance.play(Sfx.reward, delay: const Duration(milliseconds: 900));
    }
  }

  Future<void> _double() async {
    final game = GameScope.of(context);
    setState(() => _busy = true);
    final ok = await earnAdReward(context, game);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok || _doubled) return;
    game.claimDoubleReward((
      gold: widget.goldEarned!,
      chips: 0,
      drops: const [],
    ));
    Sound.fx(Sfx.reward);
    setState(() => _doubled = true);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final floorReached = widget.floorReached;
    final state = widget.state;
    final goldEarned = widget.goldEarned;
    final chipsEarned = widget.chipsEarned;
    final reason = switch (state) {
      BattleState.timeOver => 'タイムオーバー',
      BattleState.retreated => '帰還',
      BattleState.cleared => PracticeScope.active(context) ? '練習クリア' : '全階層踏破',
      BattleState.running => '',
    };
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Align(
                alignment: Alignment.centerRight,
                child: HelpButton([
                  Tip('retry', 'もう一度', '同じプログラムと開始階層でもう一度挑戦します。'),
                  Tip(
                    'result-home',
                    '終了',
                    'ホームへ戻ってチップやパーツを見直しましょう。通常ダイブの報酬はすでに加算されています。',
                  ),
                ]),
              ),
              const Center(
                child: Text(
                  'RUN COMPLETE',
                  style: TextStyle(
                    fontSize: Fs.title,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Center(
                child: Text(
                  reason,
                  style: TextStyle(fontSize: Fs.body, color: p.muted),
                ),
              ),
              Center(
                child: Text(
                  floorLabel(floorReached),
                  style: const TextStyle(
                    fontSize: 72,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Center(
                child: Text(
                  '到達階層',
                  style: TextStyle(fontSize: Fs.body, color: p.muted),
                ),
              ),
              if (goldEarned != null) ...[
                const SizedBox(height: 24),
                Panel(
                  child: Row(
                    children: [
                      const Text(
                        '獲得ゴールド',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const Spacer(),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: PriceLabel(
                            _doubled ? goldEarned * 2 : goldEarned,
                            reward: true,
                            prefix: _doubled ? '2倍' : '',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (goldEarned > 0 && !_doubled) ...[
                  const SizedBox(height: 8),
                  OutlinedButton(
                    style: secondaryButton(),
                    onPressed: _busy ? null : _double,
                    child: Text('${adPrefix(GameScope.of(context))}報酬2倍'),
                  ),
                ],
              ],
              if ((chipsEarned ?? 0) > 0) ...[
                const SizedBox(height: 8),
                Panel(
                  child: Row(
                    children: [
                      const Text(
                        '大ボス初回撃破',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const Spacer(),
                      PriceLabel(chipsEarned!, metal: true, reward: true),
                    ],
                  ),
                ),
              ],
              if (widget.chipDrops.isNotEmpty) ...[
                const SizedBox(height: 8),
                // Scrolls when many chips dropped on a short screen.
                Flexible(
                  child: SingleChildScrollView(
                    child: Panel(
                      key: const Key('chipDrops'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'チップドロップ ×${widget.chipDrops.length}',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 10,
                            runSpacing: 6,
                            children: [
                              for (final t in widget.chipDrops)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    ChipBadge(t, rank: true),
                                    const SizedBox(width: 4),
                                    Text(t.label),
                                  ],
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
              const Spacer(),
              FilledButton(
                style: primaryButton(),
                key: const Key('retry'),
                onPressed: () {
                  Sound.fx(Sfx.dive);
                  Navigator.of(context).pushReplacement(
                    diveRoute(
                      context,
                      floor: widget.startFloor,
                      builder: (_) => BattleScreen(
                        hardware: widget.hardware,
                        files: widget.files,
                        startFloor: widget.startFloor,
                        onRunEnd: widget.onRunEnd,
                      ),
                    ),
                  );
                },
                child: const Text('もう一度'),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                style: secondaryButton(),
                key: const Key('result-home'),
                onPressed: () {
                  PracticeScope.done(context, 'result-home');
                  Navigator.of(context).pop();
                },
                child: Text(widget.onRunEnd != null ? 'ホームへ' : 'ファイル選択に戻る'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
