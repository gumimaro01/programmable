import 'dart:convert';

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

GameState roundTrip(GameState s) => GameState()
  ..restore(
    (jsonDecode(jsonEncode(s.toJson())) as Map).cast<String, Object?>(),
  );

void main() {
  group('start floor options', () {
    test('only 1F until the player goes past 10F', () {
      expect(startFloorOptionsFor(0), [1]);
      expect(startFloorOptionsFor(9), [1]);
      expect(startFloorOptionsFor(10), [1]);
    });

    test('every 10F the player has gone past unlocks', () {
      expect(startFloorOptionsFor(11), [1, 10]);
      expect(startFloorOptionsFor(20), [1, 10]);
      expect(startFloorOptionsFor(21), [1, 10, 20]);
      expect(startFloorOptionsFor(37), [1, 10, 20, 30]);
    });

    test('never offers a floor past the last floor', () {
      final options = startFloorOptionsFor(maxFloor);
      expect(options.last, maxFloor - startFloorStep);
      expect(options.length, maxFloor ~/ startFloorStep);
    });
  });

  group('game state', () {
    test('defaults to 1F and refuses locked floors', () {
      final s = GameState();
      expect(s.startFloor, 1);
      expect(s.setStartFloor(10), isFalse);
      expect(s.startFloor, 1);
    });

    test('a run past 10F unlocks 10F', () {
      final s = GameState();
      s.recordRun(15);
      expect(s.startFloorOptions, [1, 10]);
      expect(s.setStartFloor(10), isTrue);
      expect(s.startFloor, 10);
    });

    test('the chosen start floor is saved and loaded', () {
      final s = GameState()..recordRun(25);
      s.setStartFloor(20);
      expect(roundTrip(s).startFloor, 20);
    });

    test('older saves without a start floor load as 1F', () {
      final json = GameState().toJson()
        ..['bestFloor'] = 30
        ..remove('startFloor');
      final s = GameState()..restore(json);
      expect(s.startFloor, 1);
      expect(s.startFloorOptions, [1, 10, 20]);
    });

    test('a saved start floor that is not unlocked falls back to 1F', () {
      final json = GameState().toJson()
        ..['bestFloor'] = 12
        ..['startFloor'] = 50;
      expect((GameState()..restore(json)).startFloor, 1);
    });

    test('reset goes back to 1F', () {
      final s = GameState()..recordRun(40);
      s.setStartFloor(30);
      s.reset();
      expect(s.startFloor, 1);
    });
  });

  group('battle engine', () {
    BattleEngine engine(int startFloor) => BattleEngine(
      hardware: Hardware(),
      files: [
        ProgramFile('t.prg', [BlockType.normalAttack]),
      ],
      startFloor: startFloor,
    );

    test('starts on the chosen floor with that floor\'s enemy', () {
      final e = engine(20);
      expect(e.floor, 20);
      expect(e.enemyMaxHp, enemyHpForFloor(20));
      expect(e.rank, rankForFloor(20));
    });

    test('starts on 1F by default', () {
      final e = BattleEngine(
        hardware: Hardware(),
        files: [
          ProgramFile('t.prg', [BlockType.normalAttack]),
        ],
      );
      expect(e.floor, 1);
    });

    test('rejects floors outside the tower', () {
      expect(() => engine(0), throwsArgumentError);
      expect(() => engine(maxFloor + 1), throwsArgumentError);
    });
  });

  group('home screen', () {
    testWidgets('picking 10F starts the dive from 10F', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      final state = GameState()..recordRun(15);
      await tester.pumpWidget(ProgrammableApp(state: state));
      expect(find.text('ダイブ開始（B1から）'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'B10'));
      await tester.pump();
      expect(state.startFloor, 10);
      await tester.tap(find.text('ダイブ開始（B10から）'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      final battle = tester.widget<BattleScreen>(find.byType(BattleScreen));
      expect(battle.startFloor, 10);
      expect(find.textContaining('FLOOR B10 /'), findsOneWidget);
    });

    testWidgets('a new game only offers 1F', (tester) async {
      await tester.pumpWidget(ProgrammableApp(state: GameState()));
      expect(find.byType(ChoiceChip), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'B1'), findsOneWidget);
    });
  });
}
