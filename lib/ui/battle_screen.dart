import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../audio/sound.dart';
import '../battle/balance.dart';
import '../battle/battle_engine.dart';
import '../battle/hardware.dart';
import '../battle/program.dart';
import '../game/game_state.dart';
import '../battle/attack_cue.dart';
import 'attack_fx.dart';
import 'combo_meter.dart';
import 'cyber_space.dart';
import 'duel.dart';
import 'emergency.dart';
import 'enemy_attack_fx.dart';
import 'finale.dart';
import 'guide.dart';
import '../battle/blocks.dart';
import 'result_screen.dart';
import 'story_player.dart';
import 'unlock_notice.dart';
import 'widgets.dart';
import '../l10n/l10n.dart';

/// Records a finished run; see [GameState.recordRun].
typedef RunEnd = RunReward Function(
  int floorReached, {
  int startFloor,
  int? floorsCleared,
  Tower tower,
});

/// Seconds the ship takes to move on to the next floor after a win, at
/// x1 (x4 goes twice as fast).
const double travelSeconds = .8;

/// Seconds the B1000 boss takes to rise into view when the ship arrives
/// on the last floor. The battle waits until it is in place.
const double finalEntranceSeconds = 3.6;

/// Whether the battle speed is held at x1 on [floor]: the B1000 boss of 表
/// and 裏 is fought at x1 until it has been beaten once ([bestCleared]
/// reaches it).
bool speedLockedOn(
  int floor, {
  required int bestCleared,
  Tower tower = Tower.front,
}) => tower.isLast(floor) && bestCleared < floor;

/// Live battle effects are driven by the engine’s chip and damage events.
class BattleScreen extends StatefulWidget {
  const BattleScreen({
    super.key,
    required this.hardware,
    required this.files,
    this.startFloor = 1,
    this.tower = Tower.front,
    this.onRunEnd,
  });

  final Hardware hardware;
  final List<ProgramFile> files;

  /// Floor the run starts on.
  final int startFloor;

  final Tower tower;

  /// Called once when the run ends; returns the reward. Null for debug
  /// runs, which give no reward.
  final RunEnd? onRunEnd;

  @override
  State<BattleScreen> createState() => _BattleScreenState();
}

class _BattleScreenState extends State<BattleScreen>
    with SingleTickerProviderStateMixin, MusicZone {
  /// Boss floors get their own music. It keeps playing while a destroyed
  /// boss blows up and changes once the ship moves on.
  @override
  Bgm? get music => _finale != null
      ? null
      : widget.tower.isLast(_floor)
      ? Bgm.finalCore
      : battleMusic(rankForFloor(_floor));

  /// The floor the music is for (read before the engine exists). Stays on
  /// a destroyed boss's floor until its blasts are over.
  late int _floor = widget.startFloor;

  late final BattleEngine _engine;
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  final _attacks = <AttackFx>[];
  double _hitFlash = 0;
  double _floorLife = 0, _pulse = 0, _counter = 0;

  /// The skill behind the boss's latest attack, and whether a shield
  /// took it.
  DisruptSkill? _counterSkill;
  bool _counterBlocked = false;
  int _damage = 0;

  /// Hits that made up [_damage].
  int _hits = 0;
  final _combo = ComboShow();
  BlockType? _chip;
  bool _finished = false;
  // The inspector belongs to the battle route. It cannot intercept the
  // result/ending navigation, and only actual routes pause the ticker.
  (ProgramRunner, int)? _detail;

  void _closeDetail() => setState(() => _detail = null);

  double _burst = 0;
  int _defeated = 0;

  /// Whole seconds left at the last tick, for the countdown beeps.
  int _secondsLeft = 99;

  /// Seconds left of the pause after a boss is destroyed: the battle waits
  /// until it has blown up and faded away ([defeatHold]), then moves on.
  double _holdLeft = 0;

  /// How long the defeat burst of a normal enemy lasts.
  static const _burstSeconds = .36;

  /// The destroyed boss shown while [_holdLeft] runs, and its max HP.
  int _beatenFloor = 0, _beatenMaxHp = 0;

  /// Seconds since the boss was destroyed and its explosion times
  /// ([blastsFor]). Each one sends a ring out from the boss.
  double _holdTime = 0;
  List<double> _blasts = const [];

  bool get _holding => _holdLeft > 0;

  /// Seconds left of moving on to the next floor after a win (after the
  /// blasts, for a boss). The battle waits; the next enemy comes in.
  double _travelLeft = 0;

  bool get _travelling => _travelLeft > 0;

  /// Between floors: the beaten enemy's floor still shows until arrival.
  bool get _between => _holding || _travelling;

  /// Moving on: 0 just set off, 1 arrived.
  double get _travel => 1 - _travelLeft / travelSeconds;

  /// Sets off for the next floor from the beaten one.
  void _setOff(int beatenFloor) {
    _beatenFloor = beatenFloor;
    _beatenMaxHp = enemyHpForFloor(beatenFloor, widget.tower);
    _travelLeft = travelSeconds;
  }

  /// Arrived on the next floor: its number flashes and a boss alarm sounds.
  void _arrive() {
    _travelLeft = 0;
    _attacks.clear();
    _floorLife = 1;
    // The last boss rises in slowly before the fight starts.
    if (widget.tower.isLast(_engine.floor) &&
        _engine.state == BattleState.running) {
      _entranceLeft = finalEntranceSeconds;
    }
    _bossAppears();
  }

  /// How far a destroyed boss has faded out: 0 just beaten, 1 gone. It
  /// shakes harder and grows fainter until the last blast has passed.
  double get _dissolve {
    if (_blasts.isEmpty) return 1;
    return (_holdTime / (_blasts.last + vanishSeconds)).clamp(0.0, 1.0);
  }

  /// Seconds since each blast that has gone off (its ring's age).
  List<double> get _ripples => [
    for (final b in _blasts)
      if (_holdTime >= b) _holdTime - b,
  ];

  /// Seconds since the B1000 boss was destroyed while its finale plays
  /// ([finaleSeconds]), null otherwise. The run ends once it is over.
  double? _finale;

  /// Starts the finale after the killing blow on B1000.
  void _startFinale() {
    _finale = 0;
    _blasts = finaleBlasts;
    _attacks.clear();
    _hitFlash = 0;
    _burst = 0;
    _counter = 0;
    _floorLife = 0;
    musicChanged();
  }

  /// Seconds since each finale blast that has gone off (its ring's age).
  List<double> get _finaleRipples => [
    for (final b in _blasts)
      if (_finale! >= b) _finale! - b,
  ];

  /// Seconds since the boss on this floor appeared (for the red alert).
  double _alertTime = 0;

  /// Seconds left of the B1000 boss's slow entrance ([finalEntranceSeconds]).
  double _entranceLeft = 0;

  bool get _entering => _entranceLeft > 0;

  /// The B1000 boss's entrance: 0 just arrived, 1 in place.
  double get _entrance => 1 - _entranceLeft / finalEntranceSeconds;

  /// Fast-forward the player picked (x1 / x4).
  double _speed = 1;

  /// x1 is forced on B1000 until it has been cleared once. Debug runs
  /// outside the game (no [GameScope]) are never held.
  bool get _speedLocked {
    final game = GameScope.maybeOf(context);
    return game != null &&
        speedLockedOn(
          _engine.floor,
          bestCleared: game.bestClearedOn(widget.tower),
          tower: widget.tower,
        );
  }

  /// The tutorial's dive: it ends on [PracticeScope.lastFloor].
  late final bool _practice = PracticeScope.active(context);

  /// The tutorial fights B1 at x1. The next enemy then waits until the player
  /// has switched to x4, so the lesson cannot be missed.
  bool get _waitsForSpeed => _practice && _speed == 1 && _engine.floor > 1;

  void _toggleSpeed() {
    PracticeScope.done(context, 'battle-speed');
    // A second tap in the tutorial must not go back to x1.
    setState(() => _speed = _speed == 1 || _practice ? 4 : 1);
  }

  /// The speed the battle actually runs at.
  double get _runSpeed => _speedLocked ? 1 : _speed;

  @override
  void initState() {
    super.initState();
    _engine = BattleEngine(
      hardware: widget.hardware,
      files: widget.files,
      lastFloor: _practice ? PracticeScope.lastFloor : null,
      startFloor: widget.startFloor,
      tower: widget.tower,
    );
    _ticker = createTicker(_onTick)..start();
    _bossAppears();
  }

  /// Starts the red alert and its alarm if this floor has a boss.
  void _bossAppears() {
    _alertTime = 0;
    final alarm = alertFor(_engine.rank);
    if (alarm != null) Sound.fx(alarm);
  }

  /// Sounds for one tick: a defeated enemy, a boss coming in, the
  /// boss's disruption, the last five seconds and the end of the run.
  void _sound(int floorBefore, int skillsBefore) {
    final e = _engine;
    if (e.skillsUsed > skillsBefore) Sound.fx(Sfx.disrupt);
    if (floorBefore != e.floor || e.state == BattleState.cleared) {
      if (e.state == BattleState.cleared &&
          widget.tower.isLast(e.floor) &&
          !MediaQuery.disableAnimationsOf(context)) {
        // The last boss goes slowly: it blows up and fades, then the ship
        // takes back the control core.
        Sound.fx(Sfx.bossDown);
        _startFinale();
      } else if (e.state == BattleState.cleared) {
        Sound.fx(Sfx.enemyDown);
        Sound.fx(Sfx.victory);
      } else {
        // A strong build on x4 can clear several floors in one frame:
        // the strongest enemy among them decides the sound.
        var beatenFloor = floorBefore;
        for (var f = floorBefore; f < e.floor; f++) {
          if (rankForFloor(f).index > rankForFloor(beatenFloor).index) {
            beatenFloor = f;
          }
        }
        final beaten = rankForFloor(beatenFloor);
        Sound.fx(downFor(beaten));
        final hold = defeatHold(beaten);
        if (hold > Duration.zero) {
          // The boss blows up in a chain of blasts; the next enemy only
          // comes in once they and their sound are over.
          _holdLeft = hold.inMicroseconds / 1e6;
          _holdTime = 0;
          _blasts = blastsFor(beaten);
          // No beam or white flash on the beaten boss: it only shakes,
          // fades and sends out rings.
          _hitFlash = 0;
          _burst = 0;
          _beatenFloor = beatenFloor;
          _beatenMaxHp = enemyHpForFloor(beatenFloor, widget.tower);
        } else {
          if (MediaQuery.disableAnimationsOf(context)) {
            _bossAppears();
          } else {
            // The ship moves on to the next floor before the next fight.
            _setOff(beatenFloor);
          }
          _floor = _engine.floor;
          musicChanged();
        }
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

  /// Plays [cue]: its sound and its drawing.
  void _show(AttackCue cue, double seconds) {
    Sound.fx(Sfx.attacks[cue]!);
    // Bound overdraw even at 4x with a fast CPU.
    if (_attacks.length >= 4) _attacks.removeAt(0);
    _attacks.add(AttackFx(cue, seconds));
  }

  void _onTick(Duration now) {
    final dt = (now - _last).inMicroseconds / 1e6;
    _last = now;
    final route = ModalRoute.of(context);
    if (route?.isCurrent == false) return;
    // The clock waits while the dive into cyberspace is still playing.
    if (route?.animation?.isCompleted == false) return;
    final seconds = now.inMicroseconds / 1e6;
    _attacks.removeWhere((fx) => fx.progress(seconds) >= 1);
    _burst = (_burst - dt / _burstSeconds).clamp(0, 1);
    _alertTime += dt;
    _combo.pass(dt);
    if (_finale case final before?) {
      final now = before + dt;
      _finale = now;
      // The core is taken in: the win sounds.
      final taken = finaleRecoverStart + finaleRecoverSeconds * .8;
      if (before < taken && now >= taken) Sound.fx(Sfx.victory);
      if (now >= finaleSeconds) {
        _finish();
      } else {
        setState(() {});
      }
      return;
    }
    if (_holding) {
      // A boss was just destroyed: the battle stands still while it blows
      // up, then the next floor comes in.
      _holdLeft = math.max(0, _holdLeft - dt);
      _holdTime += dt;
      _hitFlash = 0;
      _burst = 0;
      // A floor number still flashing from the boss's arrival fades out.
      _floorLife = (_floorLife - dt / .52).clamp(0, 1);
      if (_holdLeft == 0) {
        _floor = _engine.floor;
        musicChanged();
        // Once the boss is gone, the ship moves on.
        if (MediaQuery.disableAnimationsOf(context)) {
          _floorLife = 1;
          _bossAppears();
        } else {
          _setOff(_beatenFloor);
        }
      }
      setState(() {});
      return;
    }
    if (_travelling) {
      // Moving on: the battle waits until the ship reaches the next floor.
      _travelLeft = math.max(0, _travelLeft - dt * math.sqrt(_runSpeed));
      _hitFlash = 0;
      _floorLife = 0;
      if (_travelLeft == 0) _arrive();
      setState(() {});
      return;
    }
    if (_entering) {
      // The B1000 boss rises in: the battle waits until it is in place.
      _entranceLeft = math.max(0, _entranceLeft - dt);
      _hitFlash = 0;
      _floorLife = (_floorLife - dt / .52).clamp(0, 1);
      setState(() {});
      return;
    }
    if (_waitsForSpeed) {
      _hitFlash = 0;
      _floorLife = (_floorLife - dt / .52).clamp(0, 1);
      setState(() {});
      return;
    }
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
    final skillNext = _engine.nextSkill;
    final shieldsBefore = _engine.shields;
    _pulse = (_pulse - dt * 2.6).clamp(0, 1);
    final events = _engine.tick(
      (dt.clamp(0, 0.1)) * _runSpeed,
      onActivation: (chip) {
        _pulse = 1;
        _chip = chip;
        if (chip.isAction) return;
        // The 補助 chips of the expansion have an effect of their own.
        if (AttackCue.byChip[chip] case final cue?) {
          _show(cue, seconds);
        } else {
          Sound.fx(Sfx.chipRun);
        }
      },
      onAction: (chip) {
        _chip = chip;
        _show(AttackCue.byChip[chip]!, seconds);
      },
    );
    if (events.any(
      (e) => e.damage > 0 && e.source?.effect == BlockEffect.virus,
    )) {
      Sound.fx(Sfx.hit);
    }
    _sound(before, skillsBefore);
    if (_combo.update(_engine.combo, _engine.comboBonus) case final fx?) {
      Sound.fx(fx);
    }
    setState(() {
      if (_engine.skillsUsed > skillsBefore) {
        _counter = 1;
        _counterSkill = skillNext;
        _counterBlocked =
            before == _engine.floor && _engine.shields < shieldsBefore;
      } else {
        _counter =
            (_counter -
                    dt /
                        enemyAttackSeconds(
                          enemyAttackTierFor(
                            widget.tower.sceneFloor(_engine.floor),
                          ),
                        ))
                .clamp(0, 1);
      }
      if ((before != _engine.floor || _engine.state == BattleState.cleared) &&
          !_holding &&
          _finale == null &&
          !MediaQuery.disableAnimationsOf(context)) {
        _defeated = before;
        _burst = 1;
      }
      _floorLife = before != _engine.floor && !_between
          ? 1
          : (_floorLife - dt / .52).clamp(0, 1);
      _hitFlash = (_hitFlash - dt * 3.3).clamp(0, 1);
      final damage = events.fold(0, (sum, e) => addAmounts(sum, e.damage));
      if (damage > 0 && !_holding && _finale == null) {
        _damage = damage;
        _hits = events.fold(0, (sum, e) => sum + e.hits);
        _hitFlash = 1;
      }
    });
    if (_engine.state != BattleState.running &&
        _finale == null &&
        !(_engine.state == BattleState.cleared && _burst > 0)) {
      _finish();
    }
  }

  void _finish() {
    if (_finished) return;
    _finished = true;
    _ticker.stop();
    final game = GameScope.maybeOf(context);
    final reverseWasOpen = game?.reverseUnlocked ?? true;
    final endlessWasOpen = game?.endlessUnlocked ?? true;
    final stockWasIn = game?.expansionUnlocked ?? true;
    final reward = widget.onRunEnd?.call(
      _engine.floor,
      startFloor: widget.startFloor,
      floorsCleared: _engine.floorsCleared,
      tower: widget.tower,
    );
    final goldFactor = game?.goldFactor ?? 1;
    // With ad removal, 報酬2倍 needs neither an ad nor a tap.
    final doubled =
        game != null && game.adsRemoved && reward != null && reward.gold > 0;
    if (doubled) game.claimDoubleReward(reward);
    final result = MaterialPageRoute<void>(
      builder: (_) => ResultScreen(
        floorReached: _engine.floor,
        state: _engine.state,
        hardware: widget.hardware,
        files: widget.files,
        startFloor: widget.startFloor,
        tower: widget.tower,
        unlocks: [
          if (!reverseWasOpen && game!.reverseUnlocked) Unlock.reverse,
          if (!stockWasIn && game!.expansionUnlocked) Unlock.newStock,
          if (!endlessWasOpen && game!.endlessUnlocked) Unlock.endless,
        ],
        goldEarned: reward?.gold,
        goldFactor: goldFactor,
        doubled: doubled,
        chipsEarned: reward?.chips,
        chipDrops: reward?.drops ?? const [],
        onRunEnd: widget.onRunEnd,
      ),
    );
    // The first time B1000 is cleared in a real run, the ending story of
    // that side plays before the result.
    final reverse = widget.tower == Tower.reverse;
    if (_engine.state == BattleState.cleared &&
        widget.onRunEnd != null &&
        !_practice &&
        game != null &&
        !(reverse ? game.reverseEndingSeen : game.endingSeen)) {
      void done(BuildContext context) =>
          Navigator.of(context).pushReplacement(result);
      final StoryScreen ending;
      if (reverse) {
        game.markReverseEndingSeen();
        ending = StoryScreen.reverseEnding(onDone: done);
      } else {
        game.markEndingSeen();
        ending = StoryScreen.ending(onDone: done);
      }
      Navigator.of(context).pushReplacement(
        _finale == null
            ? MaterialPageRoute<void>(builder: (_) => ending)
            : _fromWhite(ending),
      );
      return;
    }
    Navigator.of(context).pushReplacement(
      _finale == null ? result : _fromWhite(result.builder(context)),
    );
  }

  /// After the finale's whiteout, the next screen comes in slowly out of
  /// the white.
  static Route<void> _fromWhite(Widget page) => PageRouteBuilder<void>(
    transitionDuration: const Duration(milliseconds: 1200),
    pageBuilder: (_, _, _) => page,
    transitionsBuilder: (_, a, _, child) => FadeTransition(
      opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
      child: child,
    ),
  );

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final e = _engine;
    final midSkills = bossSkillsFor(startFloorStep, widget.tower);
    final bossSkills = bossSkillsFor(maxFloor, widget.tower);
    final screen = Scaffold(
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
                                  [
                                    'FLOOR ${floorLabel(_between ? _beatenFloor : e.floor, widget.tower)}',
                                    if (e.lastFloor ?? widget.tower.lastFloor
                                        case final last?)
                                      floorLabel(last, widget.tower),
                                  ].join(' / '),
                                  style: const TextStyle(
                                    fontSize: Fs.title,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                            if (!_between && e.rank != EnemyRank.normal)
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
                                tr(
                                  '${floorLabel(e.floor, widget.tower)} の妨害',
                                  '${floorLabel(e.floor, widget.tower)} disruptions',
                                ),
                                e.nextSkill == null
                                    ? tr(
                                        'この敵は妨害を使いません。中ボスは${midSkills.length}種類、ボスは次の${bossSkills.length}種類の妨害を順番に使います。\n${bossSkills.map(disruptSummary).join("\n")}',
                                        'This enemy uses no disruptions. Mid-bosses use ${midSkills.length}; big bosses use these ${bossSkills.length} in turn.\n${bossSkills.map(disruptSummary).join("\n")}',
                                      )
                                    : tr(
                                        '${bossSkillsFor(e.floor, widget.tower).map(disruptSummary).join("\n")}\nここで次の妨害と発動までの秒数を確認できます。',
                                        '${bossSkillsFor(e.floor, widget.tower).map(disruptSummary).join("\n")}\nHere you can see the next disruption and the seconds until it fires.',
                                      ),
                              ),
                              for (final s in bossSkills)
                                Tip('duel', s.label, disruptDetail(s)),
                              Tip(
                                'disruption-bar',
                                tr('シールド', 'Shield'),
                                tr(
                                  'ファイアウォールで妨害を1回防げます。自機下のマークは受けている妨害と残り時間です。',
                                  'Firewall blocks one disruption. The marks under your device show the disruptions on you and their time left.',
                                ),
                              ),
                              Tip(
                                'combo',
                                tr('コンボ', 'Combo'),
                                tr(
                                  '敵に当てたヒットの数です。$comboStepコンボごとに、与えるダメージが${(comboBonusStep * 100).round()}%ずつ上がります（最大+${(comboBonusMax * 100).round()}%）。次の階層へ進むと0に戻ります。',
                                  'The number of hits landed. Every $comboStep of them add ${(comboBonusStep * 100).round()}% to your damage (up to +${(comboBonusMax * 100).round()}%). It goes back to 0 on the next floor.',
                                ),
                              ),
                              Tip(
                                'battle-controls',
                                tr('速度と帰還', 'Speed and return'),
                                tr(
                                  '速度を1倍・4倍に切り替えられます。帰還すると、それまでに倒した敵の報酬を受け取れます。',
                                  'Switch between x1 and x4 speed. Return to collect the rewards for the enemies beaten so far.',
                                ),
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
                          label: tr('残り時間', 'Time left'),
                          valueText:
                              '${e.timeLeft.toStringAsFixed(1)} / ${floorTimeLimit.toStringAsFixed(1)}s',
                          value: e.timeLeft / floorTimeLimit,
                        ),
                        // The enemy HP sits right under the time so both are read
                        // in one glance.
                        const SizedBox(height: 4),
                        Meter(
                          key: const Key('battle-hp'),
                          label: tr('敵HP', 'Enemy HP'),
                          valueText: _between
                              ? '0 / ${shortNumber(_beatenMaxHp)}'
                              : '${shortNumber(e.enemyHp)} / ${shortNumber(e.enemyMaxHp)}',
                          value: _between || e.enemyMaxHp == 0
                              ? 0
                              : e.enemyHp / e.enemyMaxHp,
                          color: p.design == DesignTheme.mono ? p.ink : p.enemy,
                        ),
                        const SizedBox(height: 6),
                        _DisruptionBar(engine: e, between: _between),
                        const SizedBox(height: 6),
                        Expanded(
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              TowerTint(
                                widget.tower,
                                child: Duel(
                                  tower: widget.tower,
                                  defeated: _travelling
                                      ? _beatenFloor
                                      : _defeated,
                                  burst: _burst,
                                  shields: e.shields,
                                  attacks: List.unmodifiable(_attacks),
                                  floor: _holding ? _beatenFloor : e.floor,
                                  rank: _holding
                                      ? rankForFloor(_beatenFloor)
                                      : e.rank,
                                  time: _last.inMicroseconds / 1e6,
                                  hit: _hitFlash,
                                  damage: _damage,
                                  hits: _hits,
                                  chip: _chip,
                                  pulse: _pulse,
                                  counter: _counter,
                                  counterSkill: _counterSkill,
                                  counterBlocked: _counterBlocked,
                                  dissolve: _finale != null
                                      ? finaleFade(_finale!)
                                      : _holding
                                      ? _dissolve
                                      : null,
                                  ripples: _finale != null
                                      ? _finaleRipples
                                      : _holding
                                      ? _ripples
                                      : const [],
                                  finale: _finale,
                                  travel: _travelling ? _travel : null,
                                  entrance: _entering ? _entrance : null,
                                ),
                              ),
                              ComboMeter(_combo),
                              Align(
                                alignment: const Alignment(-1, .78),
                                child: FractionallySizedBox(
                                  widthFactor: .40,
                                  child: _ReceivedEffects(engine: e),
                                ),
                              ),
                              // Between floors it is still the beaten
                              // floor: the next one shows on arrival.
                              if (_floorLife > 0)
                                FloorFlash(
                                  _between ? _beatenFloor : e.floor,
                                  _floorLife,
                                  tower: widget.tower,
                                  key: const Key('floor-flash'),
                                ),
                            ],
                          ),
                        ),

                        _BlockStrip(
                          runners: e.runners,
                          onInspect: (runner, index) =>
                              setState(() => _detail = (runner, index)),
                        ),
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
                          key: const Key('battle-speed'),
                          style: secondaryButton(),
                          // B1000 is fought at x1 until it is cleared once.
                          onPressed: _speedLocked ? null : _toggleSpeed,
                          child: Text(
                            _speedLocked
                                ? tr('速度 x1（固定）', 'Speed x1 (fixed)')
                                : tr(
                                    '速度 x${_speed.toStringAsFixed(0)}',
                                    'Speed x${_speed.toStringAsFixed(0)}',
                                  ),
                          ),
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
                          child: Text(tr('帰還', 'Return')),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (_detail case (final runner, final index)) ...[
              ModalBarrier(
                color: Colors.transparent,
                onDismiss: _closeDetail,
                semanticsLabel: MaterialLocalizations.of(context)
                    .modalBarrierDismissLabel,
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: PopScope<void>(
                  canPop: false,
                  onPopInvokedWithResult: (didPop, result) {
                    if (!didPop) _closeDetail();
                  },
                  child: FractionallySizedBox(
                    heightFactor: .54,
                    alignment: Alignment.bottomCenter,
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: SingleChildScrollView(
                        key: const Key('block-detail'),
                        padding: const EdgeInsets.all(12),
                        child: BlockDetailBody(
                          type: runner.file.blocks[index],
                          level: runner.file.levelAt(index),
                          onClose: _closeDetail,
                          note: runner.corrupted.contains(index)
                              ? tr(
                                  'データ破損中：威力が下がっています',
                                  'Data corrupted: power is down',
                                )
                              : null,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
            if (!_between && _finale == null)
              EmergencyAlert(
                rank: e.rank,
                elapsed: _alertTime,
                intro: alertSeconds(e.rank),
              ),
          ],
        ),
      ),
    );
    // The finale whites out the whole screen, edge to edge, into the
    // ending; nothing can be tapped while it plays.
    if (_finale case final t?) {
      return Stack(
        fit: StackFit.expand,
        children: [
          AbsorbPointer(child: screen),
          if (finaleWhite(t) > 0)
            ColoredBox(
              key: const Key('finale-whiteout'),
              color: Colors.white.withValues(alpha: finaleWhite(t)),
            ),
        ],
      );
    }
    return screen;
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
  const _BlockStrip({required this.runners, required this.onInspect});
  final void Function(ProgramRunner, int) onInspect;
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
                    onTap: () => onInspect(runners[r], i),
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
  const _DisruptionBar({required this.engine, required this.between});
  final BattleEngine engine;

  /// Between floors: the next boss's disruption waits until arrival.
  final bool between;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final e = engine;
    String s(double v) => '${v.toStringAsFixed(1)}s';
    final parts = [
      if (!between)
        if (e.nextSkill case final skill?)
          tr(
            '次: ${skill.label} ${s(e.nextSkillIn!)}',
            'Next: ${skill.label} ${s(e.nextSkillIn!)}',
          ),

      tr('シールド ${e.shields}', 'Shield ${e.shields}'),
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
        (
          Icons.ac_unit,
          tr('フリーズ', 'Freeze'),
          e.frozenLeft,
          const Color(0xff8eeeff),
        ),
      if (e.clockDownLeft > 0)
        (
          Icons.speed,
          tr(
            '速度−${((1 - clockDownSpeedFactor) * 100).round()}%',
            'Speed −${((1 - clockDownSpeedFactor) * 100).round()}%',
          ),
          e.clockDownLeft,
          const Color(0xffffbc65),
        ),
      if (e.corruptLeft > 0)
        (
          Icons.broken_image_outlined,
          tr(
            '威力−${((1 - corruptPowerFactor) * 100).round()}%',
            'Power −${((1 - corruptPowerFactor) * 100).round()}%',
          ),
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
