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

/// Runs one program file on one RAM stick.
///
/// A block's effect fires when its processing time finishes. Processing time
/// is `0.5s x weight / cpuSpeed`, divided by 1.3 if クロックアップ ran just before.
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

  // Modifiers waiting for the next block.
  double _pendingPower = 1.0;
  bool _pendingClockUp = false;

  // Modifiers locked in for the block currently being processed.
  double _currentPower = 1.0;

  BlockType get current => file.blocks[index];

  double get remaining => duration - elapsed;

  double get progress => duration <= 0 ? 1 : (elapsed / duration).clamp(0, 1);

  /// The block a ループ at [i] re-runs: the previous block in the file,
  /// wrapping to the last block. Returns null if that is also a loop.
  BlockType? loopTarget(int i) {
    final prev = file.blocks[(i - 1 + file.blocks.length) % file.blocks.length];
    return prev == BlockType.loop ? null : prev;
  }

  /// The block whose weight/effect the current slot actually uses.
  BlockType? get _effective =>
      current == BlockType.loop ? loopTarget(index) : current;

  /// Processing time for [block] at this CPU, with optional clock-up.
  static double blockSeconds(
    BlockType block,
    double cpuSpeed, {
    bool clockUp = false,
  }) {
    final speed = cpuSpeed * (clockUp ? 1 + clockUpSpeedBonus : 1);
    return baseBlockSeconds * block.weight / speed;
  }

  void _startBlock() {
    final eff = _effective ?? BlockType.loop;
    duration = blockSeconds(eff, cpuSpeed, clockUp: _pendingClockUp);
    _pendingClockUp = false;
    _currentPower = _pendingPower;
    _pendingPower = 1.0;
    elapsed = 0;
  }

  /// Advances by [dt], which must not exceed [remaining]. Returns the event
  /// if the current block finished.
  BattleEvent? advance(double dt) {
    elapsed += dt;
    if (remaining > 1e-9) return null;
    final event = _finishBlock();
    index = (index + 1) % file.blocks.length;
    _startBlock();
    return event;
  }

  BattleEvent _finishBlock() {
    final eff = _effective;
    final prefix = current == BlockType.loop ? 'ループ→' : '';
    if (eff == null) return const BattleEvent('ループ（対象なし）');
    switch (eff) {
      case BlockType.boost:
        _pendingPower *= boostMultiplier;
        return BattleEvent('$prefix増幅：次のブロック威力x$boostMultiplier');
      case BlockType.clockUp:
        _pendingClockUp = true;
        return BattleEvent('$prefixクロックアップ：次のブロック処理+30%');
      case BlockType.normalAttack:
      case BlockType.heavyAttack:
        final dmg = (eff.power * _currentPower).round();
        final boosted = _currentPower > 1 ? ' x${_fmt(_currentPower)}（増幅）' : '';
        return BattleEvent(
          '$prefix${eff.label}$boosted → $dmg DMG',
          damage: dmg,
        );
      case BlockType.loop:
        return const BattleEvent('ループ（対象なし）');
    }
  }

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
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

  void _enterFloor(int f) {
    floor = f;
    enemyMaxHp = enemyHpForFloor(f);
    enemyHp = enemyMaxHp;
    timeLeft = floorTimeLimit;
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
      final nextBlock = runners.map((r) => r.remaining).reduce(math.min);
      final step = math.min(left, math.min(nextBlock, timeLeft));
      left -= step;
      timeLeft -= step;
      totalTime += step;

      for (final r in runners) {
        final event = r.advance(math.min(step, r.remaining));
        if (event == null) continue;
        events.add(event);
        if (event.damage > 0) _hit(event.damage, events);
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

  void _hit(int damage, List<BattleEvent> events) {
    enemyHp = math.max(0, enemyHp - damage);
    if (enemyHp > 0) return;
    events.add(BattleEvent('${floor}F 撃破'));
    if (floor >= maxFloor) {
      state = BattleState.cleared;
      return;
    }
    // Seamless: next floor starts immediately. Overkill damage is discarded.
    _enterFloor(floor + 1);
  }
}
