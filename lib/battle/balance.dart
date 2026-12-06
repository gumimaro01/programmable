import 'dart:math' as math;

/// Tunable numbers for the battle loop.
///
/// Values tagged `spec` come from the Notion spec. Values tagged
/// `PLACEHOLDER` are not specified yet and are guesses for the prototype.

/// Base processing time of one block at CPU 1.0x and weight 1 (spec: 0.5s).
const double baseBlockSeconds = 0.5;

/// Time limit per floor in seconds (spec example: 30s per floor).
/// The timer resets on every new floor (PLACEHOLDER interpretation).
const double floorTimeLimit = 30.0;

/// Highest floor (spec: 1000).
const int maxFloor = 1000;

/// Start floors unlock in steps of this many floors.
const int startFloorStep = 10;

/// Floors a run can start from: 1F always, and each multiple of
/// [startFloorStep] once the player has gone past it (reached a higher floor).
List<int> startFloorOptionsFor(int bestFloor) => [
  1,
  for (
    var f = startFloorStep;
    f < maxFloor && f < bestFloor;
    f += startFloorStep
  )
    f,
];

enum EnemyRank {
  normal(''),
  midBoss('中ボス'),
  boss('大ボス');

  const EnemyRank(this.label);
  final String label;
}

/// Mid-boss every 10 floors, big boss every 100 floors (spec).
EnemyRank rankForFloor(int floor) {
  if (floor % 100 == 0) return EnemyRank.boss;
  if (floor % 10 == 0) return EnemyRank.midBoss;
  return EnemyRank.normal;
}

/// Enemy HP of a normal enemy on floor 1.
const double enemyHpBase = 60;

/// Enemy HP grows as `floor ^ enemyHpExponent`.
///
/// Tuned so the best gear in the shop (Lv3 board, CPU 1.5x, 4 x RAM 4GB,
/// each running 増幅 → 重撃, 320 DMG/s) clears all 1000 floors, and a run
/// started at 990F clears 1000F in about 60 seconds. If stronger parts are
/// added to the shop, retune this with test/floor_curve_test.dart.
const double enemyHpExponent = 0.4;

/// Mid-boss and big-boss HP multipliers.
const double midBossHpMultiplier = 3.0;
const double bossHpMultiplier = 8.0;

/// Enemy HP for a floor: 60 x floor^0.4, x3 for mid-bosses and x8 for big
/// bosses. Examples: 1F 60, 100F boss 3,029, 995F 949, 1000F boss 7,607.
int enemyHpForFloor(int floor) {
  final base = enemyHpBase * math.pow(floor, enemyHpExponent);
  final mult = switch (rankForFloor(floor)) {
    EnemyRank.normal => 1.0,
    EnemyRank.midBoss => midBossHpMultiplier,
    EnemyRank.boss => bossHpMultiplier,
  };
  return (base * mult).round();
}
