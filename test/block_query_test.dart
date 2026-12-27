import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/game/chip_text.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/main.dart';
import 'package:programmable/ui/block_query.dart';

import 'layout_edit_test.dart' show openEditor, phone;
import 'screens_test.dart' show openTab;

GameState _state() => GameState(
  inventory: [
    BlockType.normalAttack, // C attack 1GB
    BlockType.normalAttack,
    BlockType.megaton, // SSR attack 5GB
    BlockType.heavyAttack, // UC attack 2GB
    BlockType.worm, // special
    BlockType.tweak, // MOD
  ],
  files: [],
);

void main() {
  group('BlockQuery', () {
    test('standard order is the code list order', () {
      final s = _state();
      expect(const BlockQuery().apply(s), s.cardKinds);
    });

    test('filters by category, rarity and free copies', () {
      final s = _state();
      final attack = const BlockQuery(categories: {BlockCategory.attack})
          .apply(s)
          .map((c) => c.type);
      expect(attack, [
        BlockType.normalAttack,
        BlockType.megaton,
        BlockType.heavyAttack,
      ]);
      final ssr = const BlockQuery(rarities: {Rarity.ssr}).apply(s);
      expect(ssr.map((c) => c.type), [BlockType.megaton]);
      final modOrSpecial = const BlockQuery(
        categories: {BlockCategory.special, BlockCategory.mod},
      ).apply(s).map((c) => c.type);
      expect(modOrSpecial, unorderedEquals([BlockType.worm, BlockType.tweak]));
      expect(
        const BlockQuery(
          categories: {BlockCategory.attack},
          rarities: {Rarity.ssr},
          freeOnly: true,
        ).activeFilters,
        3,
      );
    });

    test('the levels of one chip stay together, highest first', () {
      final s = GameState(files: [])..inventory.clear();
      s.inventory.addAll([
        OwnedBlock(9001, BlockType.jab),
        OwnedBlock(9002, BlockType.megaton),
        OwnedBlock(9003, BlockType.worm, level: 1),
        OwnedBlock(9004, BlockType.jab, level: 3),
        OwnedBlock(9005, BlockType.megaton, level: 2),
      ]);
      for (final sort in BlockSort.values) {
        final cards = BlockQuery(sort: sort).apply(s);
        final jab = cards.indexOf((type: BlockType.jab, level: 3));
        expect(cards[jab + 1], (type: BlockType.jab, level: 0));
        final megaton = cards.indexOf((type: BlockType.megaton, level: 2));
        expect(cards[megaton + 1], (type: BlockType.megaton, level: 0));
        expect(cards, hasLength(5));
      }
      final byLevel = const BlockQuery(sort: BlockSort.levelDesc).apply(s);
      expect(byLevel.map((c) => c.level), [3, 0, 2, 0, 1]);
    });

    test('sorts by rarity, cost and count', () {
      final s = _state();
      expect(
        const BlockQuery(sort: BlockSort.rarityDesc).apply(s).first.type,
        BlockType.megaton,
      );
      expect(
        const BlockQuery(sort: BlockSort.costDesc).apply(s).first.type,
        BlockType.megaton,
      );
      final cheap = const BlockQuery(sort: BlockSort.costAsc).apply(s);
      for (var i = 1; i < cheap.length; i++) {
        expect(cheap[i - 1].type.costGb <= cheap[i].type.costGb, isTrue);
      }
      expect(
        const BlockQuery(sort: BlockSort.countDesc).apply(s).first.type,
        BlockType.normalAttack,
      );
    });
  });

  group('search', () {
    List<BlockType> found(String text, {bool inEffect = false}) => [
      for (final c in BlockQuery(
        searching: true,
        text: text,
        inEffect: inEffect,
      ).apply(_state()))
        c.type,
    ];

    test('by name, whatever the kana, case and width', () {
      expect(found('メガ'), [BlockType.megaton]);
      expect(found('めがとん'), [BlockType.megaton]);
      expect(found('　メガ　トン '), [BlockType.megaton]);
      expect(found('メガ 攻撃'), isEmpty);
      expect(found('  '), hasLength(5));
      final s = GameState(files: [])..inventory.clear();
      s.inventory.addAll([
        OwnedBlock(9001, BlockType.megaton),
        OwnedBlock(9002, BlockType.megaton, level: 3),
      ]);
      expect(const BlockQuery(text: '＋３').apply(s).map((c) => c.level), [3]);
    });

    test('by effect text only finds what the effect says', () {
      expect(found('威力'), isEmpty);
      final power = found('威力', inEffect: true);
      expect(power, contains(BlockType.megaton));
      expect(found('メガトン', inEffect: true), isEmpty);
      for (final t in BlockType.values) {
        final word = blockDescription(t);
        expect(
          BlockQuery(
            text: word,
            inEffect: true,
          ).matches(GameState(inventory: [t], files: []), (type: t, level: 0)),
          isTrue,
          reason: t.name,
        );
      }
    });

    test('goes with the filters; clearing those keeps it', () {
      const q = BlockQuery(
        categories: {BlockCategory.mod},
        searching: true,
        text: 'メガ',
      );
      expect(q.activeFilters, 1);
      expect(q.apply(_state()), isEmpty);
      expect(q.cleared().apply(_state()).single.type, BlockType.megaton);
      expect(q.searchClosed().text, isEmpty);
      expect(q.searchClosed().categories, {BlockCategory.mod});
    });
  });

  testWidgets('code list: 検索 opens the box and finds chips', (tester) async {
    phone(tester);
    await tester.pumpWidget(ProgrammableApp(state: _state()));
    await openTab(tester, 'チップ一覧');
    expect(find.byKey(const Key('search-field')), findsNothing);
    await tester.tap(find.text('検索'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('search-field')), 'メガ');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('chip-megaton-0')), findsOneWidget);
    expect(find.byKey(const Key('chip-normalAttack-0')), findsNothing);

    // The same text is not in any effect.
    await tester.tap(find.byKey(const Key('search-mode')));
    await tester.pumpAndSettle();
    expect(find.text('条件に合うチップがありません'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('search-field')), '威力');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('chip-normalAttack-0')), findsOneWidget);

    // Closing the box ends the search.
    await tester.tap(find.byKey(const Key('block-search')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('search-field')), findsNothing);
    expect(find.byKey(const Key('chip-worm-0')), findsOneWidget);
  });

  testWidgets('search text is big enough not to zoom iOS Safari', (
    tester,
  ) async {
    phone(tester);
    await tester.pumpWidget(ProgrammableApp(state: _state()));
    await openTab(tester, 'チップ一覧');
    await tester.tap(find.byKey(const Key('block-search')));
    await tester.pumpAndSettle();
    final text = tester.widget<EditableText>(find.byType(EditableText));
    expect(text.style.fontSize, greaterThanOrEqualTo(16));
  });

  testWidgets('code list: a detail fits next to the keyboard', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProgrammableApp(state: _state()));
    await openTab(tester, 'チップ一覧');
    await tester.tap(find.byKey(const Key('block-search')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('chip-normalAttack-0')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('training-detail')), findsOneWidget);
    tester.view.viewInsets = const FakeViewPadding(bottom: 253);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('program editor: the search box makes the panel grow upward', (
    tester,
  ) async {
    phone(tester);
    final s = _state();
    await openEditor(tester, s, s.createFile());
    final panel = find.byKey(const Key('owned-panel'));
    final chips = find.byKey(const Key('owned-blocks'));
    final before = tester.getRect(panel);
    final chipsBefore = tester.getRect(chips);
    await tester.tap(find.byKey(const Key('block-search')));
    await tester.pumpAndSettle();
    final after = tester.getRect(panel);
    expect(after.bottom, before.bottom);
    expect(after.top, before.top - 52);
    expect(tester.getRect(chips), chipsBefore);
    final field = tester.getRect(find.byKey(const Key('search-field')));
    final button = tester.getRect(find.byKey(const Key('block-search')));
    final mode = tester.getRect(find.byKey(const Key('search-mode')));
    expect(field.top, greaterThanOrEqualTo(button.bottom));
    expect(field.bottom, lessThanOrEqualTo(chipsBefore.top));
    expect(mode.left, greaterThan(field.right));

    await tester.enterText(find.byKey(const Key('search-field')), 'メガ');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('owned-megaton-0')), findsOneWidget);
    expect(find.byKey(const Key('owned-worm-0')), findsNothing);
    await tester.tap(find.byKey(const Key('block-search')));
    await tester.pumpAndSettle();
    expect(tester.getRect(panel), before);
    expect(find.byKey(const Key('owned-worm-0')), findsOneWidget);
  });

  for (final (size, keyboard) in const [
    (Size(320, 568), 253.0),
    (Size(375, 667), 260.0),
    (Size(390, 844), 336.0),
  ]) {
    testWidgets('program editor: chips stay above the keyboard on $size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final s = _state();
      final file = s.createFile();
      await openEditor(tester, s, file);
      await tester.tap(find.byKey(const Key('block-search')));
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('search-field')), 'メガ');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final chip = find.byKey(const Key('owned-megaton-0'));
      expect(
        tester.getRect(chip).bottom,
        lessThanOrEqualTo(size.height - keyboard),
      );

      // Touching the chip puts the keyboard away.
      await tester.tap(chip);
      await tester.pump();
      expect(tester.testTextInput.isVisible, isFalse);
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      await tester.tap(find.text('末尾に追加'));
      await tester.pumpAndSettle();
      expect(s.block(file.blockIds.single).type, BlockType.megaton);
      expect(tester.testTextInput.isVisible, isFalse);
    });
  }

  testWidgets('code list: フィルタ and 並び替え buttons work', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProgrammableApp(state: _state()));
    await openTab(tester, 'チップ一覧');
    expect(find.text('フィルタ'), findsOneWidget);
    expect(find.text('並び替え'), findsOneWidget);
    expect(find.text('メガトン'), findsOneWidget);

    await tester.tap(find.text('フィルタ'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('filter-cat-mod')));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(20, 20)); // close the sheet
    await tester.pumpAndSettle();
    expect(find.text('フィルタ(1)'), findsOneWidget);
    expect(find.text('メガトン'), findsNothing);

    await tester.tap(find.text('フィルタ(1)'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('filter-clear')));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(find.text('メガトン'), findsOneWidget);

    await tester.tap(find.text('並び替え'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sort-rarityDesc')));
    await tester.pumpAndSettle();
    final first = tester.getTopLeft(find.text('メガトン'));
    final normal = tester.getTopLeft(find.text('通常攻撃'));
    expect(first.dy < normal.dy || first.dx < normal.dx, isTrue);
  });

  testWidgets('program editor: フィルタ narrows the owned blocks', (tester) async {
    phone(tester);
    final s = _state();
    await openEditor(tester, s, s.createFile());
    expect(find.byKey(const Key('owned-megaton-0')), findsOneWidget);
    expect(find.text('並び替え'), findsOneWidget);
    await tester.tap(find.text('フィルタ'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('filter-cat-mod')));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('owned-megaton-0')), findsNothing);
    expect(find.byKey(const Key('owned-tweak-0')), findsOneWidget);
  });

  testWidgets('header shows gold and metal with icons', (tester) async {
    final s = GameState(gold: 1905, chips: 3);
    await tester.pumpWidget(ProgrammableApp(state: s));
    expect(find.byKey(const Key('gold-icon')), findsWidgets);
    expect(find.byKey(const Key('metal-icon')), findsWidgets);
    expect(find.text('1,905'), findsWidgets);
    expect(find.text('メタル 3'), findsNothing);
    final style = tester.widget<Text>(find.text('1,905').first).style!;
    expect(style.fontSize, 14);
    expect(style.color, Colors.white);
  });
}
