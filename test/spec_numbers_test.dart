// Pins the numbers that the game spec fixes, so a later balance change
// that moves one of them shows up as a failing test. Numbers the spec
// leaves open (enemy HP curve, shop prices, clock-up cost) are not pinned.
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/balance.dart';
import 'package:programmable/battle/battle_engine.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/battle/hardware.dart';
import 'package:programmable/game/parts.dart';

void main() {
  test('block power, weight and cost', () {
    expect(BlockType.normalAttack.power, 15);
    expect(BlockType.normalAttack.weight, 1);
    expect(BlockType.normalAttack.costGb, 1);
    expect(BlockType.heavyAttack.power, 40);
    expect(BlockType.heavyAttack.weight, 2);
    expect(BlockType.heavyAttack.costGb, 2);
    expect(BlockType.boost.costGb, 2);
    expect(BlockType.loop.costGb, 2);
    expect(boostMultiplier, 2.0);
    expect(clockUpSpeedBonus, 0.30);
  });

  test('processing time is 0.5s x weight / CPU speed', () {
    expect(baseBlockSeconds, 0.5);
    expect(ProgramRunner.blockSeconds(BlockType.normalAttack, 1.0), 0.5);
    expect(ProgramRunner.blockSeconds(BlockType.heavyAttack, 1.0), 1.0);
    expect(ProgramRunner.blockSeconds(BlockType.heavyAttack, 2.0), 0.5);
    expect(
      ProgramRunner.blockSeconds(BlockType.normalAttack, 1.0, clockUp: true),
      closeTo(0.5 / 1.3, 1e-12),
    );
  });

  test('floors, time limit and bosses', () {
    expect(maxFloor, 1000);
    expect(floorTimeLimit, 30.0);
    expect(rankForFloor(9), EnemyRank.normal);
    expect(rankForFloor(10), EnemyRank.midBoss);
    expect(rankForFloor(90), EnemyRank.midBoss);
    expect(rankForFloor(100), EnemyRank.boss);
    expect(rankForFloor(1000), EnemyRank.boss);
  });

  test('initial hardware', () {
    expect(Hardware.initial.cpuSpeed, 1.0);
    expect(Hardware.initial.ramGb, [4.0]);
    expect(Hardware.initial.ssdSlots, 4);
    expect(cpu10.hardCost, 3);
    expect(ram4.hardCost, 3);
    expect(ssd4.hardCost, 2);
    expect(boardLevels.first.costLimit, 10);
    final rig = Rig();
    expect(rig.hardCost, 8);
    expect(rig.hardware.ramGb, [4.0]);
    expect(rig.hardware.ssdSlots, 4);
  });
}
