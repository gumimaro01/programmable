import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/game/catalog.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/game/parts.dart';
import 'package:programmable/main.dart';
import 'package:programmable/ui/customize_screen.dart';

Future<void> openTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {});

  testWidgets('tab bar switches between the five screens', (tester) async {
    await tester.pumpWidget(ProgrammableApp());
    await openTab(tester, 'プログラム');
    expect(find.text('＋ 新規プログラムファイル'), findsOneWidget);
    await openTab(tester, 'コード一覧');
    expect(find.textContaining('所持'), findsWidgets);
    await openTab(tester, 'カスタマイズ');
    expect(find.text('HARD Lv1'), findsOneWidget);
    await openTab(tester, 'ショップ');
    expect(find.text('ノーマルガチャ'), findsOneWidget);
    expect(find.text('広告除去'), findsOneWidget);
    await openTab(tester, 'ホーム');
    expect(find.text('ダイブ開始（1Fから）'), findsOneWidget);
  });

  testWidgets('create a file and add a block from owned blocks', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final state = GameState();
    await tester.pumpWidget(ProgrammableApp(state: state));
    await openTab(tester, 'プログラム');
    await tester.tap(find.text('＋ 新規プログラムファイル'));
    await tester.pumpAndSettle();
    final file = state.files.last;
    expect(find.text(file.name), findsOneWidget);
    await tester.ensureVisible(find.text('ループ').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('ループ').last);
    await tester.pumpAndSettle();
    expect(state.toProgram(file).blocks, [BlockType.loop]);
    await tester.tap(find.text('コード'));
    await tester.pumpAndSettle();
    expect(find.textContaining('repeat(prev);'), findsOneWidget);
  });

  testWidgets('mining a block shows it in the log', (tester) async {
    final state = GameState(gold: gachaSinglePrice);
    await tester.pumpWidget(ProgrammableApp(state: state));
    await openTab(tester, 'ショップ');
    await tester.tap(find.text('ノーマルガチャ'));
    await tester.pumpAndSettle();
    expect(find.text('ノーマルガチャの排出率'), findsOneWidget);
    await tester.tap(find.text('1回 2,000G'));
    await tester.pumpAndSettle();
    expect(find.textContaining('取得:'), findsOneWidget);
    expect(state.gold, 0);
  });

  testWidgets('the rare gacha is locked before 100F and spins with chips', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final state = GameState(chips: 12, bestFloor: 99);
    await tester.pumpWidget(ProgrammableApp(state: state));
    await openTab(tester, 'ショップ');
    await tester.tap(find.text('レアガチャ（100F到達で解放）'));
    await tester.pumpAndSettle();
    expect(find.textContaining('100F到達で解放'), findsOneWidget);
    await tester.tap(find.text('10連 チップ10'));
    await tester.pumpAndSettle();
    expect(state.chips, 12);

    state.recordRun(100);
    await tester.pumpAndSettle();
    expect(find.text('レアガチャ'), findsOneWidget);
    expect(find.text('レアガチャの排出率'), findsOneWidget);
    expect(find.textContaining('広告で'), findsNothing);
    await tester.tap(find.text('10連 チップ10'));
    await tester.pumpAndSettle();
    expect(state.chips, 2);
    expect(find.textContaining('取得:'), findsNWidgets(10));
    expect(find.textContaining('取得: [C]'), findsNothing);
  });

  testWidgets('buy a CPU in the shop and swap it in on customize', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final state = GameState(gold: 5000);
    await tester.pumpWidget(ProgrammableApp(state: state));
    await openTab(tester, 'カスタマイズ');
    await tester.scrollUntilVisible(
      find.text('パーツショップへ'),
      200,
      scrollable: find.descendant(
        of: find.byType(CustomizeScreen),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.ensureVisible(find.text('パーツショップへ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('パーツショップへ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('G 1,500').first); // CPU 1.2x
    await tester.pumpAndSettle();
    expect(state.rig.spare(PartKind.cpu).length, 1);
    await tester.tap(find.byTooltip('戻る'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('CPU 1.0x'),
      -200,
      scrollable: find.descendant(
        of: find.byType(CustomizeScreen),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(find.text('CPU 1.0x'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('交換'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('CPU 1.2x').last);
    await tester.pumpAndSettle();
    expect(state.hardware.cpuSpeed, 1.2);
    expect(find.text('1.2x'), findsOneWidget);
  });

  Future<SavedFile> openNewFile(WidgetTester tester, GameState state) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProgrammableApp(state: state));
    await openTab(tester, 'プログラム');
    await tester.tap(find.text('＋ 新規プログラムファイル'));
    await tester.pumpAndSettle();
    return state.files.last;
  }

  testWidgets('bottom tab is labeled コード一覧 and opens the code list', (
    tester,
  ) async {
    await tester.pumpWidget(ProgrammableApp());
    expect(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('コード'),
      ),
      findsNothing,
    );
    await openTab(tester, 'コード一覧');
    expect(find.text('コード一覧'), findsNWidgets(2)); // tab + header
  });

  testWidgets('fusion from the code list gives a card +1', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final state = GameState();
    await tester.pumpWidget(ProgrammableApp(state: state));
    await openTab(tester, 'コード一覧');
    await tester.tap(find.text('通常攻撃'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('強化合成 +0 → +1（+0を1枚消費）'));
    await tester.pumpAndSettle();
    expect(state.bestLevel(BlockType.normalAttack), 1);
    expect(state.ownedCount(BlockType.normalAttack), 2);
    // The detail follows the fused card to its new level.
    expect(find.text('通常攻撃 +1'), findsOneWidget);
  });

  testWidgets('each fusion level is its own card in the code list', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final state = GameState(
      inventory: List.filled(4, BlockType.normalAttack),
      files: [],
    );
    state.fuseType(BlockType.normalAttack); // +1, +0, +0
    await tester.pumpWidget(ProgrammableApp(state: state));
    await openTab(tester, 'コード一覧');
    // Two cards: 通常攻撃 +1 (x1) and 通常攻撃 +0 (x2).
    expect(find.text('通常攻撃'), findsNWidgets(2));
    expect(find.text('+1'), findsOneWidget);
    expect(find.text('x1'), findsOneWidget);
    expect(find.text('x2'), findsOneWidget);
  });

  testWidgets('owned blocks show their GB cost next to the name', (
    tester,
  ) async {
    final state = GameState(
      inventory: [BlockType.loop, BlockType.normalAttack],
      files: [],
    );
    final file = await openNewFile(tester, state);
    expect(file.blockIds, isEmpty);
    expect(find.text('${gb(BlockType.loop.costGb)}GB'), findsOneWidget);
    expect(find.text('${gb(BlockType.normalAttack.costGb)}GB'), findsOneWidget);
  });

  testWidgets('code view lines can be moved up/down and deleted', (
    tester,
  ) async {
    final state = GameState(
      inventory: [BlockType.normalAttack, BlockType.boost, BlockType.loop],
      files: [],
    );
    final file = await openNewFile(tester, state);
    await tester.tap(find.text('通常攻撃').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('増幅').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('コード'));
    await tester.pumpAndSettle();
    List<BlockType> order() => state.toProgram(file).blocks;
    expect(order(), [BlockType.normalAttack, BlockType.boost]);

    // First line can't go up, last line can't go down.
    final ups = find.byTooltip('行を上へ');
    final downs = find.byTooltip('行を下へ');
    expect(
      tester
          .widget<IconButton>(
            find
                .ancestor(of: ups.first, matching: find.byType(IconButton))
                .first,
          )
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<IconButton>(
            find
                .ancestor(of: downs.last, matching: find.byType(IconButton))
                .first,
          )
          .onPressed,
      isNull,
    );

    await tester.tap(downs.first);
    await tester.pumpAndSettle();
    expect(order(), [BlockType.boost, BlockType.normalAttack]);
    expect(find.textContaining('boost.next();'), findsOneWidget);

    await tester.tap(find.byTooltip('行を上へ').last);
    await tester.pumpAndSettle();
    expect(order(), [BlockType.normalAttack, BlockType.boost]);

    await tester.tap(find.byTooltip('行を削除').first);
    await tester.pumpAndSettle();
    expect(order(), [BlockType.boost]);
    expect(find.textContaining('attack('), findsNothing);
    expect(state.freeCount(BlockType.normalAttack), 1);
  });
}
