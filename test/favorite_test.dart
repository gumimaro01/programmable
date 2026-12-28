import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/ui/chip_card.dart';
import 'package:programmable/ui/code_list_screen.dart';

const jab = (type: BlockType.jab, level: 0);
const jab1 = (type: BlockType.jab, level: 1);
const booster = (type: BlockType.booster, level: 0);

/// Four jabs (one of them +1 when [raised]) and two boosters.
GameState stocked({bool raised = false}) {
  final s = GameState(
    files: [],
    inventory: [
      for (var i = 0; i < 4; i++) BlockType.jab,
      for (var i = 0; i < 2; i++) BlockType.booster,
    ],
  );
  if (raised) s.inventory.first.level = 1;
  return s;
}

void main() {
  test('favorites are never analyzed', () {
    final s = stocked()..toggleFavorite(jab);
    expect(s.analyzable(BlockType.jab), 0);
    expect(s.analyzeChips(BlockType.jab, 1), isFalse);
    expect(s.analyzeMany({jab: 1, booster: 1}), isFalse);
    expect(s.inventory.length, 6);
    s.toggleFavorite(jab);
    expect(s.analyzeChips(BlockType.jab, 1), isTrue);
  });

  test('favorites are never fusion material, at their own level only', () {
    final s = stocked(raised: true)..toggleFavorite(jab);
    expect(s.cardFusionMaterials(BlockType.jab, 1), isEmpty);
    expect(s.favoritesBlockFusion(BlockType.jab, 1), isTrue);
    expect(s.fuseCard(BlockType.jab, 1), isNotNull);
    expect(s.fuseCard(BlockType.jab, 1, {0: 1}), isNotNull);
    final [target, material, ...] = s.copiesOf(BlockType.jab);
    expect(s.fuse(target, material), GameState.favoriteMaterialText);
    expect(s.ownedCount(BlockType.jab), 4);
    // The +1 has no star, so a +0 can use it up.
    expect(s.cardFusionMaterials(BlockType.jab, 0), {1: 1});
    expect(s.favoritesBlockFusion(BlockType.jab, 0), isFalse);
  });

  test('a favorite can be raised, and its star goes along', () {
    final s = stocked(raised: true)..toggleFavorite(jab1);
    expect(s.fuseCard(BlockType.jab, 1, {0: 2}), isNull);
    expect(s.isFavorite((type: BlockType.jab, level: 3)), isTrue);
    expect(s.isFavorite(jab1), isFalse, reason: 'no copy is left there');

    // With copies left behind, those keep theirs.
    final t = stocked(raised: true)..toggleFavorite(jab);
    expect(t.fuseCard(BlockType.jab, 0, {1: 1}), isNull);
    expect(t.isFavorite((type: BlockType.jab, level: 2)), isTrue);
    expect(t.isFavorite(jab), isTrue);
  });

  test('favorites are saved and carried over; old saves have none', () {
    final s = stocked(raised: true)
      ..toggleFavorite(jab1)
      ..toggleFavorite(booster);
    final json = s.toJson(forTransfer: true);
    final copy = GameState()..restore(json);
    expect(copy.isFavorite(jab1), isTrue);
    expect(copy.isFavorite(booster), isTrue);
    expect(copy.isFavorite(jab), isFalse);
    copy.restore({...json}..remove('favorites'));
    expect(copy.isFavorite(jab1), isFalse);
  });

  Finder byKey(String key) => find.byKey(Key(key));
  bool marked(String chip) => find
      .descendant(of: byKey('chip-$chip'), matching: find.byType(FavoriteMark))
      .evaluate()
      .isNotEmpty;

  Future<void> open(WidgetTester tester, GameState s, {double w = 390}) async {
    tester.view.physicalSize = Size(w, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GameScope(
        state: s,
        child: const MaterialApp(home: Scaffold(body: CodeListScreen())),
      ),
    );
  }

  testWidgets('the star in the detail marks the chip and locks it', (t) async {
    final s = stocked();
    await open(t, s, w: 320);
    await t.tap(byKey('chip-jab-0'));
    await t.pumpAndSettle();
    expect(marked('jab-0'), isFalse);
    await t.tap(byKey('favorite'));
    await t.pumpAndSettle();
    expect(marked('jab-0'), isTrue);
    expect(marked('booster-0'), isFalse);

    for (final button in ['analyze-chip', 'fuse-chip']) {
      await t.ensureVisible(byKey(button));
      await t.pumpAndSettle();
      await t.tap(byKey(button));
      await t.pump();
      expect(find.textContaining('星を外すと'), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      await t.pumpAndSettle();
    }

    await t.ensureVisible(byKey('favorite'));
    await t.pumpAndSettle();
    await t.tap(byKey('favorite'));
    await t.pumpAndSettle();
    expect(marked('jab-0'), isFalse);
    expect(t.takeException(), isNull);
  });

  testWidgets('一括お気に入り: a tap is all it takes', (t) async {
    final s = stocked();
    await open(t, s, w: 320);
    await t.tap(byKey('bulk-favorite'));
    await t.pumpAndSettle();
    await t.tap(byKey('chip-jab-0'));
    await t.tap(byKey('chip-booster-0'));
    await t.pumpAndSettle();
    expect(marked('jab-0') && marked('booster-0'), isTrue);
    expect(byKey('fuse-chip'), findsNothing, reason: 'no detail opens');
    await t.tap(byKey('chip-booster-0'));
    await t.pumpAndSettle();
    expect(marked('booster-0'), isFalse);
    await t.tap(byKey('bulk-favorite-done'));
    await t.pumpAndSettle();
    expect(byKey('bulk-favorite-hint'), findsNothing);

    // 一括解析 passes the favorite over.
    await t.tap(byKey('bulk-analyze'));
    await t.pumpAndSettle();
    await t.tap(byKey('bulk-spares'));
    await t.pumpAndSettle();
    expect(byKey('bulk-count-booster-0'), findsOneWidget);
    expect(byKey('bulk-count-jab-0'), findsNothing);
    await t.tap(byKey('chip-jab-0'));
    await t.pumpAndSettle();
    expect(byKey('bulk-count-jab-0'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('the level-up preview shows favorites as not usable', (t) async {
    final s = stocked(raised: true)..toggleFavorite(jab1);
    await open(t, s);
    await t.tap(byKey('chip-jab-0'));
    await t.pumpAndSettle();
    await t.ensureVisible(byKey('fuse-chip'));
    await t.pumpAndSettle();
    await t.tap(byKey('fuse-chip'));
    await t.pumpAndSettle();
    expect(byKey('fuse-favorite-1'), findsOneWidget);
    expect(byKey('fuse-material-1'), findsNothing);
    expect(byKey('fuse-material-0'), findsOneWidget);
  });
}
