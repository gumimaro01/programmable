import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../battle/balance.dart';
import '../battle/battle_engine.dart';
import '../battle/hardware.dart';
import '../battle/program.dart';
import '../game/catalog.dart';
import 'enemy_painter.dart';
import 'result_screen.dart';
import 'widgets.dart';

/// 07 バトル screen from the wireframe, text and simple shapes only.
class BattleScreen extends StatefulWidget {
  const BattleScreen({
    super.key,
    required this.hardware,
    required this.files,
    this.startFloor = 1,
    this.onRunEnd,
    this.onFloorsCleared,
  });

  final Hardware hardware;
  final List<ProgramFile> files;

  /// Floor the run starts on.
  final int startFloor;

  /// Called once with the floor reached when the run ends; returns the gold
  /// earned. Null for debug runs, which give no reward.
  final int Function(int floorReached)? onRunEnd;

  /// Called once with the highest floor fully cleared when the run ends;
  /// returns the energy earned from first big boss clears.
  final int Function(int floorsCleared)? onFloorsCleared;

  @override
  State<BattleScreen> createState() => _BattleScreenState();
}

class _BattleScreenState extends State<BattleScreen>
    with SingleTickerProviderStateMixin {
  late final BattleEngine _engine;
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  String _lastAction = '';
  double _hitFlash = 0;
  bool _finished = false;

  /// Debug fast-forward (x1 / x4).
  double _speed = 1;

  @override
  void initState() {
    super.initState();
    _engine = BattleEngine(
      hardware: widget.hardware,
      files: widget.files,
      startFloor: widget.startFloor,
    );
    _ticker = createTicker(_onTick)..start();
  }

  void _onTick(Duration now) {
    final dt = (now - _last).inMicroseconds / 1e6;
    _last = now;
    // Cap a single frame so a paused app does not skip whole floors.
    final events = _engine.tick((dt.clamp(0, 0.1)) * _speed);
    setState(() {
      _hitFlash = (_hitFlash - dt * 4).clamp(0, 1);
      for (final e in events) {
        if (e.damage > 0) {
          _lastAction = e.message;
          _hitFlash = 1;
        }
      }
    });
    if (_engine.state != BattleState.running) _finish();
  }

  void _finish() {
    if (_finished) return;
    _finished = true;
    _ticker.stop();
    final gold = widget.onRunEnd?.call(_engine.floor);
    final energy = widget.onFloorsCleared?.call(_engine.floorsCleared);
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ResultScreen(
          floorReached: _engine.floor,
          state: _engine.state,
          hardware: widget.hardware,
          files: widget.files,
          startFloor: widget.startFloor,
          goldEarned: gold,
          energyEarned: energy,
          onRunEnd: widget.onRunEnd,
          onFloorsCleared: widget.onFloorsCleared,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = _engine;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    'FLOOR ${e.floor} / $maxFloor',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const Spacer(),
                  if (e.rank != EnemyRank.normal)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: ink,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        e.rank.label,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Center(
                child: Text(
                  _formatTimer(e.timeLeft),
                  style: const TextStyle(
                    fontSize: 44,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Meter(
                label: '残り時間',
                valueText:
                    '${e.timeLeft.toStringAsFixed(1)} / ${floorTimeLimit.toStringAsFixed(1)}s',
                value: e.timeLeft / floorTimeLimit,
              ),
              const SizedBox(height: 6),
              _DisruptionBar(engine: e),
              const SizedBox(height: 6),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFF2F2F2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: CustomPaint(
                    painter: EnemyPainter(
                      floor: e.floor,
                      rank: e.rank,
                      hitFlash: _hitFlash,
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Meter(
                label: '敵HP',
                valueText: '${e.enemyHp} / ${e.enemyMaxHp}',
                value: e.enemyMaxHp == 0 ? 0 : e.enemyHp / e.enemyMaxHp,
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < e.runners.length; i++)
                    Expanded(
                      child: _RunnerPanel(index: i, runner: e.runners[i]),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 18,
                child: Text(
                  _lastAction,
                  style: const TextStyle(fontSize: 12, color: muted),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: secondaryButton(),
                      onPressed: () =>
                          setState(() => _speed = _speed == 1 ? 4 : 1),
                      child: Text('速度 x${_speed.toStringAsFixed(0)}'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      style: primaryButton(),
                      onPressed: () {
                        e.retreat();
                        _finish();
                      },
                      child: const Text('帰還'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _formatTimer(double s) {
    final m = (s ~/ 60).toString().padLeft(2, '0');
    final sec = (s % 60).toStringAsFixed(1).padLeft(4, '0');
    return '$m:$sec';
  }
}

class _RunnerPanel extends StatelessWidget {
  const _RunnerPanel({required this.index, required this.runner});
  final int index;
  final ProgramRunner runner;

  @override
  Widget build(BuildContext context) {
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'RAM${index + 1} / ${runner.file.name}',
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          for (var i = 0; i < runner.file.blocks.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  SizedBox(
                    width: 20,
                    child: Text(
                      i == runner.index ? '▶' : '',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                  Text(
                    blockName(runner.file.blocks[i], runner.file.levelAt(i)) +
                        (runner.corrupted.contains(i) ? '（破損）' : ''),
                    style: TextStyle(
                      fontSize: 14,
                      color: i == runner.index ? ink : muted,
                      fontWeight: i == runner.index
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                  const Spacer(),
                  if (i == runner.index)
                    SizedBox(
                      width: 60,
                      child: LinearProgressIndicator(
                        value: runner.progress,
                        minHeight: 4,
                        backgroundColor: track,
                        color: ink,
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 4),
          const Text(
            '↻ 最後まで実行したら先頭に戻る',
            style: TextStyle(fontSize: 10, color: muted),
          ),
        ],
      ),
    );
  }
}

/// One line on the boss's disruption skills (妨害スキル) and the
/// ファイアウォール shields: next skill, effects in force and shields held.
class _DisruptionBar extends StatelessWidget {
  const _DisruptionBar({required this.engine});
  final BattleEngine engine;

  @override
  Widget build(BuildContext context) {
    final e = engine;
    String s(double v) => '${v.toStringAsFixed(1)}s';
    final parts = [
      if (e.nextSkill case final skill?)
        '次: ${skill.label} ${s(e.nextSkillIn!)}',
      if (e.frozenLeft > 0) 'フリーズ中 ${s(e.frozenLeft)}',
      if (e.clockDownLeft > 0) 'クロックダウン ${s(e.clockDownLeft)}',
      if (e.corruptLeft > 0) 'データ破損 ${s(e.corruptLeft)}',
      'シールド ${e.shields}',
    ];
    return SizedBox(
      height: 16,
      child: Text(
        parts.join('　'),
        key: const Key('disruption-bar'),
        style: const TextStyle(fontSize: 11, color: muted),
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
