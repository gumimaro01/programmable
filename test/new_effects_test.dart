// Effects added with the 100-block lineup.
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/balance.dart';
import 'package:programmable/battle/battle_engine.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/battle/hardware.dart';
import 'package:programmable/battle/program.dart';

BattleEngine engine(
  List<BlockType> blocks, {
  int files = 1,
  int startFloor = 1,
}) => BattleEngine(
  hardware: Hardware(ramGb: List.filled(files, 24), ssdBlocks: 10),
  files: List.filled(files, ProgramFile('t.prg', blocks)),
  startFloor: startFloor,
);

List<int> damages(List<BattleEvent> events) => [
  for (final e in events)
    if (e.damage > 0) e.damage,
];

/// Hits of each volley.
List<int> hitCounts(List<BattleEvent> events) => [
  for (final e in events)
    if (e.damage > 0) e.hits,
];

ActionRun run(BlockType b, {int? base}) => ActionRun(
  block: b,
  viaLoop: false,
  powerFactor: 1,
  hits: b.hits,
  basePower: base ?? b.power,
);

void main() {
  test('mob hunter is x1.5 on normal enemies only', () {
    final e = engine([BlockType.mobSweep]);
    expect(e.damageOf(run(BlockType.mobSweep)), 20); // 13 x 1.5
    e.floor = 10;
    expect(e.damageOf(run(BlockType.mobSweep)), 13);
  });

  test('boss killer is x4 on big bosses only', () {
    final e = engine([BlockType.bossKiller]);
    e.floor = 10;
    expect(e.damageOf(run(BlockType.bossKiller)), 30);
    e.floor = 100;
    expect(e.damageOf(run(BlockType.bossKiller)), 120);
  });

  test('breaker is x2 while the enemy has 70% HP or more', () {
    final e = engine([BlockType.breaker], startFloor: 50);
    expect(e.damageOf(run(BlockType.breaker)), 60);
    e.enemyHp = (e.enemyMaxHp * 0.5).round();
    expect(e.damageOf(run(BlockType.breaker)), 30);
  });

  test('last spurt is x3 with 10 seconds or less left', () {
    final e = engine([BlockType.lastSpurt]);
    expect(e.damageOf(run(BlockType.lastSpurt)), 25);
    e.timeLeft = 10;
    expect(e.damageOf(run(BlockType.lastSpurt)), 75);
  });

  test('deep strike gains 1 power every 20 floors', () {
    final e = engine([BlockType.deepStrike]);
    expect(e.damageOf(run(BlockType.deepStrike)), 15);
    e.floor = 1000;
    expect(e.damageOf(run(BlockType.deepStrike)), 65);
  });

  test('parallel attack scales with fitted RAM sticks, not files', () {
    expect(
      engine([BlockType.parallelHit]).damageOf(run(BlockType.parallelHit)),
      10,
    );
    expect(
      () => engine([BlockType.parallelHit], files: 3),
      throwsArgumentError,
    );
    final e = BattleEngine(
      hardware: const Hardware(ramGb: [4, 4, 4]),
      files: const [
        ProgramFile('x', [BlockType.parallelHit]),
      ],
    );
    expect(e.damageOf(run(BlockType.parallelHit)), 30);
    final mt = BattleEngine(
      hardware: const Hardware(ramGb: [6, 6]),
      files: const [
        ProgramFile('x', [BlockType.multiThread]),
      ],
    );
    expect(mt.damageOf(run(BlockType.multiThread)), 50);
  });

  test('solo is x3 only when it is the only block in the file', () {
    final alone = engine([BlockType.solo], startFloor: 50);
    expect(damages(alone.tick(0.5)), [90]);
    final pair = engine([BlockType.solo, BlockType.jab], startFloor: 50);
    expect(damages(pair.tick(0.5)), [30]);
  });

  test('accumulate gains +10 per run on a floor, up to 50', () {
    final e = engine([BlockType.accumulate], startFloor: 200);
    expect(damages(e.tick(3.0)), [10, 20, 30, 40, 50, 50]);
  });

  test('stacking resets when the floor changes', () {
    final e = engine([BlockType.accumulate]);
    // 1F has 60 HP: 10 + 20 + 30 clears it, then 2F starts again at 10.
    expect(damages(e.tick(2.0)), [10, 20, 30, 10]);
  });

  test('pierce carries overkill damage to the next floor', () {
    final e = engine([BlockType.pierce]);
    e.enemyHp = 4;
    final events = e.tick(0.5);
    expect(e.floor, 2);
    expect(damages(events), [45, 41]);
    expect(e.enemyHp, enemyHpForFloor(2) - 41);
  });

  test('pierce does not carry overkill damage past a boss', () {
    for (final floor in [10, 100]) {
      final e = engine([BlockType.pierce], startFloor: floor);
      e.enemyHp = 4;
      final events = e.tick(0.5);
      expect(e.floor, floor + 1);
      expect(damages(events), [45], reason: '${floor}F');
      expect(e.enemyHp, enemyHpForFloor(floor + 1), reason: '${floor}F');
    }
  });

  test('multi-hit attacks stop when a boss falls', () {
    final normal = engine([BlockType.eclipse], startFloor: 9);
    normal.enemyHp = 4;
    expect(hitCounts(normal.tick(0.5)), [1, 3]);
    expect(normal.floor, 10);
    expect(normal.enemyHp, lessThan(enemyHpForFloor(10)));

    for (final floor in [10, 100]) {
      final e = engine([BlockType.eclipse], startFloor: floor);
      e.enemyHp = 4;
      final events = e.tick(0.5);
      expect(e.floor, floor + 1);
      expect(hitCounts(events), [1], reason: '${floor}F');
      expect(e.enemyHp, enemyHpForFloor(floor + 1), reason: '${floor}F');
    }
  });

  test('a plain attack does not carry overkill damage', () {
    final e = engine([BlockType.straight]);
    e.enemyHp = 4;
    e.tick(0.5);
    expect(e.floor, 2);
    expect(e.enemyHp, enemyHpForFloor(2));
  });

  test('backtrack re-runs the block two places before it', () {
    final e = engine([
      BlockType.boost,
      BlockType.jab,
      BlockType.backtrack,
      BlockType.jab,
    ], startFloor: 50);
    // boost → jab (x2) → backtrack re-runs boost → jab (x2).
    expect(damages(e.tick(2.0)), [20, 20]);
  });

  test('a weaker warm-up does not lower a stronger one', () {
    final e = engine([
      BlockType.fullThrottle,
      BlockType.fullThrottle,
      BlockType.idling,
    ], startFloor: 50);
    e.tick(0.5);
    expect(e.runners.single.warmUp, closeTo(0.2, 1e-9));
    e.tick(0.5 / 1.2);
    expect(e.runners.single.warmUp, closeTo(0.4, 1e-9));
    e.tick(0.5 / 1.4);
    expect(e.runners.single.warmUp, closeTo(0.4, 1e-9));
  });

  test('time extend adds 2s, at most 6s per floor', () {
    final e = engine([BlockType.timeExtend], startFloor: 50);
    e.tick(0.5);
    expect(e.timeLeft, closeTo(floorTimeLimit - 0.5 + 2, 1e-9));
    e.tick(2.0);
    expect(e.timeLeft, closeTo(floorTimeLimit - 2.5 + 6, 1e-9));
  });

  test('worm and logic bomb use their own tick counts and intervals', () {
    final worm = engine([BlockType.worm, BlockType.idling], startFloor: 50);
    // Each worm deals 6 every second, 8 times.
    final w = damages(worm.tick(9.0));
    expect(w.every((d) => d == 6), isTrue);
    final bomb = engine([
      BlockType.logicBomb,
      BlockType.idling,
    ], startFloor: 50);
    expect(damages(bomb.tick(2.49)), isEmpty);
    expect(damages(bomb.tick(0.01)), [70]);
  });
}
