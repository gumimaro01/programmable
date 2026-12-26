// 裏 (the reverse side): opens after B1000, has its own records, far tougher
// enemies, better rewards and its own ending.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/balance.dart';
import 'package:programmable/battle/battle_engine.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/battle/hardware.dart';
import 'package:programmable/battle/program.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/main.dart';
import 'package:programmable/ui/battle_screen.dart';
import 'package:programmable/ui/opening_story.dart';
import 'package:programmable/ui/result_screen.dart';
import 'package:programmable/ui/story_player.dart';

/// The fullest legal rig (see floor_curve_test.dart).
const fullRig = Hardware(
  cpuSpeed: 3.5,
  ramGb: [24, 24, 24, 24, 24, 24],
  ssdBlocks: 48,
);

/// The same with the parts that come in after the first dive into 裏.
const newRig = Hardware(
  cpuSpeed: 3.5,
  ramGb: [64, 64, 64, 64, 64, 64],
  ssdBlocks: 78,
  gpuPower: 2,
);

BattleEngine engine(
  List<BlockType> blocks, {
  int level = 0,
  int startFloor = 1,
  Hardware hardware = fullRig,
}) => BattleEngine(
  hardware: hardware,
  files: [
    ProgramFile('t.prg', blocks, levels: List.filled(blocks.length, level)),
  ],
  startFloor: startFloor,
  tower: Tower.reverse,
);

void runAll(BattleEngine e) {
  while (e.state == BattleState.running) {
    e.tick(.25);
  }
}

GameState clearedState() => GameState(bestFloor: maxFloor, bestCleared: 1000);

void main() {
  group('rules', () {
    test('enemies have 10 times the HP of the front, then ever more', () {
      expect(engine([BlockType.jab]).enemyMaxHp, 600);
      for (final (f, times) in [(1, 10), (101, 25), (501, 977)]) {
        expect(
          enemyHpForFloor(f, Tower.reverse) / enemyHpForFloor(f),
          closeTo(times, .5),
        );
      }
      expect(enemyHpForFloor(1000, Tower.reverse), 27166542281);
    });

    test('mid-bosses use two skills, big bosses add Rollback', () {
      expect(bossSkillsFor(9, Tower.reverse), isEmpty);
      expect(bossSkillsFor(10, Tower.reverse), [
        DisruptSkill.freeze,
        DisruptSkill.clockDown,
      ]);
      expect(bossSkillsFor(30, Tower.reverse), [
        DisruptSkill.corrupt,
        DisruptSkill.freeze,
      ]);
      expect(
        bossSkillsFor(100, Tower.reverse),
        unorderedEquals(DisruptSkill.values),
      );
      expect(bossSkillsFor(100), isNot(contains(DisruptSkill.rollback)));
    });

    /// Seconds 11 of a big boss is its second skill, Rollback.
    ProgramRunner afterRollback(List<BlockType> blocks) {
      final e = engine(
        blocks,
        startFloor: 100,
        hardware: const Hardware(
          cpuSpeed: 1,
          ramGb: [24, 24, 24, 24],
          ssdBlocks: 48,
        ),
      );
      e.tick(10.9);
      expect(e.runners.single.pendingPower, greaterThan(0));
      e.tick(.15);
      expect(e.skillsUsed, 2);
      return e.runners.single;
    }

    test('Rollback wipes the saved-up support effects', () {
      final r = afterRollback([
        for (var i = 0; i < 30; i++) BlockType.powerUp,
        BlockType.jab,
      ]);
      expect(r.pendingPower, lessThanOrEqualTo(BlockType.powerUp.powerBonus));
    });

    test('a shield stops Rollback', () {
      final r = afterRollback([
        for (var i = 0; i < 3; i++) BlockType.firewall,
        for (var i = 0; i < 30; i++) BlockType.powerUp,
        BlockType.jab,
      ]);
      expect(r.pendingPower, greaterThan(BlockType.powerUp.powerBonus * 5));
    });
  });

  group('balance', () {
    /// Runs a program of (chip, fusion level, copies) to its end.
    BattleEngine play(
      List<(BlockType, int, int)> deck, {
      Hardware hardware = newRig,
      int startFloor = maxFloor,
    }) {
      final e = BattleEngine(
        hardware: hardware,
        files: [
          ProgramFile(
            't.prg',
            [for (final (t, _, n) in deck) ...List.filled(n, t)],
            levels: [for (final (_, l, n) in deck) ...List.filled(n, l)],
          ),
        ],
        startFloor: startFloor,
        tower: Tower.reverse,
      );
      runAll(e);
      return e;
    }

    double hpLeft(BattleEngine e) => e.enemyHp / e.enemyMaxHp;

    // The order that deals the most: time, combo and speed first, then the
    // plain MODs, コンボチャージ on what they built up, and one attack for it all.
    const start = [
      (BlockType.timeLeap, 10, 1),
      (BlockType.comboDrive, 10, 1),
      (BlockType.comboInject, 10, 2),
      (BlockType.fever, 10, 1),
    ];
    List<(BlockType, int, int)> strongest(BlockType attack, {int level = 10}) =>
        [
          (BlockType.firewall, 10, 1),
          ...start,
          (BlockType.parallelWorld, 0, 30),
          (BlockType.spacetimePress, 0, 3),
          (BlockType.comboCharge, 10, 38),
          (attack, level, 1),
        ];

    test('piling up boosters, good for B1000, is not enough any more', () {
      for (final (level, floor) in [(5, 200), (10, 300)]) {
        final e = play(
          [(BlockType.booster, level, 32), (BlockType.grandFinale, level, 1)],
          hardware: fullRig,
          startFloor: 1,
        );
        expect(e.state, BattleState.timeOver);
        expect(e.floor, floor, reason: '+$level');
      }
    });

    test('with chips up to XR, 裏B1000 stays out of reach', () {
      final e = play([
        (BlockType.fortress, 10, 1),
        ...start,
        (BlockType.parallelWorld, 0, 33),
        (BlockType.limitBreak, 10, 38),
        (BlockType.grandFinale, 10, 1),
      ]);
      expect(e.state, BattleState.timeOver);
      expect(hpLeft(e), inInclusiveRange(.15, .45));
    });

    test('the strongest ZR decks clear it just before the time is up', () {
      for (final attack in [
        BlockType.singularity,
        BlockType.stormEmperor,
        BlockType.hadesGate,
      ]) {
        final e = play(strongest(attack));
        expect(e.state, BattleState.cleared, reason: attack.label);
        expect(e.timeLeft, inInclusiveRange(3, 13), reason: attack.label);
      }
      // Not with the attack at +5.
      final e = play(strongest(BlockType.singularity, level: 5));
      expect(e.state, BattleState.timeOver);
    });

    test('a UR makes it easier, but no walk in the park', () {
      final e = play(strongest(BlockType.genesisEngine));
      expect(e.state, BattleState.cleared);
      expect(e.totalTime, greaterThan(30));
    });
  });

  group('progress', () {
    test('opens once B1000 is cleared', () {
      final s = GameState(bestFloor: maxFloor, bestCleared: 999);
      expect(s.reverseUnlocked, isFalse);
      expect(s.setTower(Tower.reverse), isFalse);
      expect(s.tower, Tower.front);
      s.recordRun(1000, startFloor: 990, floorsCleared: 1000);
      expect(s.reverseUnlocked, isTrue);
      expect(s.setTower(Tower.reverse), isTrue);
      expect(s.tower, Tower.reverse);
    });

    test('keeps its own records and start floors', () {
      final s = clearedState()..setStartFloor(500);
      s.setTower(Tower.reverse);
      expect(s.startFloorOptions, [1]);
      expect(s.startFloor, 1);
      s.recordRun(35, tower: Tower.reverse);
      expect(s.reverseBestFloor, 35);
      expect(s.reverseBestCleared, 34);
      expect(s.bestFloor, maxFloor);
      expect(s.setStartFloor(30), isTrue);
      s.setTower(Tower.front);
      expect(s.startFloor, 500);
      s.setTower(Tower.reverse);
      expect(s.startFloor, 30);
    });

    test('is saved, and older saves start it untouched', () {
      final s = clearedState()
        ..recordRun(35, tower: Tower.reverse)
        ..setTower(Tower.reverse)
        ..setStartFloor(20)
        ..markReverseEndingSeen();
      final l = GameState()..restore(s.toJson());
      expect(l.tower, Tower.reverse);
      expect(l.startFloor, 20);
      expect(l.reverseBestFloor, 35);
      expect(l.reverseBestCleared, 34);
      expect(l.reverseEndingSeen, isTrue);

      final old = clearedState().toJson()
        ..remove('reverse')
        ..remove('tower');
      l.restore(old);
      expect(l.tower, Tower.front);
      expect(l.reverseUnlocked, isTrue);
      expect(l.reverseBestFloor, 0);
      expect(l.reverseEndingSeen, isFalse);
    });

    test('pays more gold, chips and metal, and only R or better', () {
      expect(goldForRun(1, 99, Tower.reverse), goldForRun(1, 99) * 3);
      expect(goldForFloor(550, Tower.reverse), goldForFloor(550) * 13);
      expect(goldForFloor(1000, Tower.reverse), goldForFloor(1000) * 23);
      for (final rank in EnemyRank.values) {
        expect(
          chipDropChanceFor(rank, Tower.reverse),
          greaterThan(chipDropChanceFor(rank) * 3),
        );
      }
      final front = GameState(random: math.Random(1));
      final back = GameState(random: math.Random(1));
      final few = <BlockType>[], many = <BlockType>[];
      var metalFront = 0, metalBack = 0;
      for (var i = 0; i < 20; i++) {
        few.addAll(front.rollChipDrops(1, 1000));
        many.addAll(back.rollChipDrops(1, 1000, Tower.reverse));
        metalFront += front.rollBossDrops(1, 1000);
        metalBack += back.rollBossDrops(1, 1000, Tower.reverse);
      }
      expect(many.length, greaterThan(few.length * 3));
      expect(metalBack, greaterThan(metalFront * 2));
      expect(
        many.every((t) => t.rarity.index >= Rarity.r.index && !t.secret),
        isTrue,
      );
    });
  });

  group('screens', () {
    void phone(WidgetTester tester) {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
    }

    testWidgets('Home switches sides only after B1000', (tester) async {
      phone(tester);
      await tester.pumpWidget(ProgrammableApp(state: GameState()));
      expect(find.byKey(const Key('towerPicker')), findsNothing);

      await tester.pumpWidget(const SizedBox());
      final s = clearedState()..needsTutorial = false;
      await tester.pumpWidget(ProgrammableApp(state: s));
      expect(find.text('ダイブ開始（B1から）'), findsOneWidget);
      await tester.tap(find.byKey(const Key('tower-reverse')));
      await tester.pumpAndSettle();
      expect(s.tower, Tower.reverse);
      expect(find.text('ダイブ開始（裏B1から）'), findsOneWidget);
    });

    Future<GameState> clear(
      WidgetTester tester,
      Tower tower,
      GameState state,
    ) async {
      phone(tester);
      await tester.pumpWidget(
        GameScope(
          state: state,
          child: MaterialApp(
            home: BattleScreen(
              hardware: const Hardware(
                cpuSpeed: 1000000,
                ramGb: [24],
                ssdBlocks: 10,
                gpuPower: 1000000,
              ),
              files: const [
                ProgramFile('t.prg', [BlockType.gigaBreak]),
              ],
              startFloor: maxFloor,
              tower: tower,
              onRunEnd: state.recordRun,
            ),
          ),
        ),
      );
      for (
        var i = 0;
        i < 600 && find.byType(StoryScreen).evaluate().isEmpty;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      return state;
    }

    testWidgets('clearing 裏B1000 plays its own ending, then the result', (
      tester,
    ) async {
      final s = clearedState()..markEndingSeen();
      await clear(tester, Tower.reverse, s);
      expect(
        tester.widget<StoryScreen>(find.byType(StoryScreen)).pages,
        same(reverseEndingPages),
      );
      expect(s.reverseEndingSeen, isTrue);
      expect(s.reverseBestCleared, maxFloor);
      await tester.tap(find.byKey(const Key('reverse-ending-skip')));
      await tester.pumpAndSettle();
      expect(find.byType(ResultScreen), findsOneWidget);
      expect(find.text('裏B1000'), findsOneWidget);
      // It was the first dive into 裏 too, so the new stock is in as well.
      expect(find.byKey(const Key('unlock-reverse')), findsNothing);
      expect(find.byKey(const Key('unlock-newStock')), findsOneWidget);
      await tester.tap(find.byKey(const Key('unlock-ok')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('unlock-endless')), findsOneWidget);
      expect(s.endlessUnlocked, isTrue);
    });

    testWidgets('the first B1000 clear says that 裏 is open', (tester) async {
      await clear(tester, Tower.front, GameState());
      await tester.tap(find.byKey(const Key('ending-skip')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('unlock-reverse')), findsOneWidget);
    });

    testWidgets('every panel of the reverse ending draws', (tester) async {
      var done = 0;
      await tester.pumpWidget(
        MaterialApp(home: StoryScreen.reverseEnding(onDone: (_) => done++)),
      );
      for (var page = 0; page < reverseEndingPages.length; page++) {
        for (var i = 0; i < reverseEndingPages[page].length; i++) {
          expect(
            find.byKey(Key('reverse-ending-panel-$page-$i')),
            findsOneWidget,
          );
          await tester.pump(const Duration(milliseconds: 700));
          await tester.tap(find.byKey(const Key('reverse-ending-screen')));
          await tester.pump(const Duration(milliseconds: 700));
          expect(tester.takeException(), isNull);
        }
      }
      expect(done, 1);
    });
  });
}
