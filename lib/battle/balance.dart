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

/// Enemy HP for a floor. PLACEHOLDER curve: 60 x 1.12^(floor-1),
/// x3 for mid-bosses, x8 for big bosses.
int enemyHpForFloor(int floor) {
  final base = 60 * math.pow(1.12, floor - 1);
  final mult = switch (rankForFloor(floor)) {
    EnemyRank.normal => 1.0,
    EnemyRank.midBoss => 3.0,
    EnemyRank.boss => 8.0,
  };
  return (base * mult).round();
}
