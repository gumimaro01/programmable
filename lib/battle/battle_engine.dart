import 'dart:math' as math;

import 'balance.dart';
import 'blocks.dart';
import 'hardware.dart';
import 'program.dart';

/// Something that happened during a tick, for the UI log.
class BattleEvent {
  const BattleEvent(this.message, {this.damage = 0});
  final String message;
  final int damage;
  @override
  String toString() => message;
}

/// An attack or special block that just finished processing. The engine
/// turns it into damage, because damage can depend on the enemy.
class ActionRun {
  const ActionRun({
    required this.block,
    required this.viaLoop,
    required this.powerFactor,
    required this.hits,
    required this.basePower,
    this.level = 0,
  });

  final BlockType block;

  /// Fusion level of the block that ran.
  final int level;
  final bool viaLoop;

  /// 1 + the summed power bonuses of the MOD blocks before it.
  final double powerFactor;
  final int hits;

  /// Power per hit before enemy-dependent multipliers (コンボ and フィナーレ
  /// are worked out by the runner).
  final int basePower;
}

/// A MOD block that adds time to the floor timer (タイムエクステンド). The
/// engine applies it, because the timer belongs to the floor.
class TimeBonus {
  TimeBonus(this.block, this.seconds, {required this.viaLoop, double? cap})
    : cap = cap ?? block.cap;
  final BlockType block;
  final double seconds;
  final bool viaLoop;

  /// Most seconds this block can add per floor (raised by fusion).
  final double cap;
}

/// Runs one program file on one RAM stick.
///
/// A block's effect fires when its processing time finishes. Every block
/// takes `0.5s / cpuSpeed`. MOD blocks collect power, speed and hit bonuses
/// that the next attack or special block uses up: bonuses add together, the
/// power bonus multiplies that block's damage and the speed bonus shortens
/// (or lengthens) its processing time. ウォームアップ speeds up every block of
/// the file until the floor changes.
class ProgramRunner {
  ProgramRunner(this.file, this.cpuSpeed) : assert(file.blocks.isNotEmpty) {
    _startBlock();
  }

  final ProgramFile file;
  final double cpuSpeed;

  /// Index of the block being processed.
  int index = 0;

  /// Seconds spent on the current block so far.
  double elapsed = 0;

  /// Total processing time of the current block.
  double duration = 0;

  // MOD bonuses waiting for the next attack or special block.
  double _pendingPower = 0;
  double _pendingSpeed = 0;
  int _pendingHits = 0;

  // Bonuses locked in for the block being processed.
  double _currentPower = 0;
  int _currentHits = 0;

  /// ウォームアップ speed bonus for this floor.
  double warmUp = 0;

  /// Attacks and specials run since the last combo-type block.
  int comboStreak = 0;

  /// Runs of each slot on this floor, for stacking blocks (蓄積).
  final Map<int, int> _stackRuns = {};

  BlockType get current => file.blocks[index];

  double get remaining => duration - elapsed;

  double get progress => duration <= 0 ? 1 : (elapsed / duration).clamp(0, 1);

  /// Power bonus waiting for the next attack (+1.0 = +100%).
  double get pendingPower => _pendingPower;

  /// Speed bonus waiting for the next attack.
  double get pendingSpeed => _pendingSpeed;

  /// The block a loop-type block at [i] re-runs: the block
  /// [BlockType.ticks] places before it (ループ: 1, バックトラック: 2),
  /// wrapping around the file. Returns null if that is also a loop.
  BlockType? loopTarget(int i) {
    final t = loopTargetIndex(i);
    return t == null ? null : file.blocks[t];
  }

  /// Position of the block a loop-type block at [i] re-runs, or null.
  int? loopTargetIndex(int i) {
    final n = file.blocks.length;
    final back = math.max(1, file.blocks[i].ticks);
    final t = ((i - back) % n + n) % n;
    return file.blocks[t].isLoop ? null : t;
  }

  /// Position of the block whose effect the current slot actually uses.
  int? get _effectiveIndex => current.isLoop ? loopTargetIndex(index) : index;

  /// The block whose effect the current slot actually uses.
  BlockType? get _effective {
    final i = _effectiveIndex;
    return i == null ? null : file.blocks[i];
  }

  /// Fusion level of the block whose effect the current slot uses. A loop
  /// re-runs its target at the target's level.
  int get _effectiveLevel {
    final i = _effectiveIndex;
    return i == null ? 0 : file.levelAt(i);
  }

  /// Processing time of one block at [cpuSpeed] with a summed speed bonus
  /// (+0.3 = 30% faster, -0.2 = 20% slower).
  static double blockSeconds(double cpuSpeed, {double speedBonus = 0}) {
    final factor = math.max(minSpeedFactor, 1 + speedBonus);
    return baseBlockSeconds / (cpuSpeed * factor);
  }

  void _startBlock() {
    final eff = _effective;
    var speed = 0.0;
    if (eff != null && eff.isAction) {
      speed = _pendingSpeed;
      _currentPower = _pendingPower;
      _currentHits = _pendingHits;
      _pendingPower = 0;
      _pendingSpeed = 0;
      _pendingHits = 0;
    }
    final warm = 1 + warmUp;
    duration = blockSeconds(cpuSpeed * warm, speedBonus: speed);
    elapsed = 0;
  }

  /// Called by the engine when a new floor starts.
  void enterFloor() {
    warmUp = 0;
    _stackRuns.clear();
  }

  /// Advances by [dt], which must not exceed [remaining]. Returns what the
  /// finished block did, if it finished: a [BattleEvent] for a MOD block, a
  /// [TimeBonus] for タイムエクステンド or an [ActionRun] for an attack or
  /// special block.
  Object? advance(double dt) {
    elapsed += dt;
    if (remaining > 1e-9) return null;
    final result = _finishBlock();
    index = (index + 1) % file.blocks.length;
    _startBlock();
    return result;
  }

  Object _finishBlock() {
    final eff = _effective;
    final viaLoop = current.isLoop;
    final prefix = viaLoop ? '${current.label}→' : '';
    if (eff == null) return BattleEvent('${current.label}（対象なし）');
    final lv = _effectiveLevel;
    if (eff.isAction) {
      final power = eff.powerAt(lv);
      final base = switch (eff.effect) {
        BlockEffect.combo => power * (1 + comboStreak),
        BlockEffect.finale => power * file.blocks.length,
        BlockEffect.stack =>
          power +
              math
                  .min(
                    eff.capAt(lv),
                    eff.perUnitAt(lv) * (_stackRuns[index] ?? 0),
                  )
                  .round(),
        BlockEffect.solo when file.blocks.length <= eff.threshold =>
          (power * eff.mul).round(),
        _ => power,
      };
      if (eff.effect == BlockEffect.stack) {
        _stackRuns[index] = (_stackRuns[index] ?? 0) + 1;
      }
      comboStreak = eff.effect == BlockEffect.combo ? 0 : comboStreak + 1;
      return ActionRun(
        block: eff,
        viaLoop: viaLoop,
        powerFactor: math.max(minPowerFactor, 1 + _currentPower),
        hits: eff.hits + _currentHits,
        basePower: base,
        level: lv,
      );
    }
    if (eff.effect == BlockEffect.warmUp) {
      // A weaker warm-up never lowers what a stronger one already reached.
      warmUp = math.max(
        warmUp,
        math.min(eff.capAt(lv), warmUp + eff.perUnitAt(lv)),
      );
      return BattleEvent('$prefix${eff.label}：処理速度+${_pct(warmUp)}（この階層）');
    }
    if (eff.effect == BlockEffect.timeExtend) {
      return TimeBonus(
        eff,
        eff.perUnitAt(lv),
        viaLoop: viaLoop,
        cap: eff.capAt(lv),
      );
    }
    final powerBonus = eff.powerBonusAt(lv);
    final speedBonus = eff.speedBonusAt(lv);
    _pendingPower += powerBonus;
    _pendingSpeed += speedBonus;
    _pendingHits += eff.extraHits;
    final parts = [
      if (powerBonus != 0) '威力${_signed(powerBonus)}',
      if (speedBonus != 0) '処理速度${_signed(speedBonus)}',
      if (eff.extraHits != 0) 'ヒット+${eff.extraHits}',
    ];
    return BattleEvent('$prefix${eff.label}：次の攻撃 ${parts.join('、')}');
  }

  static String _pct(double v) => '${(v * 100).round()}%';
  static String _signed(double v) => v >= 0 ? '+${_pct(v)}' : '-${_pct(-v)}';
}

/// Damage over time from a virus-type block on the current enemy.
class _Dot {
  _Dot(this.label, this.damage, this.ticksLeft, this.interval)
    : nextIn = interval;
  final String label;
  final int damage;
  final double interval;
  int ticksLeft;
  double nextIn;
}

enum BattleState { running, timeOver, retreated, cleared }

/// The whole battle: floors, enemy HP, timer and all running programs.
class BattleEngine {
  BattleEngine({
    required this.hardware,
    required List<ProgramFile> files,
    this.startFloor = 1,
  }) : runners = [
         for (final f in files.take(hardware.ramCount))
           ProgramRunner(f, hardware.cpuSpeed),
       ] {
    if (runners.isEmpty) {
      throw ArgumentError('実行するプログラムファイルがありません');
    }
    for (var i = 0; i < runners.length; i++) {
      final errors = runners[i].file.validate(
        ssdBlocks: hardware.ssdBlocks,
        ramGb: hardware.ramGb[i],
      );
      if (errors.isNotEmpty) {
        throw ArgumentError('${runners[i].file.name}: ${errors.join(', ')}');
      }
    }
    if (startFloor < 1 || startFloor > maxFloor) {
      throw ArgumentError.value(startFloor, 'startFloor');
    }
    _enterFloor(startFloor);
  }

  final Hardware hardware;

  /// Floor the run starts on.
  final int startFloor;
  final List<ProgramRunner> runners;

  int floor = 1;
  int enemyMaxHp = 0;
  int enemyHp = 0;
  double timeLeft = floorTimeLimit;
  BattleState state = BattleState.running;

  /// Total battle time across all floors.
  double totalTime = 0;

  EnemyRank get rank => rankForFloor(floor);

  /// Highest floor fully cleared.
  int get floorsCleared => state == BattleState.cleared ? maxFloor : floor - 1;

  /// ウイルス damage ticking on the current enemy.
  final List<_Dot> _dots = [];

  /// True until the first hit lands on this floor (for 先制).
  bool _firstHitPending = true;

  /// Seconds added to this floor's timer by タイムエクステンド.
  double _extraTime = 0;

  void _enterFloor(int f) {
    floor = f;
    enemyMaxHp = enemyHpForFloor(f);
    enemyHp = enemyMaxHp;
    timeLeft = floorTimeLimit;
    _dots.clear();
    _firstHitPending = true;
    _extraTime = 0;
    for (final r in runners) {
      r.enterFloor();
    }
  }

  void retreat() {
    if (state == BattleState.running) state = BattleState.retreated;
  }

  /// Advances the battle by [dt] seconds and returns what happened, in order.
  /// Events are resolved exactly, so a big [dt] gives the same result as many
  /// small ones.
  List<BattleEvent> tick(double dt) {
    final events = <BattleEvent>[];
    var left = dt;
    while (left > 1e-12 && state == BattleState.running) {
      var next = runners.map((r) => r.remaining).reduce(math.min);
      for (final d in _dots) {
        next = math.min(next, d.nextIn);
      }
      final step = math.min(left, math.min(next, timeLeft));
      left -= step;
      timeLeft -= step;
      totalTime += step;
      final dots = [..._dots];
      for (final d in dots) {
        d.nextIn -= step;
      }

      for (final r in runners) {
        final result = r.advance(math.min(step, r.remaining));
        if (result is BattleEvent) events.add(result);
        if (result is TimeBonus) _extendTime(result, events);
        if (result is ActionRun) _act(result, events);
        if (state != BattleState.running) return events;
      }

      // Dots from a floor that was cleared during this step are gone.
      for (final d in dots) {
        if (!_dots.contains(d) || d.nextIn > 1e-9) continue;
        d.ticksLeft--;
        d.nextIn = d.interval;
        if (d.ticksLeft <= 0) _dots.remove(d);
        events.add(
          BattleEvent('${d.label} → ${d.damage} DMG', damage: d.damage),
        );
        _hit(d.damage, events);
        if (state != BattleState.running) return events;
      }

      if (timeLeft <= 1e-9 && state == BattleState.running) {
        timeLeft = 0;
        state = BattleState.timeOver;
        events.add(BattleEvent('タイムオーバー（${floor}F）'));
      }
    }
    return events;
  }

  /// Damage of one hit of [run] against the current enemy.
  int damageOf(ActionRun run) {
    final b = run.block;
    var power = run.basePower.toDouble();
    final bool boosted = switch (b.effect) {
      BlockEffect.sniper => rank != EnemyRank.normal,
      BlockEffect.bossHunter => rank == EnemyRank.boss,
      BlockEffect.mobHunter => rank == EnemyRank.normal,
      BlockEffect.execute => enemyHp <= enemyMaxHp * b.threshold,
      BlockEffect.opener => enemyHp >= enemyMaxHp * b.threshold - 1e-9,
      BlockEffect.firstStrike => _firstHitPending,
      BlockEffect.lastSpurt => timeLeft <= b.threshold + 1e-9,
      _ => false,
    };
    if (boosted) power *= b.mul;
    switch (b.effect) {
      case BlockEffect.overflow:
        power += b.perUnitAt(run.level) * timeLeft.floor();
      case BlockEffect.floorScale:
        power += (floor / b.perUnit).floor();
      case BlockEffect.parallel:
        power *= runners.length;
      default:
        break;
    }
    return (power * run.powerFactor).round();
  }

  void _act(ActionRun run, List<BattleEvent> events) {
    final prefix = run.viaLoop ? 'ループ→' : '';
    final bonus = run.powerFactor != 1 ? ' x${_fmt(run.powerFactor)}' : '';
    final b = run.block;
    if (b.effect == BlockEffect.virus) {
      final dmg = math.max(1, (run.basePower * run.powerFactor).round());
      for (var i = 0; i < run.hits; i++) {
        _dots.add(_Dot(b.label, dmg, b.ticks, b.interval));
      }
      final n = run.hits > 1 ? ' x${run.hits}' : '';
      final every = b.interval == 1 ? '毎秒' : '${_fmt(b.interval)}秒ごと';
      events.add(
        BattleEvent('$prefix${b.label}$bonus$n：$every$dmg DMG×${b.ticks}'),
      );
      return;
    }
    for (var i = 0; i < run.hits; i++) {
      final dmg = damageOf(run);
      final n = run.hits > 1 ? ' (${i + 1}/${run.hits})' : '';
      events.add(
        BattleEvent(
          '$prefix${run.block.label}$bonus$n → $dmg DMG',
          damage: dmg,
        ),
      );
      _hit(dmg, events, carry: b.effect == BlockEffect.pierce);
      if (state != BattleState.running) return;
    }
  }

  void _extendTime(TimeBonus t, List<BattleEvent> events) {
    final prefix = t.viaLoop ? 'ループ→' : '';
    final add = math.max(0.0, math.min(t.seconds, t.cap - _extraTime));
    _extraTime += add;
    timeLeft += add;
    events.add(
      BattleEvent(
        add > 0
            ? '$prefix${t.block.label}：制限時間+${_fmt(add)}秒'
            : '$prefix${t.block.label}：この階層ではもう延長できない',
      ),
    );
  }

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  /// Deals [damage] to the current enemy. With [carry] (貫通), damage left
  /// over after a kill hits the next floor's enemy.
  void _hit(int damage, List<BattleEvent> events, {bool carry = false}) {
    _firstHitPending = false;
    final over = damage - enemyHp;
    enemyHp = math.max(0, enemyHp - damage);
    if (enemyHp > 0) return;
    events.add(BattleEvent('${floor}F 撃破'));
    if (floor >= maxFloor) {
      state = BattleState.cleared;
      return;
    }
    // Seamless: next floor starts immediately. Overkill damage is discarded
    // unless the hit carries it.
    _enterFloor(floor + 1);
    if (carry && over > 0) {
      events.add(BattleEvent('貫通 → $over DMG', damage: over));
      _hit(over, events, carry: true);
    }
  }
}
