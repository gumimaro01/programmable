// Checks the enemy HP curve against three targets:
// - the best gear in the shop clears all 1000 floors,
// - from 990F, that gear clears 1000F in about one minute, and
// - the starting gear stops at the 100F boss.
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/balance.dart';
import 'package:programmable/battle/battle_engine.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/battle/hardware.dart';
import 'package:programmable/battle/program.dart';
import 'package:programmable/game/parts.dart';

PartSpec shop(String id) => shopParts.firstWhere((p) => p.id == id);

/// Best loadout the shop sells today: Lv5 board, CPU 3.5x, SSD 9 and
/// RAM 24GB + 10GB + 6GB. Found with tool/balance_search.dart: with the
/// 24GB stick, three big sticks beat six small ones. Built through
/// [Rig.fit] so it stays legal.
Hardware bestHardware() {
  final rig = Rig(boardIndex: boardLevels.length - 1);
  OwnedPart fitted(PartKind k) => rig.fitted(k).first;
  expect(
    rig.fit(rig.add(shop('cpu_3_5')), replacing: fitted(PartKind.cpu)),
    isNull,
  );
  expect(
    rig.fit(rig.add(shop('ssd_9')), replacing: fitted(PartKind.ssd)),
    isNull,
  );
  expect(
    rig.fit(rig.add(shop('ram_24')), replacing: fitted(PartKind.ram)),
    isNull,
  );
  expect(rig.fit(rig.add(shop('ram_10'))), isNull);
  expect(rig.fit(rig.add(shop('ram_6'))), isNull);
  expect(rig.hardCost, lessThanOrEqualTo(rig.board.costLimit));
  return rig.hardware;
}

/// Strongest files found for each RAM size by tool/balance_search.dart.
const bigFile = ProgramFile('big.prg', [
  BlockType.compile,
  BlockType.multiplex,
  BlockType.limitBreak,
  BlockType.backtrack,
  BlockType.overdrive,
  BlockType.compress,
  BlockType.minify,
  BlockType.grandFinale,
]);
const midFile = ProgramFile('mid.prg', [
  BlockType.heavyCharge,
  BlockType.pipeline,
  BlockType.deepDive,
]);
const smallFile = ProgramFile('small.prg', [BlockType.gigaBreak]);

List<ProgramFile> bestFiles(Hardware h) => [
  for (final gb in h.ramGb)
    gb >= 24
        ? bigFile
        : gb >= 10
        ? midFile
        : smallFile,
];

/// Runs until the battle ends. Returns the total time when each floor was
/// entered, by floor. Floors cleared within one tick share its end time.
Map<int, double> runAll(BattleEngine e) {
  final entered = <int, double>{1: 0};
  while (e.state == BattleState.running) {
    e.tick(0.25);
    for (var f = entered.length + 1; f <= e.floor; f++) {
      entered[f] = e.totalTime;
    }
  }
  return entered;
}

void main() {
  test('HP curve values', () {
    expect(enemyHpForFloor(1), 60);
    expect(enemyHpForFloor(10), 247);
    expect(enemyHpForFloor(90), 1904);
    expect(enemyHpForFloor(100), 5827);
    expect(enemyHpForFloor(995), 17741);
    expect(enemyHpForFloor(1000), 142942);
  });

  test('best gear is the expected loadout', () {
    final h = bestHardware();
    expect(h.cpuSpeed, 3.5);
    expect(h.ramGb, [24.0, 10.0, 6.0]);
    expect(h.ssdBlocks, 9);
  });

  test('best gear clears all 1000 floors; 990F to 1000F takes about 60s', () {
    final h = bestHardware();
    final e = BattleEngine(hardware: h, files: bestFiles(h));
    final entered = runAll(e);

    expect(e.state, BattleState.cleared);
    expect(e.floorsCleared, maxFloor);

    // Every floor is cleared within the per-floor limit.
    var slowest = 0.0;
    for (var f = 1; f < maxFloor; f++) {
      final t = entered[f + 1]! - entered[f]!;
      if (t > slowest) slowest = t;
    }
    final lastFloor = e.totalTime - entered[maxFloor]!;
    if (lastFloor > slowest) slowest = lastFloor;
    expect(slowest, lessThan(floorTimeLimit));

    // Measured inside the full run.
    final from990 = e.totalTime - entered[990]!;
    expect(from990, inInclusiveRange(55, 65));
    // The final boss is the hardest floor but still fits in the limit.
    expect(lastFloor, inInclusiveRange(20, 28));
  });

  test('starting gear stops at the 100F boss', () {
    final e = BattleEngine(
      hardware: Hardware.initial,
      files: const [
        ProgramFile('start.prg', [BlockType.boost, BlockType.heavyAttack]),
      ],
    );
    runAll(e);
    expect(e.state, BattleState.timeOver);
    expect(e.floor, 100);
  });
}
