import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/battle_engine.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/battle/hardware.dart';
import 'package:programmable/battle/program.dart';
import 'package:programmable/game/game_state.dart';

BattleEngine engine(List<BlockType> blocks, List<int> levels) => BattleEngine(
  hardware: const Hardware(cpuSpeed: 1, ramGb: [16], ssdBlocks: 10),
  files: [ProgramFile('t.prg', blocks, levels: levels)],
);

List<int> damages(List<BattleEvent> events) => [
  for (final e in events)
    if (e.damage > 0) e.damage,
];

/// A game with no starter files and the given cards.
GameState gameWith(List<BlockType> cards) =>
    GameState(inventory: cards, files: []);

void main() {
  group('rarity', () {
    test('seven tiers from C to XR', () {
      expect(Rarity.values.map((r) => r.label), [
        'C',
        'UC',
        'R',
        'SR',
        'SSR',
        'LR',
        'XR',
      ]);
    });

    test('the 100 blocks are split across the tiers, fewer at the top', () {
      int count(Rarity r) =>
          BlockType.values.where((b) => b.rarity == r).length;
      expect(
        [for (final r in Rarity.values) count(r)],
        [20, 18, 18, 16, 13, 9, 6],
      );
    });

    test('data mining rates add up to 100% and drop with rarity', () {
      expect(gachaRates.values.fold(0, (a, b) => a + b), 1000);
      final rates = [for (final r in Rarity.values) gachaRates[r]!];
      for (var i = 1; i < rates.length; i++) {
        expect(rates[i], lessThan(rates[i - 1]));
      }
    });
  });

  group('fusion numbers', () {
    test('+0 is x1.0, +5 is x1.5, +10 is x2.0, and it stops at +10', () {
      expect(levelFactor(0), 1.0);
      expect(levelFactor(5), 1.5);
      expect(levelFactor(10), 2.0);
      expect(levelFactor(15), 2.0);
    });

    test('power and positive MOD bonuses grow; penalties stay', () {
      expect(BlockType.heavyAttack.powerAt(10), 80);
      expect(BlockType.normalAttack.powerAt(3), 20); // 15 x 1.3 = 19.5
      expect(BlockType.boost.powerBonusAt(10), closeTo(2.0, 1e-9));
      expect(BlockType.overdrive.powerBonusAt(10), closeTo(3.0, 1e-9));
      expect(BlockType.overdrive.speedBonusAt(10), -0.2);
      expect(BlockType.compress.powerBonusAt(10), -0.2);
      expect(BlockType.timeExtend.perUnitAt(10), 4);
      expect(BlockType.timeExtend.capAt(10), 12);
      // Floors per +1 is not an effect strength, so it stays.
      expect(BlockType.deepStrike.perUnitAt(10), BlockType.deepStrike.perUnit);
    });

    test('a +10 attack hits twice as hard in battle', () {
      final e = engine([BlockType.normalAttack], [10]);
      expect(damages(e.tick(0.5)), [30]);
    });

    test('a +10 MOD gives its bonus twice over', () {
      // 増幅 +10: +200%, so 通常攻撃 +0 hits for 15 x 3.
      final e = engine([BlockType.boost, BlockType.normalAttack], [10, 0]);
      expect(damages(e.tick(1.0)), [45]);
    });

    test('a loop re-runs its target at the target level', () {
      final e = engine([BlockType.normalAttack, BlockType.loop], [10, 0]);
      expect(damages(e.tick(1.0)), [30, 30]);
    });
  });

  group('fusing cards', () {
    test('a duplicate is used up for +1', () {
      final g = gameWith([BlockType.heavyAttack, BlockType.heavyAttack]);
      expect(g.fuseType(BlockType.heavyAttack), isNull);
      expect(g.ownedCount(BlockType.heavyAttack), 1);
      expect(g.bestLevel(BlockType.heavyAttack), 1);
    });

    test('needs a spare duplicate of the same block', () {
      final g = gameWith([BlockType.heavyAttack, BlockType.jab]);
      expect(g.fuseType(BlockType.heavyAttack), isNotNull);
      final target = g.copiesOf(BlockType.heavyAttack).first;
      final jab = g.copiesOf(BlockType.jab).first;
      expect(g.fuse(target, jab), isNotNull);
      expect(target.level, 0);
      expect(g.inventory.length, 2);
    });

    test('a duplicate placed in a file is not used up', () {
      final g = gameWith([BlockType.heavyAttack, BlockType.heavyAttack]);
      final f = g.createFile();
      expect(g.addBlock(f, BlockType.heavyAttack), isNull);
      // The card in the file is raised, the spare is used up.
      expect(g.fuseType(BlockType.heavyAttack), isNull);
      expect(g.block(f.blockIds.single).level, 1);
      expect(g.fuseType(BlockType.heavyAttack), isNotNull);
    });

    test('stops at +10', () {
      final g = gameWith(List.filled(12, BlockType.jab));
      for (var i = 0; i < 10; i++) {
        expect(g.fuseType(BlockType.jab), isNull);
      }
      expect(g.bestLevel(BlockType.jab), maxBlockLevel);
      expect(g.ownedCount(BlockType.jab), 2);
      // The +10 card is full, and it is never used up to raise the other.
      expect(g.fuseType(BlockType.jab), isNotNull);
      final levels = g.copiesOf(BlockType.jab).map((b) => b.level).toList();
      expect(levels, [10, 0]);
    });

    test('files use the strongest free copy and run at its level', () {
      final g = gameWith(List.filled(3, BlockType.jab));
      g.fuseType(BlockType.jab);
      final f = g.createFile();
      g.addBlock(f, BlockType.jab);
      g.addBlock(f, BlockType.jab);
      expect(g.toProgram(f).levels, [1, 0]);
    });

    test('levels are saved, and old saves load at +0', () {
      final g = gameWith([BlockType.jab, BlockType.jab]);
      g.fuseType(BlockType.jab);
      final json = g.toJson();
      final loaded = GameState()..restore(json);
      expect(loaded.bestLevel(BlockType.jab), 1);

      final old = g.toJson();
      for (final b in (old['blocks'] as List).cast<Map>()) {
        b.remove('level');
      }
      expect((GameState()..restore(old)).bestLevel(BlockType.jab), 0);
    });
  });
}
