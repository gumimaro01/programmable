import 'package:programmable/ui/widgets.dart' show BlockDetailBody;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/main.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/game/catalog.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/ui/home_shell.dart';

void main() {
  testWidgets('four chips per row and close detail on a narrow phone', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProgrammableApp(state: GameState()));
    await t.tap(find.text('チップ一覧'));
    await t.pumpAndSettle();
    final grid = t.widget<GridView>(find.byType(GridView).first);
    expect(
      (grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount)
          .crossAxisCount,
      4,
    );
    await t.tap(find.byKey(const Key('chip-normalAttack-0')));
    await t.pumpAndSettle();
    final detail = find.byType(BlockDetailBody);
    final category = find.descendant(of: detail, matching: find.text('攻撃'));
    final rank = find.descendant(of: detail, matching: find.text('C'));
    expect(t.getCenter(category).dx, lessThan(t.getCenter(rank).dx));
    await t.tap(find.byTooltip('詳細を閉じる'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('fuse-chip')), findsNothing);
  });

  test('fusion descriptions scale only the battle values', () {
    expect(blockDescription(BlockType.normalAttack, 1), '威力19で1回ヒット');
    expect(
      blockDescription(BlockType.virus, 1),
      startsWith('1秒ごとに威力19のダメージを5回与える（合計95）'),
    );
    expect(blockDescription(BlockType.boost, 2), contains('威力+150%'));
    expect(
      blockDescription(BlockType.compress, 1),
      contains('処理速度+50%、威力-20%'),
    );
    expect(blockDescription(BlockType.firewall, 5), contains('最大4'));
    expect(
      blockDescription(BlockType.timeExtend, 1),
      'この階層の制限時間を2.5秒延ばす（1階層につき合計7.5秒まで）',
    );
    expect(
      blockDetails(BlockType.deepStrike, 1).join(),
      contains('B1000で威力69'),
    );
    expect(
      blockDescription(BlockType.loop, 10),
      blockDescription(BlockType.loop),
    );
    expect(blockDescription(BlockType.combo, 1), contains('威力+1.3'));
    for (final b in BlockType.values.where((b) => b.isAction)) {
      for (var level = 1; level <= 10; level++) {
        final power = b.powerAt(level);
        expect(
          blockDescription(b, level),
          contains('威力$power'),
          reason: b.label,
        );
        expect(blockSummary(b, level), startsWith('威力$power'), reason: b.label);
      }
    }
  });
  testWidgets('the running chip fuses once, then the notice fades', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final state = GameState(inventory: withSpares);
    await t.pumpWidget(ProgrammableApp(state: state));
    await t.tap(find.text('チップ一覧'));
    await t.pumpAndSettle();
    await t.tap(find.text('通常攻撃'));
    await t.pumpAndSettle();
    final button = find.byKey(const Key('fuse-chip'));
    await t.tap(button);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('fuse-ok')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('fusion-result')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('chip-normalAttack-1')));
    await t.pumpAndSettle();
    expect(find.text('威力19で1回ヒット'), findsOneWidget);
    expect(find.textContaining('効果数値'), findsNothing);
    expect(find.textContaining('使用中'), findsNothing);
    expect(
      t.getCenter(find.text('範囲')).dy,
      greaterThan(t.getCenter(find.text('コスト')).dy),
    );
    final card = find.byKey(const Key('chip-normalAttack-1'));
    expect(
      t.getCenter(find.descendant(of: card, matching: find.text('強化+1'))).dx,
      lessThan(
        t.getCenter(find.descendant(of: card, matching: find.text('1GB'))).dx,
      ),
    );
    await t.tap(button);
    await t.pump();
    final notice = find.byKey(const Key('fusion-notice'));
    expect(t.getCenter(notice), t.getCenter(find.byType(Navigator)));
    await t.pump(const Duration(seconds: 2));
    await t.pumpAndSettle();
    expect(notice, findsNothing);
    expect(state.bestLevel(BlockType.normalAttack), 1);
  });
  testWidgets('program slot inline picker assigns and clears a file', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final game = GameState(inventory: withSpares);
    final f = game.createFile();
    game.addBlock(f, BlockType.boost);
    await t.pumpWidget(ProgrammableApp(state: game));
    expect(
      MainTab.values.map((v) => v.label),
      orderedEquals(['ホーム', 'カスタマイズ', 'プログラム', 'チップ一覧', 'ショップ']),
    );
    await t.tap(find.text('カスタマイズ'));
    await t.pumpAndSettle();
    final slot = find.byKey(const Key('program-slot-0'));
    await t.ensureVisible(slot);
    await t.tap(slot);
    await t.pumpAndSettle();
    final tray = find.byKey(const Key('equipment-tray'));
    await t.tap(find.descendant(of: tray, matching: find.text(f.name)));
    await t.pumpAndSettle();
    expect(game.selectedProgram, f);
    expect(tray, findsNothing);
    await t.tap(slot);
    await t.pumpAndSettle();
    await t.tap(find.text('解除'));
    await t.pumpAndSettle();
    expect(game.selectedProgram, isNull);
  });
}

/// main.prg's three 通常攻撃, plus spare chips to work with (the starter
/// set has no spares).
const withSpares = [
  BlockType.normalAttack,
  BlockType.normalAttack,
  BlockType.normalAttack,
  BlockType.normalAttack,
  BlockType.heavyAttack,
  BlockType.boost,
  BlockType.clockUp,
  BlockType.loop,
];
