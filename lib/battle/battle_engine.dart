import 'dart:math' as math;

import 'balance.dart';
import 'blocks.dart';
import 'hardware.dart';
import 'program.dart';
import '../l10n/l10n.dart';

/// Something that happened during a tick, for the UI log.
class BattleEvent {
  const BattleEvent(
    this.message, {
    this.damage = 0,
    this.hits = 0,
    this.source,
  });
  final BlockType? source;
  final String message;

  /// Damage of all [hits] together. One event covers every hit of a run that
  /// landed on the same enemy.
  final int damage;
  final int hits;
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

/// A MOD block that changes the combo (カウントアップ, テンポアップ, コンボドライブ,
/// コンボキープ). The engine applies it, because the combo belongs to the floor.
class ComboBoost {
  const ComboBoost(this.block, this.level, {required this.viaLoop});
  final BlockType block;
  final int level;
  final bool viaLoop;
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

/// A ファイアウォール block that finished: the engine adds its shields, because
/// shields are shared by every file.
class ShieldCharge {
  const ShieldCharge(this.block, this.cap, {required this.viaLoop});
  final BlockType block;

  /// Shields one run adds.
  int get count => math.max(1, block.ticks);

  /// Most shields this block can bring the pool to.
  final int cap;
  final bool viaLoop;
}

/// Runs the selected program using the pooled RAM.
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

  /// Work done on the current block so far, in seconds at full speed.
  double elapsed = 0;

  /// Total processing time of the current block at full speed.
  double duration = 0;

  /// フリーズ: seconds left before this file processes again.
  double frozen = 0;

  /// Processing rate, below 1 during クロックダウン. Set by the engine.
  double rate = 1;

  /// The combo held. Set by the engine before every step.
  int combo = 0;

  /// Slots hit by データ破損. Cleared by the engine when it wears off.
  final Set<int> corrupted = {};

  // MOD bonuses waiting for the next attack or special block.
  double _pendingPower = 0;
  double _pendingSpeed = 0;
  int _pendingHits = 0;

  // Bonuses locked in for the block being processed.
  double _currentPower = 0;
  int _currentHits = 0;

  /// ウォームアップ speed bonus for this floor.
  double warmUp = 0;

  /// Runs of each slot on this floor, for stacking and cycling blocks (蓄積,
  /// 熱暴走).
  final Map<int, int> _stackRuns = {};

  BlockType get current => file.blocks[index];

  /// Real seconds until this file's current block finishes, counting
  /// フリーズ and クロックダウン.
  double get remaining => frozen + (duration - elapsed) / rate;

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
      speed = pendingSpeed;
      _currentPower = pendingPower;
      _currentHits = _pendingHits;
      _dropPending();
    }
    final warm = 1 + warmUp;
    duration = blockSeconds(cpuSpeed * warm, speedBonus: speed);
    elapsed = 0;
  }

  /// ロールバック: the bonuses waiting for the next attack are lost. Returns
  /// whether there were any. The block being processed keeps its own.
  bool rollback() {
    final had = _pendingPower != 0 || _pendingSpeed != 0 || _pendingHits != 0;
    _dropPending();
    return had;
  }

  void _dropPending() {
    _pendingPower = 0;
    _pendingSpeed = 0;
    _pendingHits = 0;
  }

  /// Called by the engine when a new floor starts.
  void enterFloor() {
    warmUp = 0;
    _stackRuns.clear();
    frozen = 0;
    rate = 1;
    corrupted.clear();
  }

  /// データ破損: marks the strongest attack or special slot not yet
  /// corrupted (power x hits at its fusion level; the first one on a tie).
  /// Returns its position, or null if none is left.
  int? corruptStrongest() {
    int? best;
    var bestPower = -1;
    for (var i = 0; i < file.blocks.length; i++) {
      final b = file.blocks[i];
      if (!b.isAction || corrupted.contains(i)) continue;
      final p = b.powerAt(file.levelAt(i)) * b.hits;
      if (p > bestPower) {
        best = i;
        bestPower = p;
      }
    }
    if (best != null) corrupted.add(best);
    return best;
  }

  /// Advances by [dt], which must not exceed [remaining]. Returns what the
  /// finished block did, if it finished: a [BattleEvent] for a MOD block, a
  /// [TimeBonus] for タイムエクステンド, a [ShieldCharge] for ファイアウォール, a
  /// [ComboBoost] for カウントアップ and its kind or an [ActionRun] for an attack
  /// or special block.
  Object? advance(double dt) {
    if (frozen > 0) {
      final f = math.min(dt, frozen);
      frozen -= f;
      dt -= f;
      if (frozen <= 1e-9) frozen = 0;
    }
    elapsed += dt * rate;
    if (frozen > 0 || duration - elapsed > 1e-9) return null;
    final result = _finishBlock();
    index = (index + 1) % file.blocks.length;
    _startBlock();
    return result;
  }

  Object _finishBlock() {
    final eff = _effective;
    final viaLoop = current.isLoop;
    final prefix = viaLoop ? '${current.label}→' : '';
    if (eff == null) {
      return BattleEvent(
        tr('${current.label}（対象なし）', '${current.label} (no target)'),
      );
    }
    final lv = _effectiveLevel;
    if (eff.isAction) {
      final power = eff.powerAt(lv);
      final base = switch (eff.effect) {
        BlockEffect.combo || BlockEffect.comboSpend =>
          power + math.min(eff.capAt(lv), eff.perUnitAt(lv) * combo).round(),
        BlockEffect.comboGate when combo >= eff.threshold =>
          (power * eff.mul).round(),
        BlockEffect.finale => power * file.blocks.length,
        BlockEffect.stack =>
          power +
              math
                  .min(
                    eff.capAt(lv),
                    eff.perUnitAt(lv) * (_stackRuns[index] ?? 0),
                  )
                  .round(),
        BlockEffect.cycle
            when ((_stackRuns[index] ?? 0) + 1) % eff.ticks == 0 =>
          (power * eff.mul).round(),
        BlockEffect.solo when file.blocks.length <= eff.threshold =>
          (power * eff.mul).round(),
        _ => power,
      };
      if (eff.effect == BlockEffect.stack || eff.effect == BlockEffect.cycle) {
        _stackRuns[index] = (_stackRuns[index] ?? 0) + 1;
      }
      final comboHits = eff.effect == BlockEffect.comboHits
          ? math.min(eff.cap, combo / eff.perUnit).floor()
          : 0;
      // A loop re-running a corrupted slot is corrupted too.
      final corrupt = corrupted.contains(_effectiveIndex)
          ? corruptPowerFactor
          : 1.0;
      return ActionRun(
        block: eff,
        viaLoop: viaLoop,
        powerFactor: math.max(minPowerFactor, 1 + _currentPower) * corrupt,
        // Extra hits come in proportion: +1 doubles the block's own hits.
        hits: (eff.hits + comboHits) * (1 + _currentHits),
        basePower: base,
        level: lv,
      );
    }
    if (eff.effect == BlockEffect.warmUp ||
        eff.effect == BlockEffect.comboFever) {
      final speed = eff.effect == BlockEffect.warmUp
          ? warmUp + eff.perUnitAt(lv)
          : eff.perUnitAt(lv) * (combo ~/ comboStep);
      // A weaker warm-up never lowers what a stronger one already reached.
      warmUp = math.max(warmUp, math.min(eff.capAt(lv), speed));
      return BattleEvent(
        tr(
          '$prefix${eff.label}：処理速度+${_pct(warmUp)}（この階層）',
          '$prefix${eff.label}: Speed +${_pct(warmUp)} (this floor)',
        ),
      );
    }
    if (eff.effect == BlockEffect.firewall) {
      return ShieldCharge(eff, eff.shieldCapAt(lv), viaLoop: viaLoop);
    }
    if (eff.effect == BlockEffect.timeExtend) {
      return TimeBonus(
        eff,
        eff.perUnitAt(lv),
        viaLoop: viaLoop,
        cap: eff.capAt(lv),
      );
    }
    if (eff.changesCombo) return ComboBoost(eff, lv, viaLoop: viaLoop);
    final powerBonus = eff.effect == BlockEffect.comboCharge
        ? math.min(eff.capAt(lv), eff.perUnitAt(lv) * combo)
        : eff.powerBonusAt(lv);
    final speedBonus = eff.speedBonusAt(lv);
    // Every copy adds up until the next attack uses the bonuses.
    _pendingPower += powerBonus;
    _pendingSpeed += speedBonus;
    _pendingHits += eff.extraHits;
    final parts = [
      if (powerBonus != 0)
        tr('威力${_signed(powerBonus)}', 'Power ${_signed(powerBonus)}'),
      if (speedBonus != 0)
        tr('処理速度${_signed(speedBonus)}', 'Speed ${_signed(speedBonus)}'),
      if (eff.extraHits != 0)
        tr('ヒット数+${eff.extraHits * 100}%', 'Hits +${eff.extraHits * 100}%'),
    ];
    return BattleEvent(
      tr(
        '$prefix${eff.label}：次の攻撃・特殊 ${parts.join('、')}',
        '$prefix${eff.label}: next attack ${parts.join(', ')}',
      ),
    );
  }

  static String _pct(double v) => '${(v * 100).round()}%';
  static String _signed(double v) => v >= 0 ? '+${_pct(v)}' : '-${_pct(-v)}';
}

/// Damage over time from a virus-type block on the current enemy.
class _Dot {
  _Dot(this.type, this.damage, this.hits)
    : ticksLeft = type.ticks,
      nextIn = type.interval;
  final BlockType type;

  /// Damage of one hit, before the combo.
  final double damage;

  /// Hits every tick deals.
  final int hits;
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
    this.singleFloor = false,
    this.tower = Tower.front,
  }) : runners = [
         if (files.length == 1) ProgramRunner(files.single, hardware.cpuSpeed),
       ] {
    if (files.length != 1) {
      throw ArgumentError(
        tr('実行するプログラムファイルを1つ選択してください', 'Select one program file to run'),
      );
    }
    final file = files.single;
    final errors = file.validate(
      ssdBlocks: hardware.ssdBlocks,
      ramGb: hardware.totalRamGb,
    );
    if (errors.isNotEmpty) {
      throw ArgumentError('${file.name}: ${errors.join(', ')}');
    }
    if (startFloor < 1 || startFloor > (tower.lastFloor ?? startFloor)) {
      throw ArgumentError.value(startFloor, 'startFloor');
    }
    _enterFloor(startFloor);
  }

  final Hardware hardware;

  /// Floor the run starts on.
  final int startFloor;
  final bool singleFloor;

  /// The side of cyberspace this run is on.
  final Tower tower;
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
  int get floorsCleared => state == BattleState.cleared ? floor : floor - 1;

  /// ウイルス damage ticking on the current enemy.
  final List<_Dot> _dots = [];

  /// True until the first hit lands on this floor (for 先制).
  bool _firstHitPending = true;

  /// Hits that landed on this floor, and what MODs added.
  int combo = 0;

  /// What every hit counts on top of 1 (テンポアップ).
  int _comboGain = 0;

  /// Growth of [comboBonus] (コンボドライブ).
  double _comboDrive = 0;

  /// Share of the combo that the next floor starts with (コンボキープ).
  double _comboKeep = 0;

  /// Damage bonus every hit gets from the combo right now (+0.1 = +10%).
  double get comboBonus => comboBonusFor(combo) * (1 + _comboDrive);

  /// Seconds added to this floor's timer by タイムエクステンド.
  double _extraTime = 0;

  /// ファイアウォール shields held, shared by every file. Lost on a new floor.
  int shields = 0;

  /// Seconds until the boss's next disruption skill, or null on normal
  /// floors.
  double? nextSkillIn;

  /// Disruption skills the boss has used (or tried to use) on this floor.
  int skillsUsed = 0;

  /// Seconds of クロックダウン left.
  double clockDownLeft = 0;

  /// Seconds of データ破損 left.
  double corruptLeft = 0;

  /// The skill the boss uses next, or null on normal floors.
  DisruptSkill? get nextSkill {
    final skills = bossSkillsFor(floor, tower);
    return skills.isEmpty ? null : skills[skillsUsed % skills.length];
  }

  /// Seconds of フリーズ left (the same for every file).
  double get frozenLeft => runners.map((r) => r.frozen).reduce(math.max);

  void _enterFloor(int f) {
    floor = f;
    enemyMaxHp = enemyHpForFloor(f, tower);
    enemyHp = enemyMaxHp;
    timeLeft = floorTimeLimit;
    _dots.clear();
    _firstHitPending = true;
    combo = (combo * _comboKeep).floor();
    _comboGain = 0;
    _comboDrive = 0;
    _comboKeep = 0;
    _extraTime = 0;
    shields = 0;
    skillsUsed = 0;
    clockDownLeft = 0;
    corruptLeft = 0;
    nextSkillIn = skillTimingFor(rank)?.first;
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
  List<BattleEvent> tick(
    double dt, {
    void Function(BlockType)? onActivation,
    void Function(BlockType)? onAction,
  }) {
    final events = <BattleEvent>[];
    var left = dt;
    while (left > 1e-12 && state == BattleState.running) {
      var next = runners.map((r) => r.remaining).reduce(math.min);
      for (final d in _dots) {
        next = math.min(next, d.nextIn);
      }
      if (nextSkillIn != null) next = math.min(next, nextSkillIn!);
      if (clockDownLeft > 0) next = math.min(next, clockDownLeft);
      if (corruptLeft > 0) next = math.min(next, corruptLeft);
      final step = math.min(left, math.min(next, timeLeft));
      final stepFloor = floor;
      left -= step;
      timeLeft -= step;
      totalTime += step;
      final dots = [..._dots];
      for (final d in dots) {
        d.nextIn -= step;
      }

      for (final r in runners) {
        final chip = r.current;
        r.combo = combo;
        final result = r.advance(math.min(step, r.remaining));
        if (result != null) onActivation?.call(chip);
        if (result is BattleEvent) events.add(result);
        if (result is TimeBonus) _extendTime(result, events);
        if (result is ShieldCharge) _chargeShield(result, events);
        if (result is ComboBoost) _boostCombo(result, events);
        if (result is ActionRun) {
          // Once per cast, including loop replays, before multi-hit or DoT.
          onAction?.call(result.block);
          _act(result, events);
        }
        if (state != BattleState.running) return events;
      }

      // Dots from a floor that was cleared during this step are gone.
      for (final d in dots) {
        if (!_dots.contains(d) || d.nextIn > 1e-9) continue;
        d.ticksLeft--;
        d.nextIn = d.type.interval;
        if (d.ticksLeft <= 0) _dots.remove(d);
        _land(
          d.type,
          d.hits,
          (_) => math.max(1, toAmount(d.damage * (1 + comboBonus))),
          d.type.label,
          events,
          onlyThisEnemy: true,
        );
        if (state != BattleState.running) return events;
      }

      // Boss skill timers of a floor that was cleared during this step are
      // gone; the new floor's timers start fresh.
      if (floor == stepFloor) _bossStep(step, events);

      if (timeLeft <= 1e-9 && state == BattleState.running) {
        timeLeft = 0;
        state = BattleState.timeOver;
        events.add(
          BattleEvent(
            tr(
              'タイムオーバー（${floorLabel(floor, tower)}）',
              'Time over (${floorLabel(floor, tower)})',
            ),
          ),
        );
      }
    }
    return events;
  }

  /// Damage of hit number [hit] (from 0) of [run] against the current enemy,
  /// with the combo held now. The MOD bonuses count for every hit.
  int damageOf(ActionRun run, [int hit = 0]) {
    final b = run.block;
    final sync = b.effect == BlockEffect.comboSync ? b.mul : 1.0;
    return toAmount(_powerOf(run, hit) * (1 + comboBonus * sync));
  }

  /// [damageOf] before the combo.
  double _powerOf(ActionRun run, int hit) {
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
        // One program runs at a time, so "parallel" scales with the RAM
        // sticks fitted instead (1 to 6).
        power *= math.max(1, hardware.ramCount);
      case BlockEffect.shieldStrike:
        power *= 1 + math.min(b.cap, b.perUnit * shields);
      case BlockEffect.gpu:
        power *= hardware.gpuPower;
      default:
        break;
    }
    return power * run.powerFactor * hardware.gpuPower * b.hitFactor(hit);
  }

  void _act(ActionRun run, List<BattleEvent> events) {
    final prefix = run.viaLoop ? tr('ループ→', 'Loop→') : '';
    final bonus = run.powerFactor != 1 ? ' x${_fmt(run.powerFactor)}' : '';
    final b = run.block;
    if (b.effect == BlockEffect.virus) {
      final damage = _powerOf(run, 0);
      _dots.add(_Dot(b, damage, run.hits));
      final dmg = math.max(1, toAmount(damage));
      final n = run.hits > 1 ? ' x${run.hits}' : '';
      final every = b.interval == 1
          ? tr('毎秒', 'every second')
          : tr('${_fmt(b.interval)}秒ごと', 'every ${_fmt(b.interval)}s');
      events.add(
        BattleEvent(
          tr(
            '$prefix${b.label}$bonus$n：$every$dmg DMG×${b.ticks}',
            '$prefix${b.label}$bonus$n: $dmg DMG $every ×${b.ticks}',
          ),
        ),
      );
      return;
    }
    // The runner already turned the combo into power.
    if (b.effect == BlockEffect.comboSpend) combo = 0;
    _land(
      b,
      run.hits,
      (hit) => damageOf(run, hit),
      '$prefix${b.label}$bonus',
      events,
      carry: b.effect == BlockEffect.pierce,
    );
  }

  /// Lands [count] hits of [source] one after another, each with the damage
  /// [damageAt] gives at that moment: the combo grows with every hit, and the
  /// enemy can fall halfway.
  ///
  /// The hits left after a kill go on to the next floor's enemy, unless the
  /// kill was a boss (mid-boss or big boss) or they are [onlyThisEnemy]'s.
  /// With [carry] (貫通) the damage left over after a kill goes on too, as a
  /// hit of its own; otherwise it is lost.
  void _land(
    BlockType source,
    int count,
    int Function(int hit) damageAt,
    String name,
    List<BattleEvent> events, {
    bool carry = false,
    bool onlyThisEnemy = false,
  }) {
    var hits = 0;
    var total = 0;
    void report() {
      if (hits == 0) return;
      final n = hits > 1 ? ' ($hits HIT)' : '';
      events.add(
        BattleEvent(
          '$name → $total DMG$n',
          damage: total,
          hits: hits,
          source: source,
        ),
      );
      hits = 0;
      total = 0;
    }

    var next = 0;
    var over = 0;
    while (over > 0 || next < count) {
      final damage = over > 0 ? over : damageAt(next++);
      over = math.max(0, damage - enemyHp);
      enemyHp = math.max(0, enemyHp - damage);
      _firstHitPending = false;
      combo += 1 + _comboGain;
      hits++;
      total = addAmounts(total, damage);
      if (enemyHp > 0) continue;

      report();
      final beaten = rank;
      events.add(
        BattleEvent(
          tr(
            '${floorLabel(floor, tower)} 撃破',
            '${floorLabel(floor, tower)} cleared',
          ),
        ),
      );
      if (singleFloor || tower.isLast(floor)) {
        state = BattleState.cleared;
        return;
      }
      // Seamless: the next floor starts immediately.
      _enterFloor(floor + 1);
      if (beaten != EnemyRank.normal || onlyThisEnemy) return;
      if (!carry) over = 0;
    }
    report();
  }

  /// A weaker chip never lowers what a stronger one already reached.
  void _boostCombo(ComboBoost c, List<BattleEvent> events) {
    final b = c.block;
    final prefix = c.viaLoop ? tr('ループ→', 'Loop→') : '';
    final amount = b.perUnitAt(c.level);
    final cap = b.capAt(c.level) + 1e-9;
    final String what;
    switch (b.effect) {
      case BlockEffect.comboGain:
        final gain = math.min(cap, _comboGain + amount).floor();
        _comboGain = math.max(_comboGain, gain);
        what = tr('1ヒットのコンボ+$_comboGain', 'combo per hit +$_comboGain');
      case BlockEffect.comboDrive:
        final drive = math.min(cap, _comboDrive + amount);
        _comboDrive = math.max(_comboDrive, drive);
        final pct = (_comboDrive * 100).round();
        what = tr('コンボの効果+$pct%', 'combo bonus +$pct%');
      case BlockEffect.comboKeep:
        _comboKeep = math.max(_comboKeep, amount);
        final pct = (_comboKeep * 100).round();
        what = tr('コンボの$pct%を次の階層へ', '$pct% of the combo stays');
      default:
        combo += amount.round();
        what = tr('コンボ+${amount.round()}', 'combo +${amount.round()}');
    }
    events.add(BattleEvent('$prefix${b.label}${tr('：', ': ')}$what'));
  }

  void _chargeShield(ShieldCharge c, List<BattleEvent> events) {
    final prefix = c.viaLoop ? tr('ループ→', 'Loop→') : '';
    final before = shields;
    shields = math.max(shields, math.min(c.cap, shields + c.count));
    events.add(
      BattleEvent(
        shields > before
            ? tr(
                '$prefix${c.block.label}：シールド$shields',
                '$prefix${c.block.label}: shield $shields',
              )
            : tr(
                '$prefix${c.block.label}：シールドは最大（$shields）',
                '$prefix${c.block.label}: shields at max ($shields)',
              ),
      ),
    );
  }

  /// Runs the boss's skill timers for [step] seconds.
  void _bossStep(double step, List<BattleEvent> events) {
    if (clockDownLeft > 0) {
      clockDownLeft -= step;
      if (clockDownLeft <= 1e-9) {
        clockDownLeft = 0;
        for (final r in runners) {
          r.rate = 1;
        }
        events.add(BattleEvent(tr('クロックダウン解除', 'Clock Down ended')));
      }
    }
    if (corruptLeft > 0) {
      corruptLeft -= step;
      if (corruptLeft <= 1e-9) {
        corruptLeft = 0;
        for (final r in runners) {
          r.corrupted.clear();
        }
        events.add(
          BattleEvent(tr('データ破損から復旧', 'Recovered from Data Corruption')),
        );
      }
    }
    final t = nextSkillIn;
    if (t == null) return;
    if (t - step > 1e-9) {
      nextSkillIn = t - step;
      return;
    }
    final skill = nextSkill!;
    skillsUsed++;
    nextSkillIn = skillTimingFor(rank)!.interval;
    _useSkill(skill, events);
  }

  void _useSkill(DisruptSkill skill, List<BattleEvent> events) {
    final who = tr(
      '${rank.label}の${skill.label}',
      '${rank.label}\'s ${skill.label}',
    );
    if (shields > 0) {
      shields--;
      events.add(
        BattleEvent(
          tr(
            '$who → ファイアウォールで防いだ（シールド$shields）',
            '$who → blocked by Firewall (shield $shields)',
          ),
        ),
      );
      return;
    }
    switch (skill) {
      case DisruptSkill.freeze:
        for (final r in runners) {
          r.frozen = math.max(r.frozen, freezeSeconds);
        }
        events.add(
          BattleEvent(
            tr(
              '$who：${_fmt(freezeSeconds)}秒間 処理停止',
              '$who: processing stopped for ${_fmt(freezeSeconds)}s',
            ),
          ),
        );
      case DisruptSkill.clockDown:
        clockDownLeft = clockDownSeconds;
        for (final r in runners) {
          r.rate = clockDownSpeedFactor;
        }
        final slow = ((1 - clockDownSpeedFactor) * 100).round();
        events.add(
          BattleEvent(
            tr(
              '$who：${_fmt(clockDownSeconds)}秒間 処理速度-$slow%',
              '$who: speed -$slow% for ${_fmt(clockDownSeconds)}s',
            ),
          ),
        );
      case DisruptSkill.rollback:
        var lost = false;
        for (final r in runners) {
          if (r.rollback()) lost = true;
        }
        events.add(
          BattleEvent(
            lost
                ? tr(
                    '$who：溜めた補助の効果が消えた',
                    '$who: saved-up support effects are gone',
                  )
                : tr('$who：消せる補助の効果がない', '$who: no support effects to wipe'),
          ),
        );
      case DisruptSkill.corrupt:
        final hit = [
          for (final r in runners)
            if (r.corruptStrongest() case final i?) r.file.blocks[i].label,
        ];
        if (hit.isNotEmpty) corruptLeft = corruptSeconds;
        final pct = ((1 - corruptPowerFactor) * 100).round();
        events.add(
          BattleEvent(
            hit.isEmpty
                ? tr('$who：破損できるチップがない', '$who: no chip to corrupt')
                : tr(
                    '$who：${_fmt(corruptSeconds)}秒間 ${hit.join('、')}の威力-$pct%',
                    '$who: ${hit.join(', ')} power -$pct% for ${_fmt(corruptSeconds)}s',
                  ),
          ),
        );
    }
  }

  void _extendTime(TimeBonus t, List<BattleEvent> events) {
    final prefix = t.viaLoop ? tr('ループ→', 'Loop→') : '';
    final add = math.max(0.0, math.min(t.seconds, t.cap - _extraTime));
    _extraTime += add;
    timeLeft += add;
    events.add(
      BattleEvent(
        add > 0
            ? tr(
                '$prefix${t.block.label}：制限時間+${_fmt(add)}秒',
                '$prefix${t.block.label}: time limit +${_fmt(add)}s',
              )
            : tr(
                '$prefix${t.block.label}：この階層ではもう延長できない',
                '$prefix${t.block.label}: no more extensions on this floor',
              ),
      ),
    );
  }

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
}
