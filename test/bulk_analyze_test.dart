import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/ui/code_list_screen.dart';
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

  /// The chip list on a phone.
  Future<void> open(WidgetTester tester, GameState s) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GameScope(
        state: s,
        child: const MaterialApp(home: Scaffold(body: CodeListScreen())),
      ),
    );
  }

  Finder byKey(String key) => find.byKey(Key(key));

  /// The count on a picked card, or null if it is not picked.
  String? picked(WidgetTester tester, String chip) {
    final count = byKey('bulk-count-$chip-0');
    return count.evaluate().isEmpty ? null : tester.widget<Text>(count).data;
  }

  testWidgets('chips are picked on the list itself, then analyzed', (
    tester,
  ) async {
    final s = stocked();
    await open(tester, s);
    final cards = [
      for (final c in [jab, booster, megaton]) byKey('chip-${c.type.name}-0'),
    ];
    final places = [for (final c in cards) tester.getTopLeft(c)];
    final size = tester.getSize(cards.first);
    await tester.tap(byKey('bulk-analyze'));
    await tester.pumpAndSettle();

    // Still the same cards of the same size, side by side.
    expect(tester.getSize(cards.first), size);
    for (final (i, c) in cards.indexed) {
      expect(tester.getTopLeft(c).dx, places[i].dx);
    }
    expect(byKey('bulk-go'), findsNothing);
    expect(byKey('bulk-minus-jab-0'), findsNothing);

    // A tap picks a chip, but leaves one copy of it; + takes that too.
    await tester.tap(cards.first);
    await tester.pumpAndSettle();
    expect(picked(tester, 'jab'), '3');
    expect(find.text('解析（1種類・3枚）'), findsOneWidget);
    // The name stays in view above − and +.
    final name = find.descendant(
      of: cards.first,
      matching: find.text(BlockType.jab.label),
    );
    expect(
      tester.getBottomLeft(name).dy,
      lessThanOrEqualTo(tester.getTopLeft(byKey('bulk-minus-jab-0')).dy),
    );
    await tester.tap(byKey('bulk-plus-jab-0'));
    await tester.pumpAndSettle();
    expect(picked(tester, 'jab'), '4');
    for (var i = 0; i < 2; i++) {
      await tester.tap(byKey('bulk-minus-jab-0'));
      await tester.pumpAndSettle();
    }
    expect(picked(tester, 'jab'), '2');

    // What it all turns into is shown beside the button.
    await tester.tap(cards[1]);
    await tester.pumpAndSettle();
    expect(find.text('解析（2種類・4枚）'), findsOneWidget);
    Finder gain(String text) =>
        find.descendant(of: byKey('bulk-gains'), matching: find.text(text));
    expect(gain('${BlockType.jab.rarity.label} +2'), findsOneWidget);
    expect(gain('${BlockType.booster.rarity.label} +2'), findsOneWidget);

    // A tap on the card itself lets it go again.
    await tester.tapAt(tester.getTopLeft(cards[1]) + const Offset(12, 8));
    await tester.pumpAndSettle();
    expect(byKey('bulk-minus-booster-0'), findsNothing);
    expect(find.text('解析（1種類・2枚）'), findsOneWidget);

    // Nothing is gone before 決定.
    await tester.tap(byKey('bulk-go'));
    await tester.pumpAndSettle();
    expect(byKey('bulk-last'), findsNothing);
    await tester.tap(find.text('キャンセル'));
    await tester.pumpAndSettle();
    expect(s.inventory, hasLength(8));
    await tester.tap(byKey('bulk-go'));
    await tester.pumpAndSettle();
    expect(find.text('決定'), findsOneWidget);
    await tester.tap(byKey('bulk-ok'));
    await tester.pumpAndSettle();
    expect(s.ownedCount(BlockType.jab), 2);
    expect(s.inventory, hasLength(6));
    expect(s.fragments(BlockType.jab.rarity), 2);

    // Back to the list as it was: a tap opens the detail.
    expect(byKey('bulk-cancel'), findsNothing);
    await tester.tap(cards.first);
    await tester.pumpAndSettle();
    expect(byKey('fuse-chip'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('spares at once, and a warning before the last copy goes', (
    tester,
  ) async {
    final s = stocked();
    await open(tester, s);
    await tester.tap(byKey('bulk-analyze'));
    await tester.pumpAndSettle();
    await tester.tap(byKey('bulk-spares'));
    await tester.pumpAndSettle();
    expect(picked(tester, 'jab'), '3');
    expect(picked(tester, 'booster'), '2');
    expect(picked(tester, 'megaton'), isNull);
    await tester.tap(byKey('bulk-clear'));
    await tester.pumpAndSettle();
    expect(byKey('bulk-go'), findsNothing);

    // Holding + or − keeps going.
    await tester.tap(byKey('chip-jab-0'));
    await tester.pumpAndSettle();
    final hold = await tester.startGesture(
      tester.getCenter(byKey('bulk-minus-jab-0')),
    );
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await hold.up();
    await tester.pumpAndSettle();
    expect(byKey('bulk-minus-jab-0'), findsNothing);
    expect(byKey('bulk-go'), findsNothing);

    // The only copy of a chip can go, but not without a word.
    await tester.tap(byKey('chip-megaton-0'));
    await tester.pumpAndSettle();
    expect(picked(tester, 'megaton'), '1');
    await tester.tap(byKey('bulk-go'));
    await tester.pumpAndSettle();
    expect(byKey('bulk-last'), findsOneWidget);
    await tester.tap(byKey('bulk-ok'));
    await tester.pumpAndSettle();
    expect(s.ownedCount(BlockType.megaton), 0);
    expect(s.fragments(BlockType.megaton.rarity), 1);
  });

  testWidgets('chips in use and synthesis-only chips cannot be picked', (
    tester,
  ) async {
    final s = GameState(
      files: [],
      inventory: [BlockType.jab, BlockType.booster, BlockType.omegaCode],
    );
    s.addBlock(s.createFile(), BlockType.jab);
    await open(tester, s);
    await tester.tap(byKey('bulk-analyze'));
    await tester.pumpAndSettle();
    for (final (chip, why) in [
      ('jab', 'プログラムで使用中'),
      ('omegaCode', '合成限定チップ'),
    ]) {
      await tester.tap(byKey('chip-$chip-0'));
      await tester.pump();
      expect(byKey('bulk-minus-$chip-0'), findsNothing);
      expect(find.textContaining(why), findsOneWidget);
    }
    await tester.pumpAndSettle();

    // やめる and the system's back button both leave the picking only.
    await tester.tap(byKey('bulk-cancel'));
    await tester.pumpAndSettle();
    expect(byKey('bulk-cancel'), findsNothing);
    await tester.tap(byKey('bulk-analyze'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(byKey('bulk-cancel'), findsNothing);
    expect(byKey('bulk-analyze'), findsOneWidget);
  });
}
