import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/main.dart';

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
    await openTab(tester, 'コード');
    expect(find.textContaining('所持'), findsWidgets);
    await openTab(tester, 'カスタマイズ');
    expect(find.text('パーツショップへ'), findsOneWidget);
    await openTab(tester, 'ガチャ');
    expect(find.text('排出率'), findsOneWidget);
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
    await openTab(tester, 'ガチャ');
    await tester.tap(find.text('1回 ${gachaSinglePrice}G'));
    await tester.pumpAndSettle();
    expect(find.textContaining('取得:'), findsOneWidget);
    expect(state.gold, 0);
  });

  testWidgets('parts shop buys an upgrade', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final state = GameState(gold: 5000);
    await tester.pumpWidget(ProgrammableApp(state: state));
    await openTab(tester, 'カスタマイズ');
    await tester.tap(find.text('パーツショップへ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('G 2,000'));
    await tester.pumpAndSettle();
    expect(state.hardware.ssdSlots, 6);
    expect(find.text('購入済み'), findsOneWidget);
  });
}
