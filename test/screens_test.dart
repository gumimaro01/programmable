import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/game/catalog.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/game/parts.dart';
import 'package:programmable/main.dart';
import 'package:programmable/services/services.dart';
import 'package:programmable/ui/code_list_screen.dart';
import 'package:programmable/ui/customize_screen.dart';
import 'package:programmable/ui/file_icons.dart';
import 'package:programmable/ui/hacking_screen.dart';
import 'package:programmable/ui/program_edit_screen.dart';

Future<void> openTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'one persistent banner under shop routes, including gacha results',
    (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final state = GameState(gold: 30000, bestFloor: 100);
      await tester.pumpWidget(ProgrammableApp(state: state));
      final banner = find.byKey(const Key('adBanner'));
      final element = tester.element(banner);
      await openTab(tester, 'ショップ');
      for (final title in ['パーツショップ', 'レアガチャ', 'ノーマルガチャ']) {
        await tester.tap(find.text(title));
        await tester.pumpAndSettle();
        expect(tester.element(banner), same(element));
        if (title == 'ノーマルガチャ') {
          await tester.tap(find.byKey(const Key('pull-gold-1')));
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('hacking-results')), findsOneWidget);
          expect(tester.element(banner), same(element));
          await tester.tap(find.byKey(const Key('hacking-close')));
          await tester.pumpAndSettle();
          state.setAdsRemoved(true);
          await tester.pumpAndSettle();
          expect(banner, findsNothing);
        }
        await tester.tap(find.byTooltip('戻る'));
        await tester.pumpAndSettle();
      }
    },
  );

  setUp(() {});

  testWidgets('tab bar switches between the five screens', (tester) async {
    await tester.pumpWidget(ProgrammableApp());
    await openTab(tester, 'プログラム');
    expect(find.text('＋ 新規プログラムファイル'), findsOneWidget);
    await openTab(tester, 'チップ一覧');
    expect(find.textContaining('所持'), findsWidgets);
    await openTab(tester, 'カスタマイズ');
    expect(find.text('HARD Lv1'), findsOneWidget);
    await openTab(tester, 'ショップ');
    expect(find.text('ノーマルガチャ'), findsOneWidget);
    expect(find.text('広告除去'), findsOneWidget);
    await openTab(tester, 'ホーム');
    expect(find.text('ダイブ開始（B1から）'), findsOneWidget);
  });

  testWidgets('create a file with a name, icon and colour, then add a block', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final state = GameState(inventory: withSpares);
    final before = state.files.length;
    await tester.pumpWidget(ProgrammableApp(state: state));
    await openTab(tester, 'プログラム');
    await tester.tap(find.text('＋ 新規プログラムファイル'));
    await tester.pumpAndSettle();
    // The name is required.
    await tester.tap(find.byKey(const Key('file-info-save')));
    await tester.pumpAndSettle();
    expect(find.text('名前を入力してください'), findsOneWidget);
    expect(state.files.length, before);

    await tester.enterText(find.byKey(const Key('file-name')), 'boss');
    await tester.enterText(find.byKey(const Key('file-note')), 'ボス用');
    await tester.tap(find.byKey(const Key('file-color-4')));
    await tester.tap(find.byKey(const Key('file-icon-bolt')));
    await tester.pump();
    expect(fileIcons, hasLength(109));
    await tester.tap(find.byKey(const Key('file-info-save')));
    await tester.pumpAndSettle();
    final file = state.files.last;
    expect(
      (file.name, file.note, file.icon, file.color),
      ('boss.prg', 'ボス用', 'bolt', 4),
    );
    // Straight into the editor, with the ad space under it.
    expect(find.text('boss.prg'), findsOneWidget);
    expect(find.byKey(const Key('adSlot')), findsOneWidget);
    expect(find.text('コード'), findsNothing); // no code view switch
    expect(find.textContaining('実行順'), findsNothing);

    // Tapping an owned block shows its effect; its button adds it.
    await tester.tap(find.byKey(const Key('owned-loop-0')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('block-detail')), findsOneWidget);
    await tester.tap(find.byKey(const Key('block-detail-action')));
    await tester.pumpAndSettle();
    expect(state.toProgram(file).blocks, [BlockType.loop]);
  });

  testWidgets('the program list is a 3-column grid with a menu per file', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final state = GameState();
    state.createFile(name: 'a');
    state.createFile(name: 'b');
    await tester.pumpWidget(ProgrammableApp(state: state));
    await openTab(tester, 'プログラム');
    expect(
      tester
          .widget<GridView>(find.byKey(const Key('file-grid')))
          .childrenDelegate,
      isNotNull,
    );
    final first = tester.getTopLeft(find.text(state.files[0].name));
    final second = tester.getTopLeft(find.text(state.files[1].name));
    expect(second.dy, first.dy); // side by side

    // ファイル情報編集 changes the name and icon colour.
    await tester.tap(find.text('a.prg'));
    await tester.pumpAndSettle();
    expect(find.text('コード編集'), findsOneWidget);
    expect(find.text('削除'), findsOneWidget);
    await tester.tap(find.text('ファイル情報編集'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('file-name')), 'z');
    await tester.tap(find.byKey(const Key('file-color-2')));
    await tester.tap(find.byKey(const Key('file-info-save')));
    await tester.pumpAndSettle();
    final f = state.files.firstWhere((f) => f.name == 'z.prg');
    expect(f.color, 2);

    // コード編集 opens the editor.
    await tester.tap(find.text('z.prg'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('コード編集'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('program-rows')), findsOneWidget);
    await tester.tap(find.byTooltip('戻る'));
    await tester.pumpAndSettle();

    // 複製 adds a copy right after the file.
    await tester.tap(find.text('z.prg'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('複製'));
    await tester.pumpAndSettle();
    expect(state.files[state.files.indexOf(f) + 1].name, 'z_2.prg');
    expect(find.text('z_2.prg'), findsOneWidget);
    expect(find.text('z_2.prg を作成しました'), findsOneWidget);

    // 削除 asks first.
    final count = state.files.length;
    await tester.tap(find.text('z.prg'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('削除'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-delete')));
    await tester.pumpAndSettle();
    expect(state.files.length, count - 1);
    expect(state.files.contains(f), isFalse);
  });

  testWidgets('mining a block shows it in the log', (tester) async {
    final state = GameState(gold: gachaSinglePrice);
    await tester.pumpWidget(ProgrammableApp(state: state));
    await openTab(tester, 'ショップ');
    await tester.tap(find.text('ノーマルガチャ'));
    await tester.pumpAndSettle();
    expect(find.text('ノーマルガチャの排出率'), findsOneWidget);
    await tester.tap(find.byKey(const Key('pull-gold-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('hacking-results')), findsOneWidget);
    await tester.tap(find.byKey(const Key('hacking-close')));
    await tester.pumpAndSettle();
    expect(find.textContaining('取得:'), findsOneWidget);
    expect(state.gold, 0);
  });

  testWidgets('the rare gacha is open from the start and spins with chips', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final state = GameState(chips: 12);
    await tester.pumpWidget(ProgrammableApp(state: state));
    await openTab(tester, 'ショップ');
    expect(find.textContaining('到達で解放'), findsNothing);
    await tester.tap(find.text('レアガチャ'));
    await tester.pumpAndSettle();
    expect(find.text('レアガチャ'), findsOneWidget);
    expect(find.text('レアガチャの排出率'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('pull-chip-10')),
        matching: find.byKey(const Key('metal-icon')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('pull-gold-1')),
        matching: find.byKey(const Key('gold-icon')),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('広告で'), findsNothing);
    final before = state.chips;
    final known = state.discoveredCount;
    await tester.tap(find.byKey(const Key('pull-chip-10')));
    await tester.pumpAndSettle();
    // One "new" for each chip the player never had, on its card and below
    // the gacha.
    final fresh = state.discoveredCount - known;
    expect(fresh, greaterThan(0));
    expect(find.byType(NewTag), findsNWidgets(fresh));
    await tester.tap(find.byKey(const Key('hacking-close')));
    await tester.pumpAndSettle();
    expect(state.chips, before - 10);
    expect(find.textContaining('取得:'), findsNWidgets(10));
    expect(find.textContaining('取得: [C]'), findsNothing);
    expect(find.textContaining(' new'), findsNWidgets(fresh));
  });

  testWidgets('buy a CPU in the shop and swap it in on customize', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final state = GameState(gold: 5000);
    await tester.pumpWidget(ProgrammableApp(state: state));
    await openTab(tester, 'ショップ');
    await tester.tap(find.text('パーツショップ'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('buy-cpu_1_2')),
        matching: find.byKey(const Key('gold-icon')),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('buy-cpu_1_2'))); // CPU 1.2x
    await tester.pumpAndSettle();
    expect(state.rig.spare(PartKind.cpu).length, 1);
    await tester.tap(find.byTooltip('戻る'));
    await tester.pumpAndSettle();
    await openTab(tester, 'カスタマイズ');
    expect(find.text('パーツショップへ'), findsNothing);
    await tester.tap(find.text('CPU 0.8x'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('CPU 1.2x').last);
    await tester.pumpAndSettle();
    expect(state.hardware.cpuSpeed, 1.2);
    await tester.scrollUntilVisible(
      find.text('1.2x'),
      -200,
      scrollable: find.descendant(
        of: find.byType(CustomizeScreen),
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.text('1.2x'), findsOneWidget);
  });

  Future<SavedFile> openNewFile(WidgetTester tester, GameState state) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final f = state.createFile();
    await tester.pumpWidget(
      ServicesScope(
        services: AppServices(),
        child: GameScope(
          state: state,
          child: MaterialApp(home: ProgramEditScreen(file: f)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return f;
  }

  testWidgets('bottom tab is labeled チップ一覧 and opens the code list', (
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
    await openTab(tester, 'チップ一覧');
    expect(find.text('チップ一覧'), findsNWidgets(2)); // tab + header
  });

  testWidgets('fusion from the code list gives a card +1', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final state = GameState(inventory: withSpares);
    await tester.pumpWidget(ProgrammableApp(state: state));
    await openTab(tester, 'チップ一覧');
    await tester.tap(find.text('通常攻撃'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('fuse-chip')));
    await tester.pumpAndSettle();
    // The preview shows the change; nothing is fused until it is confirmed.
    expect(find.byKey(const Key('fusion-preview')), findsOneWidget);
    expect(find.text('15'), findsOneWidget);
    expect(find.text('19'), findsOneWidget);
    await tester.tap(find.text('キャンセル'));
    await tester.pumpAndSettle();
    expect(state.bestLevel(BlockType.normalAttack), 0);
    expect(state.ownedCount(BlockType.normalAttack), 4);

    await tester.tap(find.byKey(const Key('fuse-chip')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('fuse-ok')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(state.bestLevel(BlockType.normalAttack), 1);
    expect(state.ownedCount(BlockType.normalAttack), 3);
    // A tap skips the animation, the next one closes the result.
    final result = find.byKey(const Key('fusion-result'));
    await tester.tap(result);
    await tester.pumpAndSettle();
    expect(find.text('強化成功'), findsOneWidget);
    expect(find.text('3枚'), findsOneWidget);
    await tester.tap(result);
    await tester.pumpAndSettle();
    expect(result, findsNothing);
    expect(find.byKey(const Key('fuse-chip')), findsNothing);
    expect(
      find.byKey(const Key('chip-normalAttack-1')).hitTestable(),
      findsOneWidget,
    );
  });

  testWidgets('the list scrolls to the fused chip, even from far away', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final state = GameState(
      inventory: [...BlockType.values, BlockType.boost, BlockType.boost],
      files: [],
    );
    // The raised copy is in a file, so 空きがあるものだけ would hide it.
    state.addBlock(state.createFile(), BlockType.boost);
    await tester.pumpWidget(ProgrammableApp(state: state));
    await openTab(tester, 'チップ一覧');
    await tester.tap(find.text('フィルタ'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('空きがあるものだけ'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    final list = find.descendant(
      of: find.byType(CodeListScreen),
      matching: find.byType(ListView),
    );
    final chip = find.byKey(const Key('chip-boost-0'));
    await tester.dragUntilVisible(chip, list, const Offset(0, -150));
    await tester.ensureVisible(chip);
    await tester.pumpAndSettle();
    await tester.tap(chip);
    await tester.pumpAndSettle();
    // Back to the top with the detail still open: the chip is not built.
    await tester.fling(list, const Offset(0, 3000), 9000);
    await tester.pumpAndSettle();
    expect(chip, findsNothing);
    await tester.ensureVisible(find.byKey(const Key('fuse-chip')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('fuse-chip')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('fuse-ok')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('fusion-result')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('chip-boost-1')).hitTestable(), findsOneWidget);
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
    await openTab(tester, 'チップ一覧');
    // Two cards: 通常攻撃 +1 (x1) and 通常攻撃 +0 (x2).
    expect(find.text('通常攻撃'), findsNWidgets(2));
    expect(find.text('強化+1'), findsOneWidget);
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
