import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/balance.dart';
import 'package:programmable/battle/battle_engine.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/battle/hardware.dart';
import 'package:programmable/game/catalog.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/game/parts.dart';

GameState emptyState({
  List<BlockType> inventory = const [],
  int gold = 0,
  Hardware hardware = Hardware.initial,
  math.Random? random,
}) => GameState(
  inventory: inventory,
  files: [],
  gold: gold,
  hardware: hardware,
  random: random,
);

void main() {
  group('starter state', () {
    test('main.prg fits the initial hardware and runs on the device', () {
      final s = GameState();
      expect(s.files.single.name, 'main.prg');
      expect(s.selectedProgram, s.files.single);
      expect(s.runFiles.single.blocks, [
        BlockType.normalAttack,
        BlockType.normalAttack,
        BlockType.normalAttack,
      ]);
      // Starter chips: 通常攻撃 (all in main.prg) and a spare MOD 微調整.
      expect(
        s.inventory.map((b) => b.type).toList()
          ..sort((a, b) => a.index - b.index),
        [
          BlockType.normalAttack,
          BlockType.normalAttack,
          BlockType.normalAttack,
          BlockType.tweak,
        ],
      );
      expect(s.freeCount(BlockType.tweak), 1);
    });

    test('the starting gear is stopped by the 20F mid-boss', () {
      final s = GameState();
      final e = BattleEngine(hardware: s.hardware, files: s.runFiles);
      while (e.state == BattleState.running) {
        e.tick(0.1);
      }
      expect(e.state, BattleState.timeOver);
      expect(e.floor, 20);
    });
  });

  group('program files', () {
    test('a chip in one file can also go into another file', () {
      final s = emptyState(inventory: [BlockType.heavyAttack]);
      final a = s.createFile();
      final b = s.createFile();
      expect(s.addBlock(a, BlockType.heavyAttack), isNull);
      expect(s.addBlock(b, BlockType.heavyAttack), isNull);
      expect(b.blockIds.single, a.blockIds.single);
      // Still in use, so it is never spent as material.
      expect(s.freeCount(BlockType.heavyAttack), 0);
      expect(s.fileUsing(a.blockIds.single), a);
    });

    test('a copy goes into one file at most once', () {
      final s = emptyState(inventory: [BlockType.heavyAttack]);
      final a = s.createFile();
      expect(s.addBlock(a, BlockType.heavyAttack), isNull);
      expect(s.placeableCount(a, BlockType.heavyAttack), 0);
      expect(s.addBlock(a, BlockType.heavyAttack), isNotNull);
      expect(a.blockIds, hasLength(1));
    });

    test('shared chips survive a save and load', () {
      final s = emptyState(inventory: [BlockType.heavyAttack]);
      final a = s.createFile();
      final b = s.createFile();
      s.addBlock(a, BlockType.heavyAttack);
      s.addBlock(b, BlockType.heavyAttack);
      final t = GameState()..restore(s.toJson());
      final files = t.files.where((f) => f.blockIds.isNotEmpty).toList();
      expect(files, hasLength(2));
      expect(files[0].blockIds.single, files[1].blockIds.single);
    });

    test('another file reuses a copy in use and keeps spares free', () {
      final s = emptyState(
        inventory: [BlockType.normalAttack, BlockType.normalAttack],
      );
      final a = s.createFile();
      final b = s.createFile();
      expect(s.addBlock(a, BlockType.normalAttack), isNull);
      expect(s.addBlock(b, BlockType.normalAttack), isNull);
      expect(a.blockIds.single, b.blockIds.single);
      expect(s.freeCount(BlockType.normalAttack), 1);
    });

    test('removing a block frees it again', () {
      final s = emptyState(inventory: [BlockType.loop]);
      final a = s.createFile();
      s.addBlock(a, BlockType.loop);
      s.removeBlockAt(a, 0);
      expect(s.freeCount(BlockType.loop), 1);
    });

    test('SSD block capacity caps blocks per file', () {
      final s = emptyState(
        inventory: List.filled(5, BlockType.normalAttack),
        hardware: const Hardware(ramGb: [8.0], ssdBlocks: 4),
      );
      final f = s.createFile();
      for (var i = 0; i < 4; i++) {
        expect(s.addBlock(f, BlockType.normalAttack), isNull);
      }
      expect(s.addBlock(f, BlockType.normalAttack), contains('SSD'));
      expect(f.blockIds.length, 4);
    });

    test('going over the RAM is allowed but the file cannot run', () {
      final s = emptyState(
        inventory: [BlockType.heavyAttack, BlockType.boost, BlockType.loop],
      );
      final f = s.createFile();
      expect(s.addBlock(f, BlockType.heavyAttack), isNull);
      expect(s.addBlock(f, BlockType.boost), isNull);
      expect(s.selectProgram(f), isNull);
      expect(s.isOverRam(f), isFalse);
      expect(s.addBlock(f, BlockType.loop), isNull);
      expect(s.isOverRam(f), isTrue);
      // It came off the RAM and can't go back on.
      expect(s.selectedProgram, isNull);
      expect(s.selectProgram(f), contains('RAM'));
      expect(s.runFiles, isEmpty);
      // Taking a block out makes it runnable again.
      s.removeBlockAt(f, 2);
      expect(s.isOverRam(f), isFalse);
      expect(s.selectProgram(f), isNull);
    });

    test('new files take a name, note, icon and colour', () {
      final s = emptyState();
      final f = s.createFile(
        name: ' boss ',
        note: 'ボス用',
        icon: 'bolt',
        color: 3,
      );
      expect(f.name, 'boss.prg');
      expect(f.note, 'ボス用');
      expect(f.icon, 'bolt');
      expect(f.color, 3);
      expect(s.createFile().icon, defaultFileIcon);
      s.updateFileInfo(f, name: '', note: '', icon: 'heart', color: 1);
      expect(f.name, 'boss.prg'); // a blank name keeps the old one
      expect((f.note, f.icon, f.color), ('', 'heart', 1));
      final copy = emptyState()..restore(s.toJson());
      expect(copy.files.first.icon, 'heart');
      expect(copy.files.first.color, 1);
      expect(copy.files.last.icon, defaultFileIcon);
    });

    test('moveBlock reorders and ignores out-of-range moves', () {
      final s = emptyState(
        inventory: [BlockType.boost, BlockType.normalAttack],
      );
      final f = s.createFile();
      s.addBlock(f, BlockType.boost);
      s.addBlock(f, BlockType.normalAttack);
      s.moveBlock(f, 1, 0);
      expect(s.toProgram(f).blocks, [BlockType.normalAttack, BlockType.boost]);
      s.moveBlock(f, 0, -1);
      expect(s.toProgram(f).blocks.first, BlockType.normalAttack);
    });

    test('new files get unique names and rename adds .prg', () {
      final s = emptyState();
      final a = s.createFile();
      final b = s.createFile();
      expect(a.name, isNot(b.name));
      s.renameFile(a, 'boss_killer');
      expect(a.name, 'boss_killer.prg');
      s.renameFile(a, '   ');
      expect(a.name, 'boss_killer.prg');
    });

    test('a duplicate has the same contents and is edited separately', () {
      final s = emptyState(
        inventory: [BlockType.boost, BlockType.normalAttack],
      );
      final f = s.createFile(name: 'boss', note: 'ボス用', icon: 'bolt', color: 3);
      final other = s.createFile(name: 'other');
      s.addBlock(f, BlockType.boost);
      s.addBlock(f, BlockType.normalAttack);
      expect(s.selectProgram(f), isNull);

      final copy = s.duplicateFile(f);
      expect(s.files, [f, copy, other]);
      expect(copy.name, 'boss_2.prg');
      expect((copy.note, copy.icon, copy.color), ('ボス用', 'bolt', 3));
      expect(copy.blockIds, f.blockIds);
      expect(s.selectedProgram, f);
      expect(s.selectProgram(copy), isNull); // it can run as it is

      s.removeBlockAt(copy, 0);
      expect(s.toProgram(copy).blocks, [BlockType.normalAttack]);
      expect(s.toProgram(f).blocks, [BlockType.boost, BlockType.normalAttack]);

      final loaded = emptyState()..restore(s.toJson());
      expect(loaded.files.map((f) => f.name), [
        'boss.prg',
        'boss_2.prg',
        'other.prg',
      ]);
      expect(loaded.files[1].blockIds, copy.blockIds);
    });

    test('duplicates get free names within the length limit', () {
      final s = emptyState();
      final f = s.createFile(name: 'boss');
      expect(s.duplicateFile(f).name, 'boss_2.prg');
      final third = s.duplicateFile(f);
      expect(third.name, 'boss_3.prg');
      expect(s.duplicateFile(third).name, 'boss_4.prg');
      final long = s.createFile(name: 'あ' * maxFileName);
      expect(s.duplicateFile(long).name, '${'あ' * (maxFileName - 2)}_2.prg');
    });

    test('deleting a file frees its blocks and its RAM slot', () {
      final s = emptyState(inventory: [BlockType.normalAttack]);
      final f = s.createFile();
      s.addBlock(f, BlockType.normalAttack);
      s.selectProgram(f);
      s.deleteFile(f);
      expect(s.selectedProgram, isNull);
      expect(s.freeCount(BlockType.normalAttack), 1);
    });
  });

  group('RAM assignment', () {
    test('legacy assignments select the first runnable file without deleting others', () {
      final s = GameState(
        inventory: [
          BlockType.normalAttack,
          BlockType.normalAttack,
          BlockType.normalAttack,
          BlockType.boost,
        ],
      );
      final second = s.createFile();
      s.addBlock(second, BlockType.boost);
      final json = s.toJson();
      s.restore({
        ...json,
        'ram': [0, 1],
      });
      expect(s.files.length, 2);
      expect(s.selectedProgram, s.files.first);
      expect(s.runFiles, hasLength(1));
      s.restore({
        ...json,
        'ram': [null, -1, 1],
      });
      expect(s.selectedProgram, s.files.last);
    });

    test('RAM is the sum of every stick (4GB + 1GB = 5GB)', () {
      final s = emptyState(
        inventory: [
          BlockType.heavyAttack,
          BlockType.heavyAttack,
          BlockType.normalAttack,
          BlockType.normalAttack,
        ],
        hardware: const Hardware(ramGb: [4.0, 1.0], ssdBlocks: 10),
      );
      expect(s.maxRamGb, 5.0);
      final f = s.createFile();
      expect(s.addBlock(f, BlockType.heavyAttack), isNull);
      expect(s.addBlock(f, BlockType.heavyAttack), isNull);
      // 4GB used; the 1GB stick makes room for one more 1GB block.
      expect(s.addBlock(f, BlockType.normalAttack), isNull);
      expect(s.costOf(f), 5.0);
      // A sixth GB can be placed but makes the file over the RAM.
      expect(s.addBlock(f, BlockType.normalAttack), isNull);
      expect(s.isOverRam(f), isTrue);
      s.removeBlockAt(f, 3);
      // A 5GB file uses both sticks and goes into battle.
      expect(s.selectProgram(f), isNull);
      expect(s.runFiles.single.totalCostGb, 5.0);
      expect(s.runHardware.totalRamGb, 5.0);
    });

    test('switching programs releases all pooled RAM', () {
      final s = emptyState(
        inventory: [
          BlockType.heavyAttack,
          BlockType.heavyAttack,
          BlockType.boost,
        ],
        hardware: const Hardware(ramGb: [4.0, 2.0]),
      );
      final a = s.createFile();
      s.addBlock(a, BlockType.heavyAttack);
      s.addBlock(a, BlockType.heavyAttack);
      final b = s.createFile();
      s.addBlock(b, BlockType.boost);
      expect(s.selectProgram(a), isNull);
      expect(s.selectProgram(b), isNull);
      expect(s.ramUsedGb(), 2.0);
      expect(s.runFiles.length, 1);
    });

    test('a replacement can use the entire pool', () {
      final s = emptyState(
        inventory: [
          BlockType.heavyAttack,
          BlockType.heavyAttack,
          BlockType.heavyAttack,
        ],
        hardware: const Hardware(ramGb: [4.0, 1.0]),
      );
      final a = s.createFile();
      s.addBlock(a, BlockType.heavyAttack);
      s.addBlock(a, BlockType.heavyAttack);
      final b = s.createFile();
      s.addBlock(b, BlockType.heavyAttack);
      expect(s.selectProgram(a), isNull);
      expect(s.selectProgram(b), isNull);
      expect(s.selectedProgram, b);
    });

    test('recordRun pays for cleared floors and keeps the best floor', () {
      final s = emptyState();
      expect(s.recordRun(12).gold, goldForRun(1, 11));
      s.recordRun(5);
      expect(s.gold, goldForRun(1, 11) + goldForRun(1, 4));
      expect(s.bestFloor, 12);
    });

    test('cleared floors can drop chips into the inventory', () {
      final s = emptyState(random: math.Random(7));
      final r = s.recordRun(1001, floorsCleared: 1000);
      expect(r.drops, isNotEmpty);
      for (final t in r.drops) {
        expect(s.ownedCount(t), greaterThan(0));
        expect(s.discovered(t), isTrue);
      }
      expect(s.inventory.length, r.drops.length);
      // A run that clears nothing drops nothing.
      expect(emptyState().recordRun(1).drops, isEmpty);
    });

    test('battle drops are rarer than the normal gacha', () {
      final normal = GachaKind.normal.rates;
      final total = battleDropRates.values.fold(0, (a, b) => a + b);
      expect(total, 1000);
      expect(battleDropRates[Rarity.xr], isNull);
      for (final r in [Rarity.r, Rarity.sr, Rarity.ssr, Rarity.lr]) {
        expect(battleDropRates[r]!, lessThan(normal[r]!), reason: r.label);
      }
      // A chip per cleared floor is worth far less than its gold buys:
      // about 9 chips from a full 1000F run, against 60 normal pulls.
      final expected = [
        for (var f = 1; f <= 1000; f++) battleChipDropChance[rankForFloor(f)]!,
      ].fold(0.0, (a, b) => a + b);
      expect(expected, lessThan(goldForRun(1, 1000) / gachaSinglePrice / 5));
    });

    test('battle drops follow the drop rates over many floors', () {
      final s = emptyState(random: math.Random(11));
      final drops = [for (var i = 0; i < 200; i++) ...s.rollChipDrops(1, 1000)];
      expect(drops.any((t) => t.rarity == Rarity.xr || t.secret), isFalse);
      final c = drops.where((t) => t.rarity == Rarity.c).length;
      expect(c / drops.length, closeTo(0.62, 0.05));
    });

    test('gold grows with the floor and pays more for bosses', () {
      expect(goldForFloor(1), 15);
      expect(goldForFloor(59), 22);
      expect(goldForFloor(10), 16 * 5);
      expect(goldForFloor(100), 27 * 20);
      expect(goldForFloor(1000), 140 * 20);
    });

    test('run gold matches the spec table', () {
      expect(goldForRun(1, 50), 1256);
      expect(goldForRun(1, 100), 3353);
      expect(goldForRun(1, 300), 15878);
      expect(goldForRun(1, 1000), 120750);
    });

    test('only floors cleared in this run pay', () {
      final s = emptyState()..bestFloor = 600;
      // Started on 491F and lost on 520F: 491F to 519F pay.
      expect(
        s.recordRun(520, startFloor: 491, floorsCleared: 519).gold,
        goldForRun(491, 519),
      );
      // Losing on the start floor pays nothing.
      expect(s.recordRun(491, startFloor: 491).gold, 0);
      // A full clear pays every floor from the start, 1000F included.
      expect(
        s.recordRun(1000, startFloor: 991, floorsCleared: 1000).gold,
        goldForRun(991, 1000),
      );
    });

    test('recordRun rolls a metal drop for each boss beaten in the run', () {
      expect(bossMetalDropChance, 0.01);
      // 10,000 runs through B100 beat 10 bosses each: about 1,000 drops.
      final s = emptyState(random: math.Random(5));
      var drops = 0;
      for (var i = 0; i < 10000; i++) {
        drops += s.recordRun(101).chips;
      }
      expect(s.chips, drops);
      expect(drops, inInclusiveRange(850, 1150));
      // Normal floors never drop, nor does the floor the run ended on.
      final none = emptyState(random: math.Random(6));
      for (var i = 0; i < 2000; i++) {
        expect(none.recordRun(10).chips, 0);
        expect(none.recordRun(19, startFloor: 11).chips, 0);
      }
    });

    test('double gold doubles the run gold, and an ad doubles it again', () {
      final s = emptyState(gold: 0)..setDoubleGold(true);
      final reward = s.recordRun(12);
      expect(reward.gold, goldForRun(1, 11) * 2);
      expect(s.gold, reward.gold);
      s.claimDoubleReward(reward);
      expect(s.gold, goldForRun(1, 11) * 4);
    });

    test('double reward pays the run gold again, not chips', () {
      final s = emptyState(gold: 0);
      final reward = s.recordRun(101);
      expect(s.claimDoubleReward(reward), reward.gold);
      expect(s.gold, reward.gold * 2);
      expect(s.chips, reward.chips);
    });
  });

  group('data mining', () {
    test('refuses without enough gold', () {
      final s = emptyState(gold: gachaSinglePrice - 1);
      expect(s.mine(1), isNull);
      expect(s.inventory, isEmpty);
    });

    test('single and ten pulls charge their price and add blocks', () {
      final s = emptyState(
        gold: gachaSinglePrice + gachaTenPrice, // 2,000G + 18,000G
        random: math.Random(1),
      );
      expect(s.mine(1)!.length, 1);
      expect(s.mine(10)!.length, 10);
      expect(s.gold, 0);
      expect(s.inventory.length, 11);
    });

    test('effective rates only cover rarities that have blocks', () {
      final rates = GameState.effectiveRates;
      final total = rates.values.fold(0.0, (a, b) => a + b);
      expect(total, closeTo(1, 1e-9));
      for (final r in rates.keys) {
        expect(BlockType.values.any((t) => rarityOf(t) == r), isTrue);
      }
    });

    test('prices follow the spec', () {
      expect(GachaKind.normal.price(1, GachaCurrency.gold), 2000);
      expect(GachaKind.normal.price(10, GachaCurrency.gold), 18000);
      expect(GachaKind.rare.price(1, GachaCurrency.gold), 10000);
      expect(GachaKind.rare.price(10, GachaCurrency.gold), 90000);
      expect(GachaKind.rare.price(1, GachaCurrency.chip), 1);
      expect(GachaKind.rare.price(10, GachaCurrency.chip), 10);
    });

    test('the normal gacha takes gold or ads, the rare gold or chips', () {
      expect(GachaKind.normal.currencies, [
        GachaCurrency.gold,
        GachaCurrency.ad,
      ]);
      expect(GachaKind.rare.currencies, [
        GachaCurrency.gold,
        GachaCurrency.chip,
      ]);
      final s = emptyState(gold: 0)
        ..chips = 100
        ..bestFloor = 100;
      expect(s.mine(1, currency: GachaCurrency.chip), isNull);
      expect(
        s.mine(1, kind: GachaKind.rare, currency: GachaCurrency.ad),
        isNull,
      );
      expect(s.chips, 100);
    });

    test('chips pay for the rare gacha, 1 per pull', () {
      final s = emptyState(gold: 0, random: math.Random(2))
        ..chips = 11
        ..bestFloor = 100;
      const rare = GachaKind.rare;
      expect(s.mine(1, kind: rare, currency: GachaCurrency.chip)!.length, 1);
      expect(s.mine(10, kind: rare, currency: GachaCurrency.chip)!.length, 10);
      expect(s.chips, 0);
      expect(s.mine(1, kind: rare, currency: GachaCurrency.chip), isNull);
      expect(
        s.mineError(1, kind: rare, currency: GachaCurrency.chip),
        'メタルが足りません',
      );
      expect(s.inventory.length, 11);
    });

    test(
      'the rare gacha is open from the start and only gives R or higher',
      () {
        final s = emptyState(gold: 1000000, random: math.Random(3));
        expect(s.isGachaUnlocked(GachaKind.rare), isTrue);
        expect(s.mineError(1, kind: GachaKind.rare), isNull);
        for (var i = 0; i < 10; i++) {
          final got = s.mine(10, kind: GachaKind.rare)!;
          for (final t in got) {
            expect(rarityOf(t).index, greaterThanOrEqualTo(Rarity.r.index));
          }
        }
        expect(s.gold, 1000000 - 10 * 90000);
        expect(GachaKind.rare.effectiveRates.keys, isNot(contains(Rarity.c)));
      },
    );

    test('every 10-pull holds its guaranteed rarity', () {
      final s = emptyState(gold: 1 << 40, random: math.Random(4))
        ..bestFloor = 100
        ..reverseBestFloor = 1;
      for (final kind in GachaKind.values) {
        for (var i = 0; i < 200; i++) {
          final got = s.mine(10, kind: kind)!;
          expect(
            got.any((t) => rarityOf(t).index >= kind.tenGuarantee.index),
            isTrue,
          );
        }
      }
    });

    test('a boss drops metal only on a 1% roll', () {
      double roll = 0;
      final s = emptyState(random: _FixedRandom(() => roll));
      roll = 0.0099;
      expect(s.rollBossDrops(1, 100), 10 * bossMetalDrop);
      roll = 0.01;
      expect(s.rollBossDrops(1, 100), 0);
      expect(s.chips, 10 * bossMetalDrop);
    });
  });

  group('parts shop and fitting', () {
    PartSpec spec(String id) => shopParts.firstWhere((p) => p.id == id);

    test('prices go up with the value within each kind', () {
      for (final kind in PartKind.values) {
        final parts = shopParts.where((p) => p.kind == kind).toList()
          ..sort((a, b) => a.value.compareTo(b.value));
        for (var i = 1; i < parts.length; i++) {
          expect(
            parts[i].price,
            greaterThan(parts[i - 1].price),
            reason: '${parts[i].id} should cost more than ${parts[i - 1].id}',
          );
        }
      }
    });

    test('a CPU or power supply model is sold only once', () {
      final s = GameState(gold: 100000);
      expect(s.buyPart(spec('cpu_1_2')), isNull);
      expect(s.buyPart(spec('cpu_1_2')), contains('購入済み'));
      expect(s.buyPart(spec('psu_200')), isNull);
      expect(s.buyPart(spec('psu_200')), contains('購入済み'));
      // The starter CPU and power supply are already owned.
      expect(s.isPartSoldOut(cpu08), isTrue);
      expect(s.isPartSoldOut(psu100), isTrue);
      // RAM and SSD can still be bought many times.
      expect(s.buyPart(ram4), isNull);
      expect(s.buyPart(ram4), isNull);
      expect(s.rig.owned.where((p) => p.spec.id == 'cpu_1_2').length, 1);
    });

    test('initial build is CPU 0.8x + RAM 4GB + SSD 4 = 70W of 100W', () {
      final s = GameState();
      expect(s.powerUsed, 70);
      expect(s.powerLimit, 100);
      expect(s.hardware.cpuSpeed, 0.8);
      // The starter CPU is the first model.
      expect(s.rig.fitted(PartKind.cpu).single.spec.model, 'VORTEX Mrk-1');
      expect(s.hardware.ramGb, [4.0]);
      expect(s.hardware.ssdBlocks, 4);
    });

    test('a bought part goes to spares and does not change hardware', () {
      final s = GameState(gold: 10000);
      expect(s.buyPart(spec('cpu_1_2')), isNull);
      expect(s.gold, 10000 - spec('cpu_1_2').price);
      expect(s.rig.spare(PartKind.cpu).single.spec.id, 'cpu_1_2');
      expect(s.hardware.cpuSpeed, 0.8);
    });

    test('not enough gold is refused', () {
      final s = GameState(gold: 0);
      expect(s.buyPart(spec('cpu_1_2')), isNotNull);
      expect(s.rig.spare(PartKind.cpu), isEmpty);
    });

    test('swapping the CPU changes speed and power', () {
      final s = GameState(gold: 10000);
      s.buyPart(spec('cpu_1_2'));
      final old = s.rig.fitted(PartKind.cpu).single;
      final fast = s.rig.spare(PartKind.cpu).single;
      expect(s.fitPart(fast, replacing: old), isNull);
      expect(s.hardware.cpuSpeed, 1.2);
      expect(s.powerUsed, 90);
      expect(s.rig.spare(PartKind.cpu).single, old);
    });

    test('the CPU slot is full, so a second CPU needs a swap', () {
      final s = GameState(gold: 10000);
      s.buyPart(spec('cpu_1_2'));
      expect(s.fitPart(s.rig.spare(PartKind.cpu).single), contains('スロット'));
    });

    test(
      'the power budget blocks a fit until the power supply is upgraded',
      () {
        final s = GameState(gold: 100000);
        s.buyPart(spec('ram_6'));
        final ram = s.rig.spare(PartKind.ram).single;
        expect(s.upgradeBoard(), isNull); // a second RAM slot
        expect(s.fitPart(ram), contains('電力')); // 70 + 40 = 110W > 100W
        s.buyPart(spec('psu_140'));
        final psu = s.rig.spare(PartKind.psu).single;
        expect(
          s.fitPart(psu, replacing: s.rig.fitted(PartKind.psu).single),
          isNull,
        );
        expect(s.powerLimit, 140);
        expect(s.fitPart(ram), isNull);
        expect(s.hardware.ramGb, [4.0, 6.0]);
        expect(s.hardware.ramCount, 2);
      },
    );

    test('HARD upgrades add slots but no power', () {
      final s = GameState(gold: 100000);
      expect(s.upgradeBoard(), isNull);
      expect(s.rig.board.ramSlots, 3);
      expect(s.powerLimit, 100);
    });

    test('a smaller power supply cannot replace one the build needs', () {
      final s = GameState(gold: 100000);
      s.buyPart(spec('psu_140'));
      s.fitPart(
        s.rig.spare(PartKind.psu).single,
        replacing: s.rig.fitted(PartKind.psu).single,
      );
      s.upgradeBoard();
      s.buyPart(spec('ram_6'));
      expect(s.fitPart(s.rig.spare(PartKind.ram).single), isNull); // 110W
      final small = s.rig.spare(PartKind.psu).single;
      expect(
        s.fitPart(small, replacing: s.rig.fitted(PartKind.psu).single),
        contains('電力'),
      );
      expect(s.removePart(s.rig.fitted(PartKind.psu).single), isNotNull);
    });

    test('board upgrades stop at the max level', () {
      final s = GameState(gold: 1000000)..reverseBestFloor = 1;
      for (var i = 1; i < boardLevels.length; i++) {
        expect(s.upgradeBoard(), isNull);
      }
      expect(s.upgradeBoardError(), isNotNull);
    });

    test('removing RAM clears an oversized program; the last RAM stays', () {
      final s = GameState(gold: 10000);
      s.buyPart(spec('ram_2'));
      final extra = s.rig.spare(PartKind.ram).single;
      expect(s.fitPart(extra), isNull); // 80 + 20 = 100W
      expect(s.hardware.ramCount, 2);
      final file = s.files.first;
      expect(s.selectedProgram, file);
      final first = s.rig.fitted(PartKind.ram).first;
      expect(s.removePart(first), isNull);
      expect(s.selectedProgram, isNull);
      expect(s.hardware.ramGb, [2.0]);
      expect(s.removePart(extra), isNotNull);
    });

    test('a smaller RAM clears an oversized program', () {
      final s = GameState(gold: 10000);
      s.buyPart(spec('ram_2'));
      final old = s.rig.fitted(PartKind.ram).single;
      final small = s.rig.spare(PartKind.ram).single;
      expect(s.fitPart(small, replacing: old), isNull);
      expect(s.selectedProgram, isNull);
      expect(s.hardware.ramGb, [2.0]);
    });

    test('a bigger SSD raises the blocks per file', () {
      final s = GameState(gold: 10000);
      s.buyPart(spec('ssd_6'));
      final old = s.rig.fitted(PartKind.ssd).single;
      expect(
        s.fitPart(s.rig.spare(PartKind.ssd).single, replacing: old),
        isNull,
      );
      expect(s.hardware.ssdBlocks, 6);
    });

    test('fromHardware matches the given hardware', () {
      final s = emptyState(hardware: const Hardware(ramGb: [4.0, 2.0]));
      expect(s.hardware.ramGb, [4.0, 2.0]);
      expect(s.hardware.ramCount, 2);
    });
  });
}

class _FixedRandom implements math.Random {
  _FixedRandom(this.next);
  final double Function() next;
  @override
  double nextDouble() => next();
  @override
  int nextInt(int max) => (next() * max).floor();
  @override
  bool nextBool() => next() < 0.5;
}
