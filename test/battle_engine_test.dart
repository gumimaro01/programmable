import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/balance.dart';
import 'package:programmable/battle/battle_engine.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/battle/hardware.dart';
import 'package:programmable/battle/program.dart';

BattleEngine engine(List<BlockType> blocks, {double cpu = 1.0}) => BattleEngine(
  hardware: Hardware(cpuSpeed: cpu, ramGb: const [16], ssdBlocks: 10),
  files: [ProgramFile('t.prg', blocks)],
);

/// Damage of each volley: the hits a chip lands on one enemy in one go.
List<int> damages(List<BattleEvent> events) => [
  for (final e in events)
    if (e.damage > 0) e.damage,
];

/// Hits of each volley.
List<int> hitCounts(List<BattleEvent> events) => [
  for (final e in events)
    if (e.damage > 0) e.hits,
];

void main() {
  group('processing time', () {
    test('every block takes 0.5s at CPU 1.0x', () {
      expect(ProgramRunner.blockSeconds(1.0), 0.5);
    });

    test('CPU speed divides the time', () {
      expect(ProgramRunner.blockSeconds(2.0), 0.25);
      expect(ProgramRunner.blockSeconds(1.25), 0.4);
    });

    test('speed bonus shortens and speed penalty lengthens', () {
      expect(
        ProgramRunner.blockSeconds(1.0, speedBonus: 0.3),
        closeTo(0.5 / 1.3, 1e-9),
      );
      expect(ProgramRunner.blockSeconds(1.0, speedBonus: -0.2), 0.625);
      // Penalties cannot slow a block below 20% speed.
      expect(ProgramRunner.blockSeconds(1.0, speedBonus: -5), 2.5);
    });
  });

  group('execution order', () {
    test('blocks run top to bottom and loop back to the start', () {
      final e = engine([BlockType.normalAttack, BlockType.heavyAttack]);
      // 0.5s: normal hits. 1.0s: heavy hits. 1.5s: normal again.
      expect(damages(e.tick(0.49)), isEmpty);
      expect(damages(e.tick(0.01)), [15]);
      expect(damages(e.tick(0.49)), isEmpty);
      expect(damages(e.tick(0.01)), [40]);
      expect(damages(e.tick(0.5)), [15]);
      expect(e.runners.single.index, 1);
    });

    test('heavy attack takes the same time as a normal attack', () {
      final e = engine([BlockType.heavyAttack]);
      expect(damages(e.tick(1.0)), [40, 40]);
    });

    test('one big tick equals many small ticks', () {
      final files = [
        BlockType.normalAttack,
        BlockType.overload,
        BlockType.virus,
        BlockType.rapidShot,
        BlockType.execute,
      ];
      final a = engine(files);
      final b = engine(files);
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
      expect(damages(e.tick(1.0)), [80]);
    });

    test('boost is used up by the next block only', () {
      final e = engine([
        BlockType.boost,
        BlockType.normalAttack,
        BlockType.normalAttack,
      ]);
      expect(damages(e.tick(1.5)), [30, 15]);
    });

    test('chained boosts add up: +100% each', () {
      final e = engine([
        BlockType.boost,
        BlockType.boost,
        BlockType.heavyAttack,
      ], cpu: 1.0);
      expect(damages(e.tick(1.5)), [120]);
    });

    test('copies of the same MOD add up: three 集中 give +120%', () {
      final e = engine([
        BlockType.focus,
        BlockType.focus,
        BlockType.focus,
        BlockType.heavyAttack,
      ]);
      expect(damages(e.tick(2.0)), [88]);
    });

    test('copies add hits and penalties too', () {
      final hits = engine([
        BlockType.chain,
        BlockType.chain,
        BlockType.normalAttack,
      ]);
      final three = hits.tick(1.5);
      expect(damages(three), [3 * 15]);
      expect(hitCounts(three), [3]);
      final split = engine([
        BlockType.split,
        BlockType.split,
        BlockType.heavyAttack,
      ]);
      // -50% twice stops at the lowest factor, x0.1.
      expect(damages(split.tick(1.5)), [3 * 4]);
    });

    test('different MOD chips add up', () {
      final e = engine([
        BlockType.focus,
        BlockType.precise,
        BlockType.heavyAttack,
      ]);
      // +40% and +80%: 40 x 2.2 = 88.
      expect(damages(e.tick(1.5)), [88]);
    });

    test('a stacked bonus is used up by one attack', () {
      final e = engine([
        BlockType.focus,
        BlockType.heavyAttack,
        BlockType.focus,
        BlockType.heavyAttack,
      ]);
      expect(damages(e.tick(2.0)), [56, 56]);
    });

    test('loop of a MOD chip adds its bonus again', () {
      final e = engine([
        BlockType.focus,
        BlockType.loop,
        BlockType.heavyAttack,
      ]);
      expect(damages(e.tick(1.5)), [72]);
    });

    test('copies at different fusion levels each count at their level', () {
      final e = BattleEngine(
        hardware: const Hardware(ramGb: [24], ssdBlocks: 16),
        files: const [
          ProgramFile(
            'f',
            [BlockType.focus, BlockType.focus, BlockType.heavyAttack],
            levels: [0, 4],
          ),
        ],
      );
      // +40% and +80%: 40 x 2.2.
      expect(damages(e.tick(1.5)), [88]);
    });

    test('loop re-runs the previous block', () {
      final e = engine([BlockType.heavyAttack, BlockType.loop]);
      expect(damages(e.tick(0.5)), [40]);
      expect(damages(e.tick(0.49)), isEmpty);
      expect(damages(e.tick(0.01)), [40]);
    });

    test('loop of a boost stacks another +100%', () {
      final e = engine([
        BlockType.boost,
        BlockType.loop,
        BlockType.normalAttack,
      ]);
      expect(damages(e.tick(1.5)), [45]);
    });

    test('clock-up shortens the next attack', () {
      final e = engine([BlockType.clockUp, BlockType.heavyAttack]);
      // 0.5 + 0.5/1.3 ≈ 0.885s
      expect(damages(e.tick(0.88)), isEmpty);
      expect(damages(e.tick(0.01)), [40]);
    });

    test('bonuses carry over MOD blocks to the next attack', () {
      // clock-up, then boost, then heavy: heavy is boosted and faster.
      final e = engine([
        BlockType.clockUp,
        BlockType.boost,
        BlockType.heavyAttack,
      ]);
      expect(damages(e.tick(1.0 + 0.5 / 1.3 - 0.01)), isEmpty);
      expect(damages(e.tick(0.02)), [80]);
    });
  });

  group('MOD speed trades', () {
    test('overload: +50% power, 20% slower', () {
      final e = engine([BlockType.overload, BlockType.heavyAttack]);
      // 0.5 + 0.5/0.8 = 1.125s
      expect(damages(e.tick(1.12)), isEmpty);
      expect(damages(e.tick(0.01)), [60]);
    });

    test('heavy charge: +200% power, 40% slower', () {
      final e = engine([BlockType.heavyCharge, BlockType.heavyAttack]);
      // 0.5 + 0.5/0.6 ≈ 1.333s
      expect(damages(e.tick(1.33)), isEmpty);
      expect(damages(e.tick(0.01)), [120]);
    });

    test('lightweight: 60% faster, -30% power', () {
      final e = engine([BlockType.lightweight, BlockType.heavyAttack]);
      // 0.5 + 0.5/1.6 = 0.8125s
      expect(damages(e.tick(0.81)), isEmpty);
      expect(damages(e.tick(0.01)), [28]);
    });

    test('turbo and optimize', () {
      final t = engine([BlockType.turbo, BlockType.heavyAttack]);
      expect(damages(t.tick(0.75)), [28]);
      final o = engine([BlockType.optimize, BlockType.heavyAttack]);
      expect(damages(o.tick(0.5 + 0.5 / 1.7 + 0.001)), [68]);
    });

    test('warm-up speeds up the whole file until the floor changes', () {
      final e = engine([BlockType.warmUp, BlockType.jab]);
      e.tick(0.5); // warm-up +10%
      final r = e.runners.single;
      expect(r.warmUp, closeTo(0.1, 1e-9));
      expect(r.duration, closeTo(0.5 / 1.1, 1e-9));
    });
  });

  group('attack effects', () {
    test('rapid shot hits 3 times', () {
      final events = engine([BlockType.rapidShot]).tick(0.5);
      expect(damages(events), [3 * 8]);
      expect(hitCounts(events), [3]);
    });

    test('chain doubles the hits', () {
      final e = engine([BlockType.chain, BlockType.heavyAttack]);
      final events = e.tick(1.0);
      expect(damages(events), [2 * 40]);
      expect(hitCounts(events), [2]);
    });

    test('MODs count for every hit, and extra hits grow with the chip', () {
      List<BattleEvent> run(BlockType mod, BlockType attack) =>
          engine([for (var i = 0; i < 2; i++) mod, attack]).tick(1.5);
      // +80% on each of the 3 hits: 3 x 29.
      expect(damages(run(BlockType.focus, BlockType.triple)), [87]);
      // +200% hits: 1 becomes 3, and 3 become 9.
      for (final (b, hits) in [(BlockType.jab, 3), (BlockType.triple, 9)]) {
        final all = hitCounts(run(BlockType.chain, b));
        expect(all.fold(0, (a, n) => a + n), hits);
      }
    });

    test('double strike hits twice and both hits are boosted', () {
      final e = BattleEngine(
        hardware: const Hardware(ramGb: [8]),
        files: const [
          ProgramFile('d', [BlockType.boost, BlockType.doubleStrike]),
        ],
      );
      // The first one beats B1 (60 HP), the second strikes the next enemy.
      expect(damages(e.tick(1.0)), [80, 80]);
    });

    test('first strike is x4 only on the first hit of a floor', () {
      final e = engine([BlockType.firstStrike]);
      expect(damages(e.tick(0.5)), [80]); // 1F (60 HP) cleared
      expect(e.floor, 2);
      expect(damages(e.tick(0.5)), [80]);
    });

    test('execute is x3 at 30% HP or less', () {
      final e = BattleEngine(
        hardware: const Hardware(ramGb: [8]),
        files: const [
          ProgramFile('x', [BlockType.heavyAttack, BlockType.execute]),
        ],
      );
      // 1F has 60 HP: heavy leaves 20 (33%), so execute is not boosted.
      expect(damages(e.tick(1.0)), [40, 30]);
      final f2 = enemyHpForFloor(2);
      e.tick(0.5); // heavy on 2F
      expect(e.enemyHp, f2 - 40);
      final boosted = e.enemyHp <= f2 * executeHpRatio;
      expect(damages(e.tick(0.5)), [boosted ? 90 : 30]);
    });

    test('sniper is x2 against bosses', () {
      final e = engine([BlockType.sniper]);
      const run = ActionRun(
        block: BlockType.sniper,
        viaLoop: false,
        powerFactor: 1,
        hits: 1,
        basePower: 25,
      );
      expect(e.damageOf(run), 25);
      e.floor = 10;
      expect(e.damageOf(run), 50);
    });

    test('combo grows with the hits landed on the floor', () {
      final e = BattleEngine(
        hardware: const Hardware(ramGb: [8]),
        files: const [
          ProgramFile('c', [
            BlockType.jab,
            BlockType.jab,
            BlockType.jab,
            BlockType.combo,
          ]),
        ],
      );
      expect(damages(e.tick(2.0)), [10, 10, 10, 18 + 3]);
    });

    test('finale scales with the number of blocks in the file', () {
      final e = BattleEngine(
        hardware: const Hardware(ramGb: [8]),
        files: const [
          ProgramFile('f', [
            BlockType.jab,
            BlockType.jab,
            BlockType.jab,
            BlockType.finale,
          ]),
        ],
      );
      expect(damages(e.tick(2.0)).last, 60);
    });

    test('overflow is stronger with more time left', () {
      final e = engine([BlockType.overflow]);
      // 29.5s left -> 10 + 3 x 29 = 97
      expect(damages(e.tick(0.5)), [97]);
    });

    test('virus deals damage every second, 5 times, and stacks', () {
      final e = BattleEngine(
        hardware: const Hardware(ramGb: [4]),
        files: const [
          ProgramFile('v', [BlockType.virus, BlockType.focus]),
        ],
      );
      // Virus at 0.5s, ticks at 1.5, 2.5, ... ; second virus at 1.5s
      // (boosted +40% by focus: 21 per tick).
      expect(damages(e.tick(1.5)), [15]);
      expect(damages(e.tick(1.0)), [15, 21]);
    });
  });

  group('floors', () {
    test(
      'defeating the enemy moves to the next floor and resets the timer',
      () {
        final e = engine([BlockType.heavyAttack]);
        expect(e.enemyHp, enemyHpForFloor(1));
        final hitsNeeded = (enemyHpForFloor(1) / 40).ceil();
        final events = e.tick(hitsNeeded * 0.5);
        expect(events.map((x) => x.message), contains('B1 撃破'));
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

    test('RAM sticks are pooled: 4GB + 1GB runs a 5GB file', () {
      const fiveGb = ProgramFile('z', [
        BlockType.heavyAttack,
        BlockType.heavyAttack,
        BlockType.normalAttack,
      ]);
      const hw = Hardware(ramGb: [4.0, 1.0]);
      expect(hw.totalRamGb, 5.0);
      expect(BattleEngine(hardware: hw, files: [fiveGb]).runners, hasLength(1));
      expect(
        () => BattleEngine(hardware: hw, files: [fiveGb, fiveGb]),
        throwsArgumentError,
      );
    });
  });
}
