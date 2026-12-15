import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/balance.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/battle/hardware.dart';
import 'package:programmable/battle/program.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/ui/battle_screen.dart';
import 'package:programmable/ui/duel.dart';

void main() {
  test('only B1000 is held at x1, and only until it is cleared', () {
    expect(speedLockedOn(maxFloor, bestCleared: 0), isTrue);
    expect(speedLockedOn(maxFloor, bestCleared: maxFloor - 1), isTrue);
    expect(speedLockedOn(maxFloor, bestCleared: maxFloor), isFalse);
    expect(speedLockedOn(maxFloor - 1, bestCleared: 0), isFalse);
    expect(speedLockedOn(500, bestCleared: 0), isFalse);
  });

  Future<GameState> dive(
    WidgetTester tester, {
    required int bestCleared,
  }) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final state = GameState(bestFloor: maxFloor, bestCleared: bestCleared);
    await tester.pumpWidget(
      GameScope(
        state: state,
        child: MaterialApp(
          home: BattleScreen(
            hardware: const Hardware(cpuSpeed: 40, ramGb: [24], ssdBlocks: 10),
            files: const [
              ProgramFile('t.prg', [BlockType.gigaBreak]),
            ],
            startFloor: maxFloor - 1,
          ),
        ),
      ),
    );
    return state;
  }

  Duel duel(WidgetTester tester) => tester.widget<Duel>(find.byType(Duel));
  OutlinedButton speedButton(WidgetTester tester) =>
      tester.widget<OutlinedButton>(find.byKey(const Key('battle-speed')));

  testWidgets('uncleared B1000: slow entrance, then a fight at x1 only', (
    tester,
  ) async {
    await dive(tester, bestCleared: 0);
    // B999 can still be sped up.
    expect(speedButton(tester).onPressed, isNotNull);
    await tester.tap(find.byKey(const Key('battle-speed')));
    await tester.pump();
    expect(find.text('速度 x4'), findsOneWidget);

    for (var i = 0; i < 400 && duel(tester).entrance == null; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(duel(tester).floor, maxFloor);
    expect(duel(tester).entrance, isNotNull);
    // On B1000 the x4 the player picked is held at x1.
    expect(find.text('速度 x1（固定）'), findsOneWidget);
    expect(speedButton(tester).onPressed, isNull);

    // The entrance is slow: still going after 3 seconds, the fight waits.
    String hp() => tester
        .widgetList<Text>(
          find.descendant(
            of: find.byKey(const Key('battle-hp')),
            matching: find.byType(Text),
          ),
        )
        .map((t) => t.data)
        .join('|');
    final before = hp();
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
    }
    expect(duel(tester).entrance, isNotNull);
    expect(hp(), before);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(duel(tester).entrance, isNull);
    expect(find.text('速度 x1（固定）'), findsOneWidget);
  });

  testWidgets('cleared B1000 keeps the chosen speed', (tester) async {
    await dive(tester, bestCleared: maxFloor);
    await tester.tap(find.byKey(const Key('battle-speed')));
    await tester.pump();
    for (var i = 0; i < 400 && duel(tester).entrance == null; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(duel(tester).floor, maxFloor);
    expect(find.text('速度 x4'), findsOneWidget);
    expect(speedButton(tester).onPressed, isNotNull);
  });
}
