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
import 'unlock_notice.dart';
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
    this.unlocks = const [],
    this.goldEarned,
    this.goldFactor = 1,
    this.doubled = false,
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

  /// What this run opened up, told in a popup each once the screen is in.
  final List<Unlock> unlocks;
  final int? goldEarned;

  /// What the double gold purchase multiplied [goldEarned] by.
  final int goldFactor;

  /// Whether ad removal has already paid 報酬2倍 for this run.
  /// [goldEarned] is the gold before it.
  final bool doubled;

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
  late bool _doubled = widget.doubled;
  bool _busy = false;

  /// The route's way in, until the popups for [ResultScreen.unlocks] start.
  Animation<double>? _arrival;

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

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_arrival != null || widget.unlocks.isEmpty) return;
    _arrival = ModalRoute.of(context)?.animation ?? kAlwaysCompleteAnimation;
    if (_arrival!.isCompleted) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _tellUnlocks());
    } else {
      _arrival!.addStatusListener(_onArrival);
    }
  }

  @override
  void dispose() {
    _arrival?.removeStatusListener(_onArrival);
    super.dispose();
  }

  void _onArrival(AnimationStatus status) {
    if (!status.isCompleted) return;
    _arrival!.removeStatusListener(_onArrival);
    _tellUnlocks();
  }

  Future<void> _tellUnlocks() async {
    for (final unlock in widget.unlocks) {
      if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
      await showUnlock(context, unlock);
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

  /// One reward: its name, and how much of it at the right end.
  Widget _amount(String name, Widget amount) => Panel(
    child: Row(
      children: [
        Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(width: 12),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: amount,
          ),
        ),
      ],
    ),
  );

  Widget _drops() => Panel(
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
  );

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final floorReached = widget.floorReached;
    final state = widget.state;
    final goldEarned = widget.goldEarned;
    // [goldEarned] already has the double gold purchase in it.
    final goldTimes = widget.goldFactor * (_doubled ? 2 : 1);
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
                    style: TextStyle(
                      // Short screens keep room for the rewards.
                      fontSize: MediaQuery.sizeOf(context).height < 640
                          ? 44
                          : 72,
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
              const SizedBox(height: 16),
              // All the room down to the buttons is for what the run brought
              // in. It scrolls when many chips dropped.
              Expanded(
                child: SingleChildScrollView(
                  key: const Key('rewards'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (goldEarned != null) ...[
                        _amount(
                          tr('獲得ゴールド', 'Gold earned'),
                          PriceLabel(
                            _doubled ? goldEarned * 2 : goldEarned,
                            reward: true,
                            prefix: goldTimes > 1
                                ? tr('$goldTimes倍', 'x$goldTimes')
                                : '',
                          ),
                        ),
                        if (widget.doubled) ...[
                          const SizedBox(height: 6),
                          Row(
                            key: const Key('auto-double'),
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Icon(
                                Icons.check_circle,
                                size: 16,
                                color: p.accent,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  tr(
                                    '広告除去の特典 報酬2倍を適用済み',
                                    'Remove Ads bonus: rewards doubled',
                                  ),
                                  style: TextStyle(
                                    fontSize: Fs.body,
                                    fontWeight: FontWeight.bold,
                                    color: p.accent,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (goldEarned > 0 &&
                            !_doubled &&
                            !PracticeScope.active(context)) ...[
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
                        _amount(
                          tr('レアメタルドロップ', 'Rare metal drop'),
                          PriceLabel(chipsEarned!, metal: true, reward: true),
                        ),
                      ],
                      if (widget.chipDrops.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        _drops(),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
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
