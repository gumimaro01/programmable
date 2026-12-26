// 一括強化: how many duplicates one fusion uses up is the player's choice.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/game/chip_text.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/ui/code_list_screen.dart';

GameState gameWith(List<BlockType> cards) =>
    GameState(inventory: cards, files: []);

List<int> levels(GameState g, BlockType t) =>
    g.copiesOf(t).map((b) => b.level).toList();

void main() {
  test('several duplicates go at once, +1 for each', () {
    final g = gameWith(List.filled(8, BlockType.jab));
    expect(g.cardFusionLevels(BlockType.jab, 0), List.filled(7, 0));
    expect(g.fuseCard(BlockType.jab, 0, count: 5), isNull);
    expect(levels(g, BlockType.jab), [5, 0, 0]);
    // As often as there are duplicates, and no more.
    expect(g.fuseCard(BlockType.jab, 5, count: 3), isNotNull);
    expect(g.fuseCard(BlockType.jab, 5, count: 0), isNotNull);
    expect(levels(g, BlockType.jab), [5, 0, 0]);
    expect(g.fuseCard(BlockType.jab, 5, count: 2), isNull);
    expect(levels(g, BlockType.jab), [7]);
  });

  test('the lowest go first, and those in a program stay', () {
    final g = gameWith(List.filled(7, BlockType.jab));
    g.fuseCard(BlockType.jab, 0);
    g.fuseCard(BlockType.jab, 1); // +2 and four +0
    g.fuseCard(BlockType.jab, 0); // +2, +1 and two +0
    g.addBlock(g.createFile(), BlockType.jab, level: 0);
    expect(levels(g, BlockType.jab), [2, 1, 0, 0]);
    expect(g.cardFusionLevels(BlockType.jab, 2), [0, 1]);
    expect(g.fuseCard(BlockType.jab, 2, count: 2), isNull);
    expect(levels(g, BlockType.jab), [4, 0]);
  });

  test('it stops at the highest level', () {
    final g = gameWith(List.filled(30, BlockType.jab));
    expect(g.cardFusionLevels(BlockType.jab, 0), hasLength(maxBlockLevel));
    expect(g.fuseCard(BlockType.jab, 0, count: maxBlockLevel + 1), isNotNull);
    expect(g.fuseCard(BlockType.jab, 0, count: maxBlockLevel), isNull);
    expect(g.bestLevel(BlockType.jab), maxBlockLevel);
    expect(g.ownedCount(BlockType.jab), 30 - maxBlockLevel);
  });

  test('the preview adds up all the steps', () {
    expect(fusionChanges(BlockType.heavyAttack, 0, by: 4), [
      (label: '威力', before: '40', after: '80'),
    ]);
    expect(fusionChanges(BlockType.boost, 2, by: 3), [
      (label: '威力', before: '+150%', after: '+225%'),
    ]);
  });

  Finder byKey(String key) => find.byKey(Key(key));

  Future<void> open(WidgetTester tester, GameState g, String card) async {
    tester.view.physicalSize = const Size(360 * 3, 720 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GameScope(
        state: g,
        child: const MaterialApp(home: Scaffold(body: CodeListScreen())),
      ),
    );
    await tester.tap(byKey('chip-$card'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(byKey('fuse-chip'));
    await tester.tap(byKey('fuse-chip'));
    await tester.pumpAndSettle();
  }

  testWidgets('the number of duplicates is picked in the preview', (
    tester,
  ) async {
    final g = gameWith(List.filled(7, BlockType.heavyAttack));
    await open(tester, g, 'heavyAttack-0');
    String count() => tester.widget<Text>(byKey('fuse-count')).data!;
    expect(count(), '1 / 6枚');
    await tester.tap(byKey('fuse-plus'));
    await tester.pumpAndSettle();
    expect(count(), '2 / 6枚');
    expect(find.text('重撃　2枚'), findsOneWidget);
    await tester.tap(byKey('fuse-most'));
    await tester.pumpAndSettle();
    expect(count(), '6 / 6枚');
    await tester.tap(byKey('fuse-minus'));
    await tester.pumpAndSettle();
    expect(count(), '5 / 6枚');
    // 40 x 2.25.
    expect(find.text('90'), findsOneWidget);
    expect(g.ownedCount(BlockType.heavyAttack), 7);

    await tester.tap(byKey('fuse-ok'));
    await tester.pumpAndSettle();
    expect(levels(g, BlockType.heavyAttack), [5, 0]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('leveled copies are not part of 最大, and + warns', (tester) async {
    final g = gameWith(List.filled(6, BlockType.heavyAttack));
    g.fuseCard(BlockType.heavyAttack, 0, count: 2);
    g.fuseCard(BlockType.heavyAttack, 0); // +2, +1 and one +0
    await open(tester, g, 'heavyAttack-2');
    String count() => tester.widget<Text>(byKey('fuse-count')).data!;
    expect(count(), '1 / 2枚');
    expect(tester.widget<TextButton>(byKey('fuse-most')).onPressed, isNull);
    expect(byKey('fusion-warning'), findsNothing);
    await tester.tap(byKey('fuse-plus'));
    await tester.pumpAndSettle();
    expect(count(), '2 / 2枚');
    expect(byKey('fusion-warning'), findsOneWidget);
  });

  testWidgets('one duplicate needs no picking', (tester) async {
    final g = gameWith(List.filled(2, BlockType.heavyAttack));
    await open(tester, g, 'heavyAttack-0');
    expect(byKey('fuse-count'), findsNothing);
    await tester.tap(byKey('fuse-ok'));
    await tester.pumpAndSettle();
    expect(levels(g, BlockType.heavyAttack), [1]);
  });
}
