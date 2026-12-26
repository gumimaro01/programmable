import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/battle_engine.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/battle/hardware.dart';
import 'package:programmable/battle/program.dart';
import 'package:programmable/game/chip_text.dart';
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
    test('seven public tiers from C to XR', () {
      expect(Rarity.publicTiers.map((r) => r.label), [
        'C',
        'UC',
        'R',
        'SR',
        'SSR',
        'LR',
        'XR',
      ]);
    });

    test(
      'the first 120 blocks are split across the tiers, fewer at the top',
      () {
        int count(Rarity r) =>
            BlockType.values.where((b) => b.rarity == r && !b.expansion).length;
        expect(
          [for (final r in Rarity.values) count(r)],
          [22, 21, 21, 19, 15, 11, 8, 3, 0],
        );
      },
    );

    test('data mining rates add up to 100% and drop with rarity', () {
      for (final kind in GachaKind.values) {
        expect(kind.rates.values.fold(0, (a, b) => a + b), 1000);
        final rates = [for (final r in Rarity.values) ?kind.rates[r]];
        for (var i = 1; i < rates.length; i++) {
          expect(rates[i], lessThan(rates[i - 1]));
        }
      }
      expect(gachaRates, GachaKind.normal.rates);
    });
  });

  group('fusion numbers', () {
    test('+0 is x1.0, +5 is x2.25, +10 is x3.5, and so on without end', () {
      expect(levelFactor(0), 1.0);
      expect(levelFactor(5), 2.25);
      expect(levelFactor(10), 3.5);
      expect(levelFactor(15), 4.75);
      expect(levelFactor(endlessBlockLevel), 1 + endlessBlockLevel * .25);
      // Speed, time and the like stop at +10.
      expect(limitedLevelFactor(10), 3.5);
      expect(limitedLevelFactor(endlessBlockLevel), 3.5);
    });

    test('power and positive MOD bonuses grow; penalties stay', () {
      expect(BlockType.heavyAttack.powerAt(10), 140);
      expect(BlockType.normalAttack.powerAt(3), 26); // 15 x 1.75 = 26.25
      expect(BlockType.boost.powerBonusAt(10), closeTo(3.5, 1e-9));
      expect(BlockType.overdrive.powerBonusAt(10), closeTo(5.25, 1e-9));
      expect(BlockType.overdrive.speedBonusAt(10), -0.2);
      expect(BlockType.compress.powerBonusAt(10), -0.2);
      expect(BlockType.timeExtend.perUnitAt(10), 7);
      expect(BlockType.timeExtend.capAt(10), 21);
      // Floors per +1 is not an effect strength, so it stays.
      expect(BlockType.deepStrike.perUnitAt(10), BlockType.deepStrike.perUnit);
    });

    test('a +10 attack hits 3.5 times as hard in battle', () {
      final e = engine([BlockType.normalAttack], [10]);
      expect(damages(e.tick(0.5)), [53]); // 15 x 3.5 = 52.5
    });

    test('a +10 MOD gives its bonus 3.5 times over', () {
      // 増幅 +10: +350%, so 通常攻撃 +0 hits for 15 x 4.5 = 67.5.
      final e = engine([BlockType.boost, BlockType.normalAttack], [10, 0]);
      expect(damages(e.tick(1.0)), [68]);
    });

    test('the preview lists every number that grows, and only those', () {
      for (final b in BlockType.values) {
        final rows = fusionChanges(b, 0);
        expect(rows.isNotEmpty, b.growsWithLevel, reason: b.label);
        // Rounding can hide one step, but not all ten.
        final later = fusionChanges(b, 9);
        for (var i = 0; i < rows.length; i++) {
          expect(later[i].after, isNot(rows[i].before), reason: b.label);
        }
      }
      expect(fusionChanges(BlockType.heavyAttack, 0), [
        (label: '威力', before: '40', after: '50'),
      ]);
      expect(fusionChanges(BlockType.boost, 0), [
        (label: '威力', before: '+100%', after: '+125%'),
      ]);
    });

    test('a loop re-runs its target at the target level', () {
      final e = engine([BlockType.normalAttack, BlockType.loop], [10, 0]);
      expect(damages(e.tick(1.0)), [53, 53]);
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

    test('each fusion level is listed as its own card', () {
      final g = gameWith([
        BlockType.jab,
        BlockType.jab,
        BlockType.jab,
        BlockType.heavyAttack,
      ]);
      g.fuseType(BlockType.jab); // jab +1, jab +0
      final kinds = g.cardKinds;
      expect(kinds.toSet(), {
        (type: BlockType.jab, level: 1),
        (type: BlockType.jab, level: 0),
        (type: BlockType.heavyAttack, level: 0),
      });
      // Higher level first within a block.
      expect(
        kinds.indexOf((type: BlockType.jab, level: 1)),
        lessThan(kinds.indexOf((type: BlockType.jab, level: 0))),
      );
      expect(g.ownedCountAt(BlockType.jab, 1), 1);
      expect(g.ownedCountAt(BlockType.jab, 0), 1);
      expect(g.ownedCountAt(BlockType.jab, 2), 0);
    });

    test('fusing a card raises that card, using up a lower spare', () {
      final g = gameWith(List.filled(5, BlockType.jab));
      g.fuseType(BlockType.jab);
      g.fuseType(BlockType.jab); // +2, +0, +0
      expect(g.fuseCard(BlockType.jab, 0), isNull); // +2, +1
      expect(g.copiesOf(BlockType.jab).map((b) => b.level).toList(), [2, 1]);
      expect(g.fuseCard(BlockType.jab, 1), isNotNull); // only a +2 spare
      expect(g.fuseCard(BlockType.jab, 2), isNull); // +2 uses up the +1
      expect(g.copiesOf(BlockType.jab).map((b) => b.level).toList(), [3]);
      expect(g.fuseCard(BlockType.jab, 0), isNotNull);
    });

    test('a file can take a card at a chosen level', () {
      final g = gameWith(List.filled(3, BlockType.jab));
      g.fuseType(BlockType.jab); // +1, +0
      final f = g.createFile();
      expect(g.addBlock(f, BlockType.jab, level: 0), isNull);
      expect(g.toProgram(f).levels, [0]);
      expect(g.addBlock(f, BlockType.jab, level: 0), isNotNull);
      expect(g.freeCountAt(BlockType.jab, 1), 1);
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
