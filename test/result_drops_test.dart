import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/battle_engine.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/battle/hardware.dart';
import 'package:programmable/battle/program.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/main.dart';
import 'package:programmable/ui/result_screen.dart';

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
}
