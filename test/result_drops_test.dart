import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/battle_engine.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/battle/hardware.dart';
import 'package:programmable/battle/program.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/main.dart';
import 'package:programmable/ui/result_screen.dart';
import 'package:programmable/ui/unlock_notice.dart';

void main() {
  testWidgets('the result screen lists chips that dropped in the run', (
    tester,
  ) async {
    await tester.pumpWidget(ProgrammableApp(state: GameState(gold: 0)));
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => const ResultScreen(
          floorReached: 31,
          state: BattleState.retreated,
          hardware: Hardware.initial,
          files: [
            ProgramFile('a.prg', [BlockType.normalAttack]),
          ],
          goldEarned: 500,
          chipDrops: [BlockType.heavyAttack, BlockType.focus],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('chipDrops')), findsOneWidget);
    expect(find.text('チップドロップ ×2'), findsOneWidget);
    expect(find.text(BlockType.heavyAttack.label), findsOneWidget);
    expect(find.text(BlockType.focus.label), findsOneWidget);
  });

  testWidgets('no drop panel when nothing dropped', (tester) async {
    await tester.pumpWidget(ProgrammableApp(state: GameState(gold: 0)));
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => const ResultScreen(
          floorReached: 3,
          state: BattleState.retreated,
          hardware: Hardware.initial,
          files: [
            ProgramFile('a.prg', [BlockType.normalAttack]),
          ],
          goldEarned: 30,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('chipDrops')), findsNothing);
  });

  testWidgets('many drops get all the room down to the buttons', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GameScope(
        state: GameState(gold: 0),
        child: MaterialApp(
          home: ResultScreen(
            floorReached: 87,
            state: BattleState.timeOver,
            hardware: Hardware.initial,
            files: const [],
            goldEarned: 500,
            chipDrops: BlockType.values.take(80).toList(),
            unlocks: const [Unlock.reverse, Unlock.newStock],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // The popups come one after another, over the result.
    final [first, second] = [
      find.byKey(const Key('unlock-reverse')),
      find.byKey(const Key('unlock-newStock')),
    ];
    expect(first, findsOneWidget);
    expect(second, findsNothing);
    await tester.tap(find.byKey(const Key('unlock-ok')));
    await tester.pumpAndSettle();
    expect(first, findsNothing);
    expect(second, findsOneWidget);
    await tester.tap(find.byKey(const Key('unlock-ok')));
    await tester.pumpAndSettle();
    expect(second, findsNothing);

    final rewards = tester.getRect(find.byKey(const Key('rewards')));
    final again = tester.getRect(find.text('もう一度'));
    expect(again.top - rewards.bottom, lessThan(40));
    final last = find.text(BlockType.values[79].label);
    await tester.scrollUntilVisible(
      last,
      200,
      scrollable: find.descendant(
        of: find.byKey(const Key('rewards')),
        matching: find.byType(Scrollable),
      ),
    );
    expect(tester.getRect(last).bottom, lessThanOrEqualTo(rewards.bottom + 1));
  });
}
