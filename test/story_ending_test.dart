import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/balance.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/battle/hardware.dart';
import 'package:programmable/battle/program.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/main.dart';
import 'package:programmable/ui/battle_screen.dart';
import 'package:programmable/ui/arena_scenery.dart';
import 'package:programmable/ui/duel.dart';
import 'package:programmable/ui/finale.dart';
import 'package:programmable/ui/opening_story.dart';
import 'package:programmable/ui/result_screen.dart';
import 'package:programmable/ui/story_player.dart';

void main() {
  group('opening story', () {
    testWidgets('plays on the first start only', (tester) async {
      final state = GameState();
      expect(state.storySeen, isFalse);
      await tester.pumpWidget(ProgrammableApp(state: state, opening: true));
      await tester.tap(find.byKey(const Key('opening')));
      await tester.pump();
      expect(find.byKey(const Key('story-panel-0-0')), findsOneWidget);
      await tester.tap(find.byKey(const Key('opening-skip')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(state.storySeen, isTrue);

      // The next start: a tap on the title goes straight home.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(ProgrammableApp(state: state, opening: true));
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('TAP TO START'), findsOneWidget);
      await tester.tap(find.byKey(const Key('opening')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byKey(const Key('story-panel-0-0')), findsNothing);
      expect(find.text('ダイブ開始（B1から）'), findsOneWidget);
    });

    test('saves keep the flags; older saves count the opening as seen', () {
      final state = GameState()
        ..storySeen = true
        ..endingSeen = true;
      final copy = GameState()..restore(state.toJson());
      expect(copy.storySeen, isTrue);
      expect(copy.endingSeen, isTrue);
      final old = GameState().toJson()
        ..remove('storySeen')
        ..remove('endingSeen');
      final restored = GameState()..restore(old);
      expect(restored.storySeen, isTrue);
      expect(restored.endingSeen, isFalse);
      expect(GameState().storySeen, isFalse);
    });

    test('a new game starts with 20000 G', () {
      expect(GameState().gold, 20000);
    });
  });

  group('ending story', () {
    testWidgets('every panel draws and the last tap finishes', (tester) async {
      var done = 0;
      await tester.pumpWidget(
        MaterialApp(home: StoryScreen.ending(onDone: (_) => done++)),
      );
      for (var page = 0; page < endingPages.length; page++) {
        for (var i = 0; i < endingPages[page].length; i++) {
          expect(
            find.byKey(Key('ending-panel-$page-$i')),
            findsOneWidget,
            reason: '$page-$i',
          );
          await tester.tap(find.byKey(const Key('ending-screen')));
          await tester.pump(const Duration(milliseconds: 700));
          expect(tester.takeException(), isNull);
        }
      }
      expect(done, 1);
    });

    testWidgets('clearing B1000 plays the ending once, then the result', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      final state = GameState();
      await tester.pumpWidget(
        GameScope(
          state: state,
          child: MaterialApp(
            home: BattleScreen(
              hardware: const Hardware(
                cpuSpeed: 100000,
                ramGb: [24],
                ssdBlocks: 10,
              ),
              files: const [
                ProgramFile('t.prg', [BlockType.gigaBreak]),
              ],
              startFloor: maxFloor,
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
      expect(find.byType(StoryScreen), findsOneWidget);
      expect(state.endingSeen, isTrue);
      await tester.tap(find.byKey(const Key('ending-skip')));
      await tester.pumpAndSettle();
      expect(find.byType(ResultScreen), findsOneWidget);
      expect(find.text('全階層踏破'), findsOneWidget);
    });

    testWidgets('B1000 boss fades, the ship takes the core, then white', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      final state = GameState();
      await tester.pumpWidget(
        GameScope(
          state: state,
          child: MaterialApp(
            home: BattleScreen(
              hardware: const Hardware(
                cpuSpeed: 100000,
                ramGb: [24],
                ssdBlocks: 10,
              ),
              files: const [
                ProgramFile('t.prg', [BlockType.gigaBreak]),
              ],
              startFloor: maxFloor,
              onRunEnd: state.recordRun,
            ),
          ),
        ),
      );
      Duel duel() => tester.widget<Duel>(find.byType(Duel));
      for (var i = 0; i < 600 && duel().finale == null; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      // Beaten: the boss fades out slowly instead of the ending at once.
      expect(duel().finale, isNotNull);
      expect(duel().dissolve, lessThan(.1));
      await tester.pump(const Duration(seconds: 2));
      expect(duel().dissolve, inInclusiveRange(.3, .7));
      expect(find.byType(StoryScreen), findsNothing);
      expect(find.byKey(const Key('core-recovered')), findsNothing);
      // The ship flies to the core and draws it in.
      while (duel().finale! < finaleRecoverStart + finaleRecoverSeconds * .8) {
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);
      }
      expect(duel().dissolve, 1);
      expect(find.byKey(const Key('core-recovered')), findsOneWidget);
      expect(find.byKey(const Key('finale-whiteout')), findsNothing);
      // Then the screen whites out into the ending.
      while (duel().finale! < finaleWhiteStart + finaleWhiteSeconds) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byKey(const Key('finale-whiteout')), findsOneWidget);
      expect(find.byType(StoryScreen), findsNothing);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 2));
      expect(find.byType(StoryScreen), findsOneWidget);
      expect(state.endingSeen, isTrue);
    });
  });

  group('arena', () {
    test('the background changes every 100 floors', () {
      expect(arenaDepthFor(1), same(arenaDepthFor(100)));
      expect(arenaDepthFor(101), isNot(same(arenaDepthFor(100))));
      expect(arenaDepthFor(1000), same(arenaDepths.last));
      expect(arenaDepthFor(901), same(arenaDepths.last));
      expect(arenaDepths.length, maxFloor ~/ 100);
      expect(arenaDepths.map((d) => d.name).toSet().length, arenaDepths.length);
    });

    test('each sector has a distinct network structure and colour', () {
      expect(
        arenaDepths.map((d) => d.scene).toSet().length,
        arenaDepths.length,
      );
      expect(arenaDepths.first.scene, ArenaScene.gateway);
      expect(arenaDepths.last.scene, ArenaScene.core);
      expect(arenaDepths.map((d) => d.light).toSet(), hasLength(10));
      for (var i = 1; i < 10; i++) {
        expect(arenaDepthFor(i * 100), same(arenaDepths[i - 1]));
        expect(arenaDepthFor(i * 100 + 1), same(arenaDepths[i]));
      }
    });

    testWidgets('after a win the ship moves on before the next floor', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: BattleScreen(
            hardware: const Hardware(cpuSpeed: 40, ramGb: [24], ssdBlocks: 10),
            files: const [
              ProgramFile('t.prg', [BlockType.jab]),
            ],
            startFloor: 1,
          ),
        ),
      );
      Duel duel() => tester.widget<Duel>(find.byType(Duel));
      for (var i = 0; i < 300 && duel().travel == null; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      // Moving on: B1 stays in the label, no flash yet.
      expect(duel().travel, isNotNull);
      expect(find.text('FLOOR B1 / B1000'), findsOneWidget);
      expect(find.byKey(const Key('floor-flash')), findsNothing);
      await tester.pump(
        Duration(milliseconds: (travelSeconds * 1000).round() + 100),
      );
      expect(duel().travel, isNull);
      expect(find.text('FLOOR B2 / B1000'), findsOneWidget);
      expect(find.byKey(const Key('floor-flash')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
