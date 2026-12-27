// 一括強化: which duplicates one fusion uses up is the player's choice.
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
  test('several duplicates go at once, +1 for each at +0', () {
    final g = gameWith(List.filled(8, BlockType.jab));
    expect(g.cardFusionMaterials(BlockType.jab, 0), {0: 7});
    expect(g.fuseCard(BlockType.jab, 0, {0: 5}), isNull);
    expect(levels(g, BlockType.jab), [5, 0, 0]);
    // As often as there are duplicates, and no more.
    expect(g.fuseCard(BlockType.jab, 5, {0: 3}), isNotNull);
    expect(g.fuseCard(BlockType.jab, 5, {0: 0}), isNotNull);
    expect(levels(g, BlockType.jab), [5, 0, 0]);
    expect(g.fuseCard(BlockType.jab, 5, {0: 2}), isNull);
    expect(levels(g, BlockType.jab), [7]);
  });

  test('duplicates of several levels mix, and those in a program stay', () {
    final g = gameWith(List.filled(7, BlockType.jab));
    g.fuseCard(BlockType.jab, 0);
    g.fuseCard(BlockType.jab, 1); // +2 and four +0
    g.fuseCard(BlockType.jab, 0); // +2, +1 and two +0
    g.addBlock(g.createFile(), BlockType.jab, level: 0);
    expect(levels(g, BlockType.jab), [2, 1, 0, 0]);
    expect(g.cardFusionMaterials(BlockType.jab, 2), {0: 1, 1: 1});
    expect(g.fuseCard(BlockType.jab, 2, {0: 1, 1: 1}), isNull);
    expect(levels(g, BlockType.jab), [5, 0]);
  });

  test('it stops at the highest level', () {
    final g = gameWith(List.filled(30, BlockType.jab));
    expect(g.fuseCard(BlockType.jab, 0, {0: maxBlockLevel + 1}), isNotNull);
    expect(g.fuseCard(BlockType.jab, 0, {0: maxBlockLevel}), isNull);
    expect(g.bestLevel(BlockType.jab), maxBlockLevel);
    expect(g.ownedCount(BlockType.jab), 30 - maxBlockLevel);
  });

  /// [n] copies of jab at each of [levels].
  GameState leveled(Map<int, int> levels) {
    final g = gameWith([
      for (final n in levels.values) ...List.filled(n, BlockType.jab),
    ]);
    var i = 0;
    levels.forEach((l, n) {
      for (var k = 0; k < n; k++) {
        g.inventory[i++].level = l;
      }
    });
    return g;
  }

  test('a level counts its cards: +2 and +2 are six cards, +5', () {
    final g = leveled({2: 2, 0: 1});
    expect(g.cardFusionMaterials(BlockType.jab, 2), {0: 1, 2: 1});
    expect(g.fuseCard(BlockType.jab, 2, {2: 1}), isNull);
    expect(levels(g, BlockType.jab), [5, 0]);
  });

  test('+1 (two cards) and +2 (three cards) make +4, either way round', () {
    for (final (target, material) in [(1, 2), (2, 1)]) {
      final g = leveled({1: 1, 2: 1});
      expect(g.fuseCard(BlockType.jab, target, {material: 1}), isNull);
      expect(levels(g, BlockType.jab), [4]);
    }
  });

  test('a stronger duplicate can be used up: +0 and +2 make +3', () {
    final g = leveled({2: 1, 0: 1});
    expect(g.cardFusionMaterials(BlockType.jab, 0), {2: 1});
    expect(g.fuseCard(BlockType.jab, 0, {2: 1}), isNull);
    expect(levels(g, BlockType.jab), [3]);
  });

  test('a duplicate at the highest level is never used up', () {
    final g = leveled({maxBlockLevel: 1, 0: 1});
    expect(g.cardFusionMaterials(BlockType.jab, 0), isEmpty);
    expect(g.fuseCard(BlockType.jab, 0), isNotNull);
    expect(levels(g, BlockType.jab), [maxBlockLevel, 0]);
  });

  test('the last duplicate may pass the highest level, none is wasted', () {
    final g = leveled({6: 3});
    expect(g.fuseCard(BlockType.jab, 6, {6: 2}), isNotNull);
    expect(levels(g, BlockType.jab), [6, 6, 6]);
    expect(g.fuseCard(BlockType.jab, 6, {6: 1}), isNull);
    expect(levels(g, BlockType.jab), [10, 6]);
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

  String count(WidgetTester tester, int level) =>
      tester.widget<Text>(byKey('fuse-material-$level-count')).data!;
  bool canFuse(WidgetTester tester) =>
      tester.widget<FilledButton>(byKey('fuse-ok')).onPressed != null;
  Future<void> tap(WidgetTester tester, String key) async {
    await tester.ensureVisible(byKey(key));
    await tester.tap(byKey(key));
    await tester.pumpAndSettle();
  }

  testWidgets('duplicates at one level start with one picked', (tester) async {
    final g = gameWith(List.filled(7, BlockType.heavyAttack));
    await open(tester, g, 'heavyAttack-0');
    expect(count(tester, 0), '1 / 6');
    for (var i = 0; i < 6; i++) {
      await tap(tester, 'fuse-material-0-tap');
    }
    expect(count(tester, 0), '6 / 6');
    await tap(tester, 'fuse-minus-0');
    expect(count(tester, 0), '5 / 6');
    // 40 x 2.25.
    expect(find.text('90'), findsOneWidget);
    expect(g.ownedCount(BlockType.heavyAttack), 7);

    await tap(tester, 'fuse-ok');
    expect(levels(g, BlockType.heavyAttack), [5, 0]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('each level has its own card, and +2 with +2 makes +5', (
    tester,
  ) async {
    final g = leveled({2: 2, 1: 1, 0: 3});
    await open(tester, g, 'jab-2');
    expect(count(tester, 0), '0 / 3');
    expect(count(tester, 1), '0 / 1');
    expect(count(tester, 2), '0 / 1');
    expect(canFuse(tester), isFalse);
    // Only the level and the stats are left of the texts.
    expect(find.text('消費する素材'), findsNothing);
    expect(find.text('所持枚数'), findsNothing);
    expect(byKey('fusion-warning'), findsNothing);

    await tap(tester, 'fuse-material-2-tap');
    expect(count(tester, 2), '1 / 1');
    expect(find.text('+5'), findsWidgets);
    expect(canFuse(tester), isTrue);
    await tap(tester, 'fuse-ok');
    expect(levels(g, BlockType.jab), [5, 1, 0, 0, 0]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('nothing more can be added at the highest level', (tester) async {
    final g = leveled({9: 1, 0: 3});
    await open(tester, g, 'jab-9');
    expect(count(tester, 0), '1 / 3');
    await tap(tester, 'fuse-material-0-tap');
    expect(count(tester, 0), '1 / 3');
    await tap(tester, 'fuse-minus-0');
    expect(canFuse(tester), isFalse);
  });

  testWidgets('from +0, and cards in use or at max only show their state', (
    tester,
  ) async {
    final g = leveled({maxBlockLevel: 1, 2: 2, 0: 2});
    final f = g.createFile();
    g.addBlock(f, BlockType.jab, level: 0);
    g.addBlock(f, BlockType.jab, level: 2);
    await open(tester, g, 'jab-0');
    Finder on(String card, String text) =>
        find.descendant(of: byKey(card), matching: find.text(text));
    expect(on('fuse-target', '強化対象'), findsOneWidget);
    expect(on('fuse-target', '使用中'), findsOneWidget);
    expect(on('fuse-in-use-2', '使用中'), findsOneWidget);
    expect(on('fuse-maxed-10', '最大'), findsOneWidget);
    await tap(tester, 'fuse-in-use-2-tap');
    await tap(tester, 'fuse-maxed-10-tap');
    expect(canFuse(tester), isFalse);

    await tap(tester, 'fuse-material-2-tap');
    expect(on('fuse-material-2', '1枚使う'), findsOneWidget);
    await tap(tester, 'fuse-ok');
    // The copy in the file is the one that went from +0 to +3.
    expect(g.toProgram(f).levels, [3, 2]);
    expect(levels(g, BlockType.jab), [maxBlockLevel, 3, 2, 0]);
    expect(tester.takeException(), isNull);
  });
}
