import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../audio/sound.dart';
import '../battle/balance.dart';
import '../battle/battle_engine.dart';
import '../battle/hardware.dart';
import '../battle/program.dart';
import '../game/game_state.dart';
import 'duel.dart';
import 'guide.dart';
import '../battle/blocks.dart';
import 'result_screen.dart';
import 'widgets.dart';

/// Records a finished run; see [GameState.recordRun].
typedef RunEnd = RunReward Function(
  int floorReached, {
  int startFloor,
  int? floorsCleared,
});

/// Live battle effects are driven by the engine’s chip and damage events.
class BattleScreen extends StatefulWidget {
  const BattleScreen({
    super.key,
    required this.hardware,
    required this.files,
    this.startFloor = 1,
    this.onRunEnd,
  });

  final Hardware hardware;
  final List<ProgramFile> files;

  /// Floor the run starts on.
  final int startFloor;

  /// Called once when the run ends; returns the reward. Null for debug
  /// runs, which give no reward.
  final RunEnd? onRunEnd;

  @override
  State<BattleScreen> createState() => _BattleScreenState();
}

class _BattleScreenState extends State<BattleScreen>
    with SingleTickerProviderStateMixin, MusicZone {
  @override
  Bgm get music => Bgm.breach;

  late final BattleEngine _engine;
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  int _strike = 0;
  double _hitFlash = 0;
  double _floorLife = 0, _pulse = 0, _counter = 0;
  int _damage = 0;
  BlockType? _chip;
  bool _finished = false;
  double _burst = 0;
  int _defeated = 0;

  /// Whole seconds left at the last tick, for the countdown beeps.
  int _secondsLeft = 99;

  /// Debug fast-forward (x1 / x4).
  double _speed = 1;

  @override
  void initState() {
    super.initState();
    _engine = BattleEngine(
      hardware: widget.hardware,
      files: widget.files,
      singleFloor: PracticeScope.active(context),
      startFloor: widget.startFloor,
    );
    _ticker = createTicker(_onTick)..start();
    if (_engine.rank != EnemyRank.normal) Sound.fx(Sfx.bossAlert);
  }

  /// Sounds for one tick: hits, a defeated enemy, a boss coming in, the
  /// boss's disruption, the last five seconds and the end of the run.
  void _sound(List<BattleEvent> events, int floorBefore, int skillsBefore) {
    final e = _engine;
    if (e.skillsUsed > skillsBefore) Sound.fx(Sfx.disrupt);
    final damage = events.fold<int>(0, (sum, event) => sum + event.damage);
    if (damage > 0) {
      final heavy = e.enemyMaxHp > 0 && damage >= e.enemyMaxHp * 0.12;
      Sound.fx(heavy ? Sfx.heavyHit : Sfx.hit);
    }
    if (floorBefore != e.floor || e.state == BattleState.cleared) {
      Sound.fx(Sfx.enemyDown);
      if (e.state == BattleState.cleared) {
        Sound.fx(Sfx.victory);
      } else if (e.rank != EnemyRank.normal) {
        Sound.fx(Sfx.bossAlert);
      }
      _secondsLeft = 99;
    }
    if (e.state == BattleState.timeOver) {
      Sound.fx(Sfx.defeat);
      return;
    }
    final left = e.timeLeft.ceil();
    if (e.state == BattleState.running && left < _secondsLeft) {
      if (left <= 5 && left > 0) Sound.fx(Sfx.timeWarn);
      _secondsLeft = left;
    }
  }

  void _onTick(Duration now) {
    final dt = (now - _last).inMicroseconds / 1e6;
    _last = now;
    if (ModalRoute.of(context)?.isCurrent == false) return;
    _burst = (_burst - dt / .36).clamp(0, 1);
    if (_engine.state == BattleState.cleared) {
      if (_burst == 0) {
        _finish();
      } else {
        setState(() {});
      }
      return;
    }
    // Cap a single frame so a paused app does not skip whole floors.
    final before = _engine.floor;
    final skillsBefore = _engine.skillsUsed;
    _pulse = (_pulse - dt * 2.6).clamp(0, 1);
    final events = _engine.tick(
      (dt.clamp(0, 0.1)) * _speed,
      onActivation: (chip) {
        _pulse = 1;
        Sound.fx(Sfx.chipRun);
      },
    );
    _sound(events, before, skillsBefore);
    setState(() {
      _counter = _engine.skillsUsed > skillsBefore
          ? 1
          : (_counter - dt * 2.5).clamp(0, 1);
      if ((before != _engine.floor || _engine.state == BattleState.cleared) &&
          !MediaQuery.disableAnimationsOf(context)) {
        _defeated = before;
        _burst = 1;
      }
      _floorLife = before != _engine.floor
          ? 1
          : (_floorLife - dt / .52).clamp(0, 1);
      _hitFlash = (_hitFlash - dt * 3.3).clamp(0, 1);
      final damage = events.fold<int>(0, (sum, event) => sum + event.damage);
      if (damage > 0) {
        _damage = damage;
        _chip = events.where((e) => e.source != null).lastOrNull?.source;
        _strike++;
        _hitFlash = 1;
      }
    });
    if (_engine.state != BattleState.running &&
        !(_engine.state == BattleState.cleared && _burst > 0)) {
      _finish();
    }
  }

  void _finish() {
    if (_finished) return;
    _finished = true;
    _ticker.stop();
    final reward = widget.onRunEnd?.call(
      _engine.floor,
      startFloor: widget.startFloor,
      floorsCleared: _engine.floorsCleared,
    );
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ResultScreen(
          floorReached: _engine.floor,
          state: _engine.state,
          hardware: widget.hardware,
          files: widget.files,
          startFloor: widget.startFloor,
          goldEarned: reward?.gold,
          chipsEarned: reward?.chips,
          onRunEnd: widget.onRunEnd,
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
    final p = context.pal;
    final e = _engine;
    return Scaffold(
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  'FLOOR ${e.floor} / $maxFloor',
                                  style: const TextStyle(
                                    fontSize: Fs.title,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                            if (e.rank != EnemyRank.normal)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: p.enemy,
                                  borderRadius: p.br,
                                  boxShadow: p.glowOf(p.enemy),
                                ),
                                child: Text(
                                  e.rank.label,
                                  style: TextStyle(
                                    color: AppPalette.onColor(p.enemy),
                                    fontSize: Fs.caption,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            HelpButton([
                              Tip(
                                'disruption-bar',
                                '${e.floor}F の妨害',
                                e.nextSkill == null
                                    ? 'この敵は妨害を使いません。中ボスとボスは次の3種類の妨害を使います。'
                                    : '${bossSkillsFor(e.floor).map((s) => switch (s) {
                                        DisruptSkill.freeze => "フリーズ  2秒間停止",
                                        DisruptSkill.clockDown => "クロックダウン  6秒間、速度−40%",
                                        DisruptSkill.corrupt => "データ破損  5秒間、対象の威力−50%",
                                      }).join("\n")}\nここで次の妨害と発動までの秒数を確認できます。',
                              ),
                              const Tip(
                                'duel',
                                'フリーズ',
                                '2秒間、プログラムの処理が止まります。制限時間は経過します。',
                              ),
                              const Tip(
                                'duel',
                                'クロックダウン',
                                '6秒間、処理速度が40%低下します。再発動で残り時間が更新されます。',
                              ),
                              const Tip(
                                'duel',
                                'データ破損',
                                '5秒間、対象となる攻撃・必殺チップの威力が半分になります。重なると対象が増えます。',
                              ),
                              const Tip(
                                'disruption-bar',
                                'シールド',
                                'ファイアウォールで妨害を1回防げます。自機下のマークは受けている妨害と残り時間です。',
                              ),
                              const Tip(
                                'battle-controls',
                                '速度と帰還',
                                '速度を1倍・4倍に切り替えられます。帰還すると、それまでに倒した敵の報酬を受け取れます。',
                              ),
                            ]),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Center(
                          child: Text(
                            _formatTimer(e.timeLeft),
                            style: TextStyle(
                              fontSize: MediaQuery.sizeOf(context).height < 720
                                  ? 26
                                  : Fs.display,
                              fontWeight: FontWeight.bold,
                              color: p.accent,
                              shadows: [
                                for (final s in p.glowOf(p.accent, blur: 16))
                                  Shadow(
                                    color: s.color,
                                    blurRadius: s.blurRadius,
                                  ),
                              ],
                            ),
                          ),
                        ),
                        Meter(
                          label: '残り時間',
                          valueText:
                              '${e.timeLeft.toStringAsFixed(1)} / ${floorTimeLimit.toStringAsFixed(1)}s',
                          value: e.timeLeft / floorTimeLimit,
                        ),
                        // The enemy HP sits right under the time so both are read
                        // in one glance.
                        const SizedBox(height: 4),
                        Meter(
                          key: const Key('battle-hp'),
                          label: '敵HP',
                          valueText: '${e.enemyHp} / ${e.enemyMaxHp}',
                          value: e.enemyMaxHp == 0
                              ? 0
                              : e.enemyHp / e.enemyMaxHp,
                          color: p.design == DesignTheme.mono ? p.ink : p.enemy,
                        ),
                        const SizedBox(height: 6),
                        _DisruptionBar(engine: e),
                        const SizedBox(height: 6),
                        Expanded(
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Duel(
                                defeated: _defeated,
                                burst: _burst,
                                shields: e.shields,
                                strike: _strike,
                                floor: e.floor,
                                rank: e.rank,
                                time: _last.inMicroseconds / 1e6,
                                hit: _hitFlash,
                                damage: _damage,
                                chip: _chip,
                                pulse: _pulse,
                                counter: _counter,
                              ),
                              Align(
                                alignment: const Alignment(-1, .78),
                                child: FractionallySizedBox(
                                  widthFactor: .40,
                                  child: _ReceivedEffects(engine: e),
                                ),
                              ),
                              if (_floorLife > 0)
                                FloorFlash(
                                  e.floor,
                                  _floorLife,
                                  key: const Key('floor-flash'),
                                ),
                            ],
                          ),
                        ),

                        _BlockStrip(runners: e.runners),
                      ],
                    ),
                  ),
                ),
                // 速度 and 帰還 stay fixed at the bottom, where the tab bar is
                // on the other screens.
                Container(
                  key: const Key('battle-controls'),
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                  decoration: BoxDecoration(
                    color: p.navBar,
                    border: Border(top: BorderSide(color: p.line)),
                  ),
                  child: Row(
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
                ),
              ],
            ),
          ],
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

/// The blocks of every running file in one row the player slides
/// sideways. The running block is lit; tap a block for what it does.
class _BlockStrip extends StatelessWidget {
  const _BlockStrip({required this.runners});
  final List<ProgramRunner> runners;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return SizedBox(
      height: 124,
      child: ListView(
        key: const Key('battle-blocks'),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(vertical: 6),
        children: [
          for (var r = 0; r < runners.length; r++) ...[
            if (r > 0) const SizedBox(width: 12),
            _FileLabel(runner: runners[r]),
            for (var i = 0; i < runners[r].file.blocks.length; i++)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: SizedBox(
                  width: 96,
                  child: BlockCard(
                    key: Key('battle-block-$r-$i'),
                    type: runners[r].file.blocks[i],
                    level: runners[r].file.levelAt(i),
                    active: i == runners[r].index,
                    dimmed: runners[r].corrupted.contains(i),
                    progress: i == runners[r].index
                        ? runners[r].progress
                        : null,
                    onTap: () => showBlockDetail(
                      context,
                      runners[r].file.blocks[i],
                      level: runners[r].file.levelAt(i),
                      note: runners[r].corrupted.contains(i)
                          ? 'データ破損中：威力が下がっています'
                          : null,
                    ),
                  ),
                ),
              ),
          ],
          SizedBox(
            width: 40,
            child: Center(
              child: Icon(Icons.loop, size: Fs.heading, color: p.muted),
            ),
          ),
        ],
      ),
    );
  }
}

/// "RUN / main.prg" at the start of each file's blocks.
class _FileLabel extends StatelessWidget {
  const _FileLabel({required this.runner});
  final ProgramRunner runner;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return SizedBox(
      width: 56,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'RUN',
            style: TextStyle(
              fontSize: Fs.caption,
              fontWeight: FontWeight.bold,
              color: p.accent,
            ),
          ),
          Text(
            runner.file.name,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: Fs.caption, color: p.muted),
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
    final p = context.pal;
    final e = engine;
    String s(double v) => '${v.toStringAsFixed(1)}s';
    final parts = [
      if (e.nextSkill case final skill?)
        '次: ${skill.label} ${s(e.nextSkillIn!)}',

      'シールド ${e.shields}',
    ];
    return SizedBox(
      height: 16,
      child: Text(
        parts.join('　'),
        key: const Key('disruption-bar'),
        style: TextStyle(fontSize: Fs.caption, color: p.muted),
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

class _ReceivedEffects extends StatelessWidget {
  const _ReceivedEffects({required this.engine});
  final BattleEngine engine;
  @override
  Widget build(BuildContext context) {
    final e = engine;
    final effects = [
      if (e.frozenLeft > 0)
        (Icons.ac_unit, 'フリーズ', e.frozenLeft, const Color(0xff8eeeff)),
      if (e.clockDownLeft > 0)
        (Icons.speed, '速度−40%', e.clockDownLeft, const Color(0xffffbc65)),
      if (e.corruptLeft > 0)
        (
          Icons.broken_image_outlined,
          '威力−50%',
          e.corruptLeft,
          const Color(0xffff759d),
        ),
    ];
    if (effects.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          key: const Key('received-effects'),
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (icon, label, seconds, color) in effects)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xee07101d),
                  border: Border.all(color: color),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 14, color: color),
                    const SizedBox(width: 3),
                    Text(
                      '$label  ${seconds.toStringAsFixed(1)}s',
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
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
