// 無限: opens after 裏B1000, has no last floor, lets chips go past +10, and
// keeps its numbers short enough to read.
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/balance.dart';
import 'package:programmable/battle/battle_engine.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/battle/dps.dart';
import 'package:programmable/battle/hardware.dart';
import 'package:programmable/battle/program.dart';
import 'package:programmable/game/catalog.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/l10n/numbers.dart';
import 'package:programmable/main.dart';
import 'package:programmable/ui/battle_screen.dart';
import 'package:programmable/ui/chip_card.dart';

const hw = Hardware(cpuSpeed: 1, ramGb: [500], ssdBlocks: 100);

BattleEngine engine(List<BlockType> blocks, {int level = 0, int floor = 1}) =>
    BattleEngine(
      hardware: hw,
      files: [
        ProgramFile('t', blocks, levels: List.filled(blocks.length, level)),
      ],
      startFloor: floor,
      tower: Tower.endless,
    );

/// Everything up to 裏B1000 cleared.
GameState unlocked({List<BlockType> inventory = const []}) => GameState(
  files: [],
  inventory: inventory,
  bestFloor: maxFloor,
  bestCleared: maxFloor,
  random: math.Random(5),
)..recordRun(maxFloor, floorsCleared: maxFloor, tower: Tower.reverse);

void main() {
  group('floors', () {
    test('there is no last one', () {
      final e = engine([BlockType.jab], floor: maxFloor)..enemyHp = 1;
      e.tick(.5);
      expect(e.state, BattleState.running);
      expect(e.floor, maxFloor + 1);
      expect(Tower.endless.lastFloor, isNull);
      expect(Tower.endless.isLast(maxFloor), isFalse);
      expect(Tower.reverse.isLast(maxFloor), isTrue);
      expect(floorLabel(12345, Tower.endless), '無限B12345');
    });

    test('enemies double every 100 floors and stop at the largest number', () {
      expect(enemyHpForFloor(1, Tower.endless), 100000000);
      expect(enemyHpForFloor(101, Tower.endless), 200000000);
      expect(enemyHpForFloor(1001, Tower.endless), 102400000000);
      var before = 0;
      for (var f = 1; f < 100000; f += 97) {
        final hp = enemyHpForFloor(f, Tower.endless);
        expect(hp, lessThanOrEqualTo(maxAmount));
        if (rankForFloor(f) != EnemyRank.normal) continue;
        expect(hp, greaterThanOrEqualTo(before));
        before = hp;
      }
      expect(before, maxAmount);
      expect(addAmounts(maxAmount, 5), maxAmount);
      expect(toAmount(double.infinity), maxAmount);
    });

    test('scenes come round again every 1000 floors', () {
      for (final (floor, scene) in [
        (1, 1),
        (1000, 1000),
        (1001, 1),
        (2345, 345),
      ]) {
        expect(Tower.endless.sceneFloor(floor), scene);
      }
    });

    test('a deep best keeps the choice of start floors short', () {
      final s = unlocked()
        ..setTower(Tower.endless)
        ..recordRun(50001, tower: Tower.endless);
      expect(s.startFloorOptions.length, greaterThan(4000));
      expect(s.setStartFloor(120), isTrue);
      final choices = s.startFloorChoices;
      expect(choices, containsAll([1, 100, 120, 200, 49990, 50000]));
      expect(choices, isNot(contains(130)));
      expect(choices.length, lessThan(600));
      expect(choices, orderedEquals([...choices]..sort()));
    });
  });

  group('progress', () {
    test('opens once 裏B1000 is cleared, and keeps its own records', () {
      final s = GameState(bestFloor: maxFloor, bestCleared: maxFloor);
      s.recordRun(999, tower: Tower.reverse);
      expect(s.endlessUnlocked, isFalse);
      expect(s.openTowers, [Tower.front, Tower.reverse]);
      expect(s.setTower(Tower.endless), isFalse);
      s.recordRun(maxFloor, floorsCleared: maxFloor, tower: Tower.reverse);
      expect(s.endlessUnlocked, isTrue);
      expect(s.openTowers, Tower.values);
      expect(s.setTower(Tower.endless), isTrue);
      s.recordRun(1234, tower: Tower.endless);
      expect(s.endlessBestFloor, 1234);
      expect(s.endlessBestCleared, 1233);
      expect(s.reverseBestFloor, maxFloor);
      expect(s.setStartFloor(1230), isTrue);

      final json = (jsonDecode(jsonEncode(s.toJson())) as Map)
          .cast<String, Object?>();
      final l = GameState()..restore(json);
      expect(l.tower, Tower.endless);
      expect(l.endlessBestFloor, 1234);
      expect(l.endlessBestCleared, 1233);
      expect(l.startFloor, 1230);
      // A save from before it was there.
      l.restore(json..remove('endless'));
      expect(l.endlessUnlocked, isTrue);
      expect(l.endlessBestFloor, 0);
    });

    test('pays on from where 裏 ends', () {
      expect(goldForFloor(1, Tower.endless), goldForFloor(1) * 23);
      expect(
        goldForFloor(1000, Tower.endless),
        greaterThan(goldForFloor(1000, Tower.reverse)),
      );
      for (final rank in EnemyRank.values) {
        expect(
          chipDropChanceFor(rank, Tower.endless),
          greaterThanOrEqualTo(chipDropChanceFor(rank, Tower.reverse)),
        );
      }
    });
  });

  group('fusion past +10', () {
    test('needs 無限, and only power goes on growing', () {
      final cards = [
        for (var i = 0; i < 14; i++) ...[BlockType.jab, BlockType.fullThrottle],
      ];
      final before = GameState(files: [], inventory: cards);
      expect(before.levelCapOf(BlockType.jab), maxBlockLevel);
      final s = unlocked(inventory: cards);
      expect(s.levelCapOf(BlockType.jab), 100000000);
      expect(s.fuseCard(BlockType.jab, 0, count: 13), isNull);
      expect(s.bestLevel(BlockType.jab), 13);
      // 10 x (1 + 13 x .25).
      expect(BlockType.jab.powerAt(13), 43);

      // A chip with nothing left to gain stays at +10.
      for (final b in BlockType.values) {
        expect(
          s.levelCapOf(b),
          b.growsPastMax ? endlessBlockLevel : maxBlockLevel,
        );
        if (b.isAction) expect(b.growsPastMax, isTrue, reason: b.label);
      }
      expect(BlockType.booster.growsPastMax, isTrue);
      expect(BlockType.firewall.growsPastMax, isFalse);
      expect(BlockType.warmUp.growsPastMax, isFalse);
    });

    test('speed, time, shields and the combo stop at +10', () {
      for (final b in BlockType.values) {
        expect(b.speedBonusAt(9999), b.speedBonusAt(maxBlockLevel));
        // These add power: コンボチャージ and what attacks get on their own.
        if (b.isAction || b.effect == BlockEffect.comboCharge) continue;
        expect(b.perUnitAt(9999), b.perUnitAt(maxBlockLevel), reason: b.label);
        expect(b.capAt(9999), b.capAt(maxBlockLevel), reason: b.label);
      }
    });

    test('the highest level of all still fits every number', () {
      final e = engine([
        for (var i = 0; i < 40; i++) BlockType.limitBreak,
        BlockType.omegaCode,
      ], level: endlessBlockLevel);
      final hits = e.tick(30).where((x) => x.damage > 0);
      expect(hits, isNotEmpty);
      for (final x in hits) {
        expect(x.damage, inInclusiveRange(1, maxAmount));
      }
      final dps = estimateDps(e.runners.single.file);
      expect(dps.isFinite, isTrue);
      expect(dps, greaterThan(1e15));
    });
  });

  group('numbers', () {
    test('large amounts are cut short', () {
      expect(shortNumber(9999), '9,999');
      expect(shortNumber(14374200), '1,437万');
      expect(shortNumber(27166542281), '271億');
      expect(shortNumber(maxAmount), '900京');
      expect(withCommas(100000000), '100,000,000');
    });

    test('a long +N ends in ...', () {
      expect(shortLevel(0), '+0');
      expect(shortLevel(9999), '+9999');
      expect(shortLevel(12345), '+1234...');
      expect(shortLevel(endlessBlockLevel), '+1000...');
      expect(blockName(BlockType.jab, 1234567, short: true), 'ジャブ +1234...');
      expect(blockName(BlockType.jab, 1234567), 'ジャブ +1,234,567');
    });
  });

  group('screens', () {
    void phone(WidgetTester tester) {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
    }

    testWidgets('Home offers 無限 beside 表 and 裏', (tester) async {
      phone(tester);
      final s = unlocked(inventory: [BlockType.jab])..needsTutorial = false;
      s.addBlock(s.createFile(), BlockType.jab);
      await tester.pumpWidget(ProgrammableApp(state: s));
      await tester.tap(find.byKey(const Key('tower-endless')));
      await tester.pumpAndSettle();
      expect(s.tower, Tower.endless);
      expect(find.text('ダイブ開始（無限B1から）'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the battle goes on past floor 1000', (tester) async {
      phone(tester);
      await tester.pumpWidget(
        const MaterialApp(
          home: BattleScreen(
            hardware: Hardware(
              cpuSpeed: 3.5,
              ramGb: [100],
              ssdBlocks: 10,
              gpuPower: 1e12,
            ),
            files: [
              ProgramFile('t', [BlockType.jab]),
            ],
            startFloor: 1000,
            tower: Tower.endless,
          ),
        ),
      );
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(BattleScreen), findsOneWidget);
      expect(find.textContaining('無限B10'), findsWidgets);
      expect(find.textContaining('/ 無限'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a chip card has room for any level', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Center(
            child: SizedBox(
              width: 68,
              height: 100,
              child: ChipCard(type: BlockType.jab, level: endlessBlockLevel),
            ),
          ),
        ),
      );
      expect(find.textContaining('+1000...'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
