import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/balance.dart';
import 'package:programmable/battle/battle_engine.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/battle/hardware.dart';
import 'package:programmable/battle/program.dart';

BattleEngine engine(List<BlockType> blocks, {double cpu = 1.0}) => BattleEngine(
  hardware: Hardware(cpuSpeed: cpu),
  files: [ProgramFile('t.prg', blocks)],
);

List<int> damages(List<BattleEvent> events) => [
  for (final e in events)
    if (e.damage > 0) e.damage,
];

void main() {
  group('processing time', () {
    test('normal block takes 0.5s at CPU 1.0x', () {
      expect(ProgramRunner.blockSeconds(BlockType.normalAttack, 1.0), 0.5);
    });

    test('heavy attack (weight 2) takes 2x', () {
      expect(ProgramRunner.blockSeconds(BlockType.heavyAttack, 1.0), 1.0);
    });

    test('CPU speed divides the time', () {
      expect(ProgramRunner.blockSeconds(BlockType.heavyAttack, 2.0), 0.5);
      expect(ProgramRunner.blockSeconds(BlockType.normalAttack, 1.25), 0.4);
    });

    test('clock-up makes the next block 30% faster', () {
      expect(
        ProgramRunner.blockSeconds(BlockType.heavyAttack, 1.0, clockUp: true),
        closeTo(1.0 / 1.3, 1e-9),
      );
    });
  });

  group('execution order', () {
    test('blocks run top to bottom and loop back to the start', () {
      final e = engine([BlockType.normalAttack, BlockType.heavyAttack]);
      // 0.5s: normal hits. 1.5s: heavy hits. 2.0s: normal again.
      expect(damages(e.tick(0.49)), isEmpty);
      expect(damages(e.tick(0.01)), [15]);
      expect(damages(e.tick(0.99)), isEmpty);
      expect(damages(e.tick(0.01)), [40]);
      expect(damages(e.tick(0.5)), [15]);
      expect(e.runners.single.index, 1);
    });

    test('one big tick equals many small ticks', () {
      final a = engine([BlockType.normalAttack, BlockType.heavyAttack]);
      final b = engine([BlockType.normalAttack, BlockType.heavyAttack]);
      final big = damages(a.tick(10));
      final small = <int>[];
      for (var i = 0; i < 1000; i++) {
        small.addAll(damages(b.tick(0.01)));
      }
      expect(small, big);
      expect(b.floor, a.floor);
      expect(b.enemyHp, a.enemyHp);
    });

    test('boost doubles the next block', () {
      final e = engine([BlockType.boost, BlockType.heavyAttack]);
      expect(damages(e.tick(1.5)), [80]);
    });

    test('boost is used up by the next block only', () {
      final e = engine([
        BlockType.boost,
        BlockType.normalAttack,
        BlockType.normalAttack,
      ]);
      expect(damages(e.tick(1.5)), [30, 15]);
    });

    test('loop re-runs the previous block with its timing', () {
      final e = engine([BlockType.heavyAttack, BlockType.loop]);
      expect(damages(e.tick(1.0)), [40]);
      expect(damages(e.tick(0.99)), isEmpty);
      expect(damages(e.tick(0.01)), [40]);
    });

    test('clock-up shortens the next block', () {
      final e = engine([BlockType.clockUp, BlockType.heavyAttack]);
      // 0.5 + 1/1.3 ≈ 1.269s
      expect(damages(e.tick(1.26)), isEmpty);
      expect(damages(e.tick(0.01)), [40]);
    });
  });

  group('floors', () {
    test(
      'defeating the enemy moves to the next floor and resets the timer',
      () {
        final e = engine([BlockType.heavyAttack]);
        expect(e.enemyHp, enemyHpForFloor(1));
        final hitsNeeded = (enemyHpForFloor(1) / 40).ceil();
        final events = e.tick(hitsNeeded * 1.0);
        expect(events.map((x) => x.message), contains('1F 撃破'));
        expect(e.floor, 2);
        expect(e.enemyHp, enemyHpForFloor(2));
        expect(e.timeLeft, floorTimeLimit);
        expect(e.state, BattleState.running);
      },
    );

    test('time over ends the run', () {
      final e = BattleEngine(
        hardware: const Hardware(),
        files: const [
          ProgramFile('weak.prg', [BlockType.boost]),
        ],
      );
      e.tick(floorTimeLimit + 1);
      expect(e.state, BattleState.timeOver);
      expect(e.floor, 1);
      expect(e.timeLeft, 0);
    });

    test('boss ranks every 10 and 100 floors', () {
      expect(rankForFloor(9), EnemyRank.normal);
      expect(rankForFloor(10), EnemyRank.midBoss);
      expect(rankForFloor(100), EnemyRank.boss);
    });

    test('a starter program climbs several floors then times out', () {
      final e = engine([
        BlockType.normalAttack,
        BlockType.normalAttack,
        BlockType.heavyAttack,
      ]);
      while (e.state == BattleState.running) {
        e.tick(1);
      }
      expect(e.state, BattleState.timeOver);
      expect(e.floor, greaterThan(5));
    });
  });

  group('program limits', () {
    test('rejects files over SSD block capacity or RAM capacity', () {
      const tooMany = ProgramFile('x', [
        BlockType.normalAttack,
        BlockType.normalAttack,
        BlockType.normalAttack,
        BlockType.normalAttack,
        BlockType.normalAttack,
      ]);
      expect(tooMany.validate(ssdBlocks: 4, ramGb: 10), isNotEmpty);
      const tooHeavy = ProgramFile('y', [
        BlockType.heavyAttack,
        BlockType.heavyAttack,
        BlockType.loop,
      ]);
      expect(tooHeavy.validate(ssdBlocks: 4, ramGb: 4), isNotEmpty);
      expect(
        () => BattleEngine(hardware: const Hardware(), files: [tooHeavy]),
        throwsArgumentError,
      );
    });
  });
}
