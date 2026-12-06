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

/// Enemy HP grows as `enemyHpBase + enemyHpScale x (floor - 1) ^
/// enemyHpExponent`.
///
/// Tuned with test/floor_curve_test.dart so that:
/// - the best gear in the shop (Lv5 board, CPU 3.5x, RAM 24GB + 10GB + 6GB),
///   running the best files of SSR-or-lower blocks fused to +10 (found by
///   tool/balance_search.dart --max=ssr --level=10), clears all 1000 floors,
///   and a run that enters 990F clears 1000F in about 60 seconds;
/// - the same files without fusion (+0) do not reach 1000F;
/// - the starting gear (CPU 1.0x, one RAM 4GB running 増幅 → 重撃) stops at
///   the 100F boss.
/// If stronger parts or blocks are added, retune these with that test.
const double enemyHpScale = 0.98;
const double enemyHpExponent = 1.42;

/// Late floors get extra HP on top of that curve, so 1000F needs fused
/// (強化合成) blocks: x(1 + [enemyHpLateBoost] x t ^ [enemyHpLateExponent]),
/// where t goes from 0 at 1F to 1 at 1000F. Early floors barely change
/// (100F: about +2%, 500F: +40%, 1000F: x2.6).
const double enemyHpLateBoost = 1.6;
const double enemyHpLateExponent = 2;

/// Mid-boss and big-boss HP multipliers.
const double midBossHpMultiplier = 3.0;
const double bossHpMultiplier = 8.0;

/// Enemy HP for a floor, x3 for mid-bosses and x8 for big bosses.
/// Examples: 1F 60, 10F 247, 100F boss 5,919, 995F 45,844,
/// 1000F boss 371,649.
int enemyHpForFloor(int floor) {
  final late =
      1 +
      enemyHpLateBoost *
          math.pow((floor - 1) / (maxFloor - 1), enemyHpLateExponent);
  final base =
      (enemyHpBase + enemyHpScale * math.pow(floor - 1, enemyHpExponent)) *
      late;
  final mult = switch (rankForFloor(floor)) {
    EnemyRank.normal => 1.0,
    EnemyRank.midBoss => midBossHpMultiplier,
    EnemyRank.boss => bossHpMultiplier,
  };
  return (base * mult).round();
}
