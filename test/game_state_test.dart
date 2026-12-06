import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/battle/hardware.dart';
import 'package:programmable/game/catalog.dart';
import 'package:programmable/game/code_view.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/game/shop.dart';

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
    test('main.prg fits the initial hardware and runs on RAM 1', () {
      final s = GameState();
      expect(s.files.single.name, 'main.prg');
      expect(s.ramAssignment.first, s.files.single);
      expect(s.runFiles.single.blocks, [
        BlockType.normalAttack,
        BlockType.normalAttack,
        BlockType.heavyAttack,
      ]);
    });
  });

  group('program files', () {
    test('a block copy can only be in one file', () {
      final s = emptyState(inventory: [BlockType.heavyAttack]);
      final a = s.createFile();
      final b = s.createFile();
      expect(s.addBlock(a, BlockType.heavyAttack), isNull);
      expect(s.addBlock(b, BlockType.heavyAttack), isNotNull);
      expect(b.blockIds, isEmpty);
      expect(s.freeCount(BlockType.heavyAttack), 0);
      expect(s.fileUsing(a.blockIds.single), a);
    });

    test('duplicates can go into different files', () {
      final s = emptyState(
        inventory: [BlockType.normalAttack, BlockType.normalAttack],
      );
      final a = s.createFile();
      final b = s.createFile();
      expect(s.addBlock(a, BlockType.normalAttack), isNull);
      expect(s.addBlock(b, BlockType.normalAttack), isNull);
      expect(a.blockIds.single, isNot(b.blockIds.single));
    });

    test('removing a block frees it again', () {
      final s = emptyState(inventory: [BlockType.loop]);
      final a = s.createFile();
      s.addBlock(a, BlockType.loop);
      s.removeBlockAt(a, 0);
      expect(s.freeCount(BlockType.loop), 1);
    });

    test('SSD slot count caps blocks per file', () {
      final s = emptyState(
        inventory: List.filled(5, BlockType.normalAttack),
        hardware: const Hardware(ramGb: [8.0], ssdSlots: 4),
      );
      final f = s.createFile();
      for (var i = 0; i < 4; i++) {
        expect(s.addBlock(f, BlockType.normalAttack), isNull);
      }
      expect(s.addBlock(f, BlockType.normalAttack), contains('SSD'));
      expect(f.blockIds.length, 4);
    });

    test('RAM GB caps total block cost per file', () {
      final s = emptyState(
        inventory: [BlockType.heavyAttack, BlockType.boost, BlockType.loop],
      );
      final f = s.createFile();
      expect(s.addBlock(f, BlockType.heavyAttack), isNull);
      expect(s.addBlock(f, BlockType.boost), isNull);
      expect(s.addBlock(f, BlockType.loop), contains('RAM'));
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

    test('deleting a file frees its blocks and its RAM slot', () {
      final s = emptyState(inventory: [BlockType.normalAttack]);
      final f = s.createFile();
      s.addBlock(f, BlockType.normalAttack);
      s.assignRam(0, f);
      s.deleteFile(f);
      expect(s.ramAssignment.first, isNull);
      expect(s.freeCount(BlockType.normalAttack), 1);
    });
  });

  group('RAM assignment', () {
    test('a file moves to the new RAM slot instead of running twice', () {
      final s = emptyState(
        inventory: [BlockType.normalAttack],
        hardware: const Hardware(ramGb: [4.0, 4.0]),
      );
      final f = s.createFile();
      s.addBlock(f, BlockType.normalAttack);
      s.assignRam(0, f);
      s.assignRam(1, f);
      expect(s.ramAssignment, [null, f]);
    });

    test('a file too big for the RAM stick is refused', () {
      final s = emptyState(
        inventory: [BlockType.heavyAttack, BlockType.boost],
        hardware: const Hardware(ramGb: [4.0, 2.0]),
      );
      final f = s.createFile();
      s.addBlock(f, BlockType.heavyAttack);
      s.addBlock(f, BlockType.boost);
      expect(s.assignRam(1, f), isNotNull);
      expect(s.ramAssignment[1], isNull);
    });

    test('runHardware lines up RAM sticks with runFiles', () {
      final s = emptyState(
        inventory: [BlockType.normalAttack],
        hardware: const Hardware(ramGb: [4.0, 2.0]),
      );
      final f = s.createFile();
      s.addBlock(f, BlockType.normalAttack);
      s.assignRam(1, f);
      expect(s.runFiles.length, 1);
      expect(s.runHardware.ramGb, [2.0]);
    });

    test('recordRun adds gold and keeps the best floor', () {
      final s = emptyState();
      expect(s.recordRun(12), goldForFloor(12));
      s.recordRun(5);
      expect(s.gold, goldForFloor(12) + goldForFloor(5));
      expect(s.bestFloor, 12);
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
        gold: gachaSinglePrice + gachaTenPrice,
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
  });

  group('parts shop', () {
    ShopItem item(String id) => shopItems.firstWhere((i) => i.id == id);

    test('buying applies the upgrade and spends gold and hard cost', () {
      final s = emptyState(gold: 10000);
      expect(s.buy(item('ssd_6')), isNull);
      expect(s.hardware.ssdSlots, 6);
      expect(s.hardCost, initialHardCost + 1);
      expect(s.gold, 10000 - item('ssd_6').price);
      expect(s.buy(item('ssd_6')), '購入済み');
    });

    test('RAM upgrade adds a RAM slot', () {
      final s = emptyState(gold: 10000);
      s.buy(item('ram_2gb'));
      expect(s.hardware.ramCount, 2);
      expect(s.ramAssignment.length, 2);
    });

    test('the hard cost limit blocks purchases until HARD is upgraded', () {
      final s = emptyState(gold: 100000);
      s.buy(item('ram_2gb')); // 8 + 2 = 10 / 10
      expect(s.buyError(item('cpu_1_2')), isNotNull);
      expect(s.buy(item('hard_lv2')), isNull);
      expect(s.buy(item('cpu_1_2')), isNull);
      expect(s.hardware.cpuSpeed, 1.2);
    });

    test('not enough gold is refused', () {
      final s = emptyState(gold: 0);
      expect(s.buy(item('cpu_1_2')), isNotNull);
      expect(s.hardware.cpuSpeed, 1.0);
    });
  });

  test('code view lists one statement per block inside a loop', () {
    final lines = programSource('a.prg', [
      BlockType.boost,
      BlockType.heavyAttack,
    ]);
    expect(lines.first, '// a.prg');
    expect(lines, contains('    boost.next();'));
    expect(lines, contains('    heavy(40);'));
    expect(lines.where((l) => l.contains('while')).length, 1);
  });
}
