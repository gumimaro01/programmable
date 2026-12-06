// Checks the enemy HP curve against two targets:
// - the best gear in the shop clears all 1000 floors, and
// - from 990F, that gear clears 1000F in about one minute.
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/balance.dart';
import 'package:programmable/battle/battle_engine.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/battle/hardware.dart';
import 'package:programmable/battle/program.dart';
import 'package:programmable/game/parts.dart';

PartSpec shop(String id) => shopParts.firstWhere((p) => p.id == id);

/// Best loadout the shop sells today: max board, fastest CPU, as many
/// RAM 4GB sticks as fit. Built through [Rig.fit] so it stays legal.
Hardware bestHardware() {
  final rig = Rig(boardIndex: boardLevels.length - 1);
  OwnedPart fitted(PartKind k) => rig.fitted(k).first;
  expect(
    rig.fit(rig.add(shop('cpu_1_5')), replacing: fitted(PartKind.cpu)),
    isNull,
  );
  expect(
    rig.fit(rig.add(shop('ssd_6')), replacing: fitted(PartKind.ssd)),
    isNull,
  );
  while (rig.fitted(PartKind.ram).length < rig.board.ramSlots) {
    expect(rig.fit(rig.add(shop('ram_4'))), isNull);
  }
  return rig.hardware;
}

/// 増幅 → 重撃 is the strongest 4GB file (80 DMG per 1.5s at CPU 1.0x).
List<ProgramFile> bestFiles(Hardware h) => [
  for (var i = 0; i < h.ramCount; i++)
    ProgramFile('best$i.prg', const [BlockType.boost, BlockType.heavyAttack]),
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
    expect(enemyHpForFloor(10), 452);
    expect(enemyHpForFloor(100), 3029);
    expect(enemyHpForFloor(995), 949);
    expect(enemyHpForFloor(1000), 7607);
  });

  test('best gear is the expected loadout', () {
    final h = bestHardware();
    expect(h.cpuSpeed, 1.5);
    expect(h.ramGb, [4.0, 4.0, 4.0, 4.0]);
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

    // With all four files in step, every hit lands on a whole second, so
    // entering 990F mid-run is the same as starting a run there.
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
