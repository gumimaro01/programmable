import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/game/catalog.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/main.dart';
import 'package:programmable/ui/chip_card.dart';

void main() {
  test('every chip has an effect range', () {
    expect(blockRange(BlockType.normalAttack), '敵1体');
    expect(blockRange(BlockType.triple), '敵・3回');
    expect(blockRange(BlockType.pierce), '敵・貫通');
    expect(blockRange(BlockType.virus), '敵・継続');
    expect(blockRange(BlockType.tweak), '次の攻撃・必殺');
    expect(blockRange(BlockType.loop), '1つ前のチップ');
    expect(blockRange(BlockType.backtrack), '2つ前のチップ');
    expect(blockRange(BlockType.warmUp), 'プログラム全体');
    expect(blockRange(BlockType.timeExtend), '制限時間');
    expect(blockRange(BlockType.firewall), 'プログラム全体');
    for (final t in BlockType.values) {
      expect(blockRange(t), isNotEmpty);
    }
  });

  testWidgets('chip list draws chips with category, rarity, GB and range', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final state = GameState(
      inventory: [BlockType.normalAttack, BlockType.tweak],
      files: [],
    );
    await tester.pumpWidget(ProgrammableApp(state: state));
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('チップ一覧'),
      ),
    );
    await tester.pumpAndSettle();
    final chip = find.byKey(const Key('chip-normalAttack-0'));
    expect(chip, findsOneWidget);
    expect(tester.widget<ChipCard>(chip).raised, isTrue);
    Finder inChip(String s) =>
        find.descendant(of: chip, matching: find.text(s));
    expect(inChip('ATK'), findsOneWidget);
    expect(inChip('C'), findsOneWidget);
    expect(inChip('通常攻撃'), findsOneWidget);
    expect(inChip('1GB'), findsOneWidget);
    expect(inChip('敵1体'), findsOneWidget);
    expect(
      find.descendant(of: chip, matching: find.byType(CustomPaint)),
      findsWidgets,
    );
    // Long text is cut with an ellipsis, never wrapped.
    for (final t in tester.widgetList<Text>(
      find.descendant(of: chip, matching: find.byType(Text)),
    )) {
      if (t.data == '通常攻撃' || t.data == '敵1体') {
        expect(t.maxLines, 1);
        expect(t.overflow, TextOverflow.ellipsis);
      }
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('every chip fits its grid cell without overflow', (tester) async {
    tester.view.physicalSize = const Size(320 * 3, 640 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GridView.count(
            crossAxisCount: 3,
            childAspectRatio: 0.62,
            children: [
              for (final t in BlockType.values)
                ChipCard(type: t, level: 10, count: 99, raised: true),
            ],
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
