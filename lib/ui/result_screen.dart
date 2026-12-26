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
import '../l10n/l10n.dart';

/// 08 リザルト screen. Debug runs show no reward.
class ResultScreen extends StatefulWidget {
  const ResultScreen({
    super.key,
    required this.floorReached,
    required this.state,
    required this.hardware,
    required this.files,
    this.startFloor = 1,
    this.tower = Tower.front,
    this.reverseOpened = false,
    this.endlessOpened = false,
    this.newStock = false,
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

  /// The side the run was on.
  final Tower tower;

  /// Whether this run was the first to clear B1000, which opens 裏.
  final bool reverseOpened;

  /// Whether this run was the first to clear 裏B1000, which opens 無限.
  final bool endlessOpened;

  /// Whether this run was the first dive into 裏, which brings new stock.
  final bool newStock;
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
      BattleState.timeOver => tr('タイムオーバー', 'Time Over'),
      BattleState.retreated => tr('帰還', 'Returned'),
      BattleState.cleared =>
        PracticeScope.active(context)
            ? tr('練習クリア', 'Practice Clear')
            : tr('全階層踏破', 'All Floors Cleared'),
      BattleState.running => '',
    };
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: HelpButton([
                  Tip(
                    'retry',
                    tr('もう一度', 'Retry'),
                    tr(
                      '同じプログラムと開始階層でもう一度挑戦します。',
                      'Try again with the same program and start floor.',
                    ),
                  ),
                  Tip(
                    'result-home',
                    tr('終了', 'Finish'),
                    tr(
                      'ホームへ戻ってチップやパーツを見直しましょう。通常ダイブの報酬はすでに加算されています。',
                      'Go back Home to review your chips and parts. Rewards from normal dives are already added.',
                    ),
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
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    floorLabel(floorReached, widget.tower),
                    style: const TextStyle(
                      fontSize: 72,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
              Center(
                child: Text(
                  tr('到達階層', 'Floor reached'),
                  style: TextStyle(fontSize: Fs.body, color: p.muted),
                ),
              ),
              if (widget.reverseOpened) ...[
                const SizedBox(height: 16),
                Panel(
                  key: const Key('reverse-opened'),
                  child: Text(
                    tr(
                      '裏の1000層への道が開きました。\nホームで表と裏を切り替えられます。',
                      'The way to the reverse 1000 floors is open.\nSwitch sides on the Home screen.',
                    ),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: p.accent,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
              if (widget.endlessOpened) ...[
                const SizedBox(height: 16),
                Panel(
                  key: const Key('endless-opened'),
                  child: Text(
                    tr(
                      '無限への道が開きました。\n終わりのないダイブに、ホームから挑戦できます。\nチップを+$maxBlockLevelより上まで強化できるようになりました。',
                      'The way to Endless is open: a dive with no last floor, from the Home screen.\nChips can now be fused past +$maxBlockLevel.',
                    ),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: p.accent,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
              if (widget.newStock) ...[
                const SizedBox(height: 16),
                Panel(
                  key: const Key('new-stock-arrived'),
                  child: Text(
                    tr(
                      'ショップに新商品が入荷しました。\n究極ガチャ、GPU、新しいパーツが並んでいます。\nZRの欠片5個で、URを合成できるようになりました。',
                      'New stock is in at the Shop:\nthe Ultimate Gacha, GPUs and new parts.\n5 ZR fragments can now make a UR chip.',
                    ),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: p.accent,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
              if (goldEarned != null) ...[
                const SizedBox(height: 24),
                Panel(
                  child: Row(
                    children: [
                      Text(
                        tr('獲得ゴールド', 'Gold earned'),
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const Spacer(),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: PriceLabel(
                            _doubled ? goldEarned * 2 : goldEarned,
                            reward: true,
                            prefix: _doubled ? tr('2倍', 'x2') : '',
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
                    child: Text(
                      tr(
                        '${adPrefix(GameScope.of(context))}報酬2倍',
                        '${adPrefix(GameScope.of(context))}Double rewards',
                      ),
                    ),
                  ),
                ],
              ],
              if ((chipsEarned ?? 0) > 0) ...[
                const SizedBox(height: 8),
                Panel(
                  child: Row(
                    children: [
                      Text(
                        tr('レアメタルドロップ', 'Rare metal drop'),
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
                            tr(
                              'チップドロップ ×${widget.chipDrops.length}',
                              'Chip drops ×${widget.chipDrops.length}',
                            ),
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
                      tower: widget.tower,
                      builder: (_) => BattleScreen(
                        hardware: widget.hardware,
                        files: widget.files,
                        startFloor: widget.startFloor,
                        tower: widget.tower,
                        onRunEnd: widget.onRunEnd,
                      ),
                    ),
                  );
                },
                child: Text(tr('もう一度', 'Retry')),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                style: secondaryButton(),
                key: const Key('result-home'),
                onPressed: () {
                  PracticeScope.done(context, 'result-home');
                  Navigator.of(context).pop();
                },
                child: Text(
                  widget.onRunEnd != null
                      ? tr('ホームへ', 'Home')
                      : tr('ファイル選択に戻る', 'Back to file select'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
