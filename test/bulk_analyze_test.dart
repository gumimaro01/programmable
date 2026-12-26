import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/ui/bulk_analyze.dart';
import 'package:programmable/ui/widgets.dart';

GameState stocked() => GameState(
  files: [],
  inventory: [
    for (var i = 0; i < 4; i++) BlockType.jab,
    for (var i = 0; i < 3; i++) BlockType.booster,
    BlockType.megaton,
  ],
);

const jab = (type: BlockType.jab, level: 0);
const booster = (type: BlockType.booster, level: 0);
const megaton = (type: BlockType.megaton, level: 0);

void main() {
  test('analyzeMany analyzes several kinds at once', () {
    final s = stocked();
    expect(s.analyzeMany({jab: 3, booster: 2}), isTrue);
    expect(s.ownedCount(BlockType.jab), 1);
    expect(s.ownedCount(BlockType.booster), 1);
    expect(s.ownedCount(BlockType.megaton), 1);
    expect(s.fragments(BlockType.jab.rarity), 3);
    expect(s.fragments(BlockType.booster.rarity), 2);
  });

  test('analyzeMany changes nothing if one pick is not possible', () {
    final s = stocked();
    expect(s.analyzeMany({jab: 2, booster: 4}), isFalse);
    expect(s.analyzeMany({}), isFalse);
    expect(s.analyzeMany({jab: 0}), isFalse);
    expect(s.inventory.length, 8);
    expect(s.fragments(BlockType.jab.rarity), 0);
  });

  test('analyzeMany never takes chips used in a program', () {
    final s = stocked();
    final file = SavedFile(name: 'a.prg');
    s.files.add(file);
    s.addBlock(file, BlockType.jab);
    expect(s.analyzeMany({jab: 4}), isFalse);
    expect(s.analyzeMany({jab: 3}), isTrue);
    expect(file.blockIds.length, 1);
    expect(s.ownedCount(BlockType.jab), 1);
  });

  test('columns grow with the width instead of the items', () {
    int chips(double w) => columnsFor(w, itemWidth: 100, gap: 5, min: 4);
    expect(chips(304), 4);
    expect(chips(374), 4);
    expect(chips(414), 4);
    expect(chips(804), 7);
    expect(chips(1016), 9);
  });

  testWidgets('pick kinds, set the counts and analyze', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final s = stocked();
    await tester.pumpWidget(
      GameScope(
        state: s,
        child: const MaterialApp(home: BulkAnalyzeScreen()),
      ),
    );
    FilledButton go() =>
        tester.widget<FilledButton>(find.byKey(const Key('bulk-analyze')));
    expect(go().onPressed, isNull);

    // A tap takes every copy; − brings the count down.
    await tester.tap(find.byKey(const Key('bulk-jab-0')));
    await tester.pump();
    expect(find.text('4 / 4'), findsOneWidget);
    await tester.tap(find.byKey(const Key('bulk-minus-jab-0')));
    await tester.tap(find.byKey(const Key('bulk-plus-megaton-0')));
    await tester.pump();
    expect(find.text('3 / 4'), findsOneWidget);
    expect(find.text('1 / 1'), findsOneWidget);
    expect(find.text('2種類・4枚を解析'), findsOneWidget);

    // 余り: every kind down to one copy.
    await tester.tap(find.byKey(const Key('bulk-clear')));
    await tester.pump();
    expect(go().onPressed, isNull);
    await tester.tap(find.byKey(const Key('bulk-spares')));
    await tester.pump();
    expect(find.text('3 / 4'), findsOneWidget);
    expect(find.text('2 / 3'), findsOneWidget);
    expect(find.text('0 / 1'), findsOneWidget);

    // The last copy of a chip is pointed out before it goes.
    await tester.tap(find.byKey(const Key('bulk-megaton-0')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('bulk-analyze')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('bulk-last')), findsOneWidget);
    await tester.tap(find.byKey(const Key('bulk-ok')));
    await tester.pumpAndSettle();
    expect(s.inventory.length, 2);
    expect(s.ownedCount(BlockType.megaton), 0);
    expect(s.fragments(BlockType.megaton.rarity), 1);
    expect(tester.takeException(), isNull);
  });
}
