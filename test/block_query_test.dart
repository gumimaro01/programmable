import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/blocks.dart';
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
      final attack = const BlockQuery(
        categories: {BlockCategory.attack},
      ).apply(s).map((c) => c.type);
      expect(attack, [
        BlockType.normalAttack,
        BlockType.heavyAttack,
        BlockType.megaton,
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

  testWidgets('code list: フィルタ and 並び替え buttons work', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProgrammableApp(state: _state()));
    await openTab(tester, 'コード一覧');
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

  testWidgets('program editor: フィルタ narrows the owned blocks', (
    tester,
  ) async {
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

  testWidgets('header shows gold and chips with icons', (tester) async {
    final s = GameState(gold: 1905, chips: 3);
    await tester.pumpWidget(ProgrammableApp(state: s));
    expect(find.byKey(const Key('gold-icon')), findsWidgets);
    expect(find.byKey(const Key('chip-icon')), findsWidgets);
    expect(find.text('1,905'), findsWidgets);
    expect(find.text('チップ 3'), findsNothing);
    final style = tester.widget<Text>(find.text('1,905').first).style!;
    expect(style.fontSize, 14);
    expect(style.color, Colors.white);
  });
}
