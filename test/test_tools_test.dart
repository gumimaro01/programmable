// 全チップ解放 and ゴールドを10億に, the tools for testing in the settings: what
// they give, and that the released app does not have them.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/services/services.dart';
import 'package:programmable/ui/settings_screen.dart';

Future<void> open(WidgetTester tester, GameState state, Widget screen) async {
  tester.view.physicalSize = const Size(390, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ServicesScope(
      services: AppServices(),
      child: GameScope(
        state: state,
        child: MaterialApp(home: screen),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  const copies = GameState.testCopies;

  test('fills every chip up at the highest level, and is saved', () {
    final s = GameState(
      inventory: [...List.filled(copies + 3, BlockType.jab), BlockType.boost],
      files: [],
    );
    final kept = s.inventory.toList();
    s.unlockAllChips();
    expect(s.inventory.take(kept.length), kept);
    for (final t in BlockType.values) {
      expect(s.ownedCountAt(t, maxBlockLevel), copies);
      expect(s.discovered(t), isTrue);
    }
    // Chips from before stay as they were.
    expect(s.ownedCountAt(BlockType.jab, 0), copies + 3);
    expect(s.ownedCountAt(BlockType.boost, 0), 1);
    expect(s.archiveEntries.toSet(), BlockType.values.toSet());

    final l = GameState(files: [])..restore(s.toJson());
    expect(l.inventory.length, s.inventory.length);
    expect(l.discoveredCount, BlockType.values.length);
    for (final t in BlockType.values) {
      expect(l.ownedCountAt(t, maxBlockLevel), copies);
    }

    // Nothing is missing the second time.
    s.unlockAllChips();
    expect(s.inventory.length, l.inventory.length);
  });

  testWidgets('the settings ask before they unlock', (tester) async {
    final s = GameState(inventory: [BlockType.jab], files: []);
    await open(tester, s, const SettingsScreen());
    final button = find.byKey(const Key('unlock-all-chips'));
    await tester.tap(button);
    await tester.pumpAndSettle();
    await tester.tap(find.text('キャンセル'));
    await tester.pumpAndSettle();
    expect(s.inventory, hasLength(1));

    await tester.tap(button);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('unlock-all-ok')));
    await tester.pumpAndSettle();
    expect(s.inventory, hasLength(1 + BlockType.values.length * copies));
    expect(find.text('全チップを解放しました'), findsOneWidget);
  });

  testWidgets('the gold button sets the gold, and is saved', (tester) async {
    final s = GameState(files: []);
    await open(tester, s, const SettingsScreen());
    await tester.tap(find.byKey(const Key('set-test-gold')));
    await tester.pumpAndSettle();
    expect(s.gold, 1000000000);
    expect(find.text('ゴールドを1,000,000,000にしました'), findsOneWidget);
    expect((GameState(files: [])..restore(s.toJson())).gold, 1000000000);
  });

  testWidgets('the released app has no such button', (tester) async {
    // On a phone, only debug runs have it.
    expect(hasTestTools, kIsWeb || kDebugMode);
    await open(
      tester,
      GameState(files: []),
      const SettingsScreen(testTools: false),
    );
    expect(find.byKey(const Key('unlock-all-chips')), findsNothing);
    expect(find.byKey(const Key('set-test-gold')), findsNothing);
    expect(find.text('テスト用'), findsNothing);
  });
}
