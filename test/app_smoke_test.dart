import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/main.dart';
import 'package:programmable/services/ad_service.dart';
import 'package:programmable/services/services.dart';

void main() {
  testWidgets('dive from home, retreat, earn gold and return home', (
    tester,
  ) async {
    final state = GameState(gold: 0);
    await tester.pumpWidget(
      ProgrammableApp(
        state: state,
        services: AppServices(ads: StubAdService(autoComplete: true)),
      ),
    );
    await tester.tap(find.text('ダイブ開始（B1から）'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('FLOOR B1 / B1000'), findsOneWidget);
    // Fight until a floor is cleared; only cleared floors pay gold.
    for (
      var i = 0;
      i < 600 && find.text('FLOOR B1 / B1000').evaluate().isNotEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('FLOOR B1 / B1000'), findsNothing);
    // The FLOOR label changes once the ship has moved on to B2.
    expect(find.text('B2'), findsOneWidget);
    for (
      var i = 0;
      i < 100 && find.byKey(const Key('hit-value')).evaluate().isEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.byKey(const Key('hit-value')), findsOneWidget);
    expect(find.byKey(const Key('adBanner')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 560));
    expect(find.byKey(const Key('floor-flash')), findsNothing);
    await tester.tap(find.text('帰還'));
    await tester.pumpAndSettle();
    expect(find.text('RUN COMPLETE'), findsOneWidget);
    expect(find.text('獲得ゴールド'), findsOneWidget);
    expect(state.gold, greaterThan(0));
    // Watching an ad doubles the run's gold, once.
    final earned = state.gold;
    await tester.tap(find.text('広告を見て報酬2倍'));
    await tester.pumpAndSettle();
    expect(state.gold, earned * 2);
    expect(find.text('広告を見て報酬2倍'), findsNothing);
    await tester.tap(find.text('ホームへ'));
    await tester.pumpAndSettle();
    expect(find.text('ダイブ開始（B1から）'), findsOneWidget);
  });

  testWidgets('debug run still opens the old setup screen', (tester) async {
    await tester.pumpWidget(ProgrammableApp());
    expect(find.text('デバッグ実行'), findsNothing);
    await tester.tap(find.byTooltip('設定'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('デバッグ実行'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('デバッグ実行'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('バトル開始'), 150);
    expect(find.text('バトル開始'), findsOneWidget);
    expect(find.byType(FilledButton), findsWidgets);
  });
}
