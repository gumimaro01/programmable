import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/main.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/game/save_store.dart';
import 'package:programmable/game/parts.dart';
import 'package:programmable/ui/practice.dart';
import 'package:programmable/ui/guide.dart';
import 'package:programmable/ui/cyber_space.dart';

void main() {
  testWidgets('battle guide pauses the clock and explains the active effect', (
    t,
  ) async {
    final game = GameState(bestFloor: 11)..setStartFloor(10);
    game.removeBlockAt(
      game.files.first,
      2,
    ); // Keep 10F alive until its first skill.
    await t.pumpWidget(ProgrammableApp(state: game));
    await t.tap(find.byKey(const Key('dive')));
    // The battle clock starts once the dive into cyberspace has played.
    await t.pump();
    await t.pump(diveDuration);
    for (var i = 0; i < 44; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.tap(find.byTooltip('ヘルプ'));
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.textContaining('2秒間停止'), findsOneWidget);
    final before = t.widget<Text>(find.byKey(const Key('disruption-bar'))).data;
    await t.tap(find.text('次へ'));
    for (var i = 0; i < 25; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('フリーズ'), findsOneWidget);
    expect(
      t.widget<Text>(find.byKey(const Key('disruption-bar'))).data,
      before,
    );
    await t.tapAt(const Offset(3, 30));
    for (var i = 0; i < 23; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const Key('received-effects')), findsOneWidget);
    final status = t.getCenter(find.byKey(const Key('received-effects')));
    final arena = t.getRect(find.byKey(const Key('duel')));
    expect(status.dx, lessThan(arena.center.dx));
    expect(status.dy, greaterThan(arena.center.dy));
  });
  for (final size in [const Size(390, 844), const Size(320, 568)]) {
    testWidgets(
      '$size first play requires actual targets through the first fight and collection',
      (t) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final store = MemorySaveStore();
        final game = await loadGame(store);
        final autosave = GameAutosave(game, store);
        addTearDown(autosave.dispose);
        await t.pumpWidget(ProgrammableApp(state: game));
        await t.pumpAndSettle();
        expect(find.byType(Practice), findsOneWidget);
        await t.tapAt(const Offset(32, 210));
        await t.pumpAndSettle();
        expect(find.text('1 / 15'), findsOneWidget);
        // The tutorial does not dim the screen: only the frame and message.
        final backdrop = t.widget<ColoredBox>(
          find.descendant(
            of: find.byKey(const Key('guide-backdrop')),
            matching: find.byType(ColoredBox),
          ),
        );
        expect(backdrop.color, Colors.transparent);
        for (final id in [
          'tab-customize',
          'program-slot-0',
          'practice-file',
          'tab-program',
          'first-file',
          'menu-edit-code',
          'owned-normalAttack-0',
          'block-detail-action',
          'editor-back',
          'tab-home',
          'dive',
          'result-home',
          'tab-code',
          'chip-normalAttack-0',
          'training-detail',
        ]) {
          final target = find.byKey(Key(id));
          expect(target, findsOneWidget, reason: id);
          expect(
            find.byKey(const Key('guide-focus')),
            findsOneWidget,
            reason: id,
          );
          expect(
            t
                .getRect(find.byKey(const Key('guide-focus')))
                .contains(t.getCenter(target)),
            isTrue,
            reason: id,
          );
          await t.tap(target);
          await t.pumpAndSettle();
          expect(t.takeException(), isNull, reason: id);
        }
        expect(find.byType(Practice), findsNothing);
        expect(game.needsTutorial, isFalse);
        expect(game.gold, startingGold);
        expect(game.bestFloor, 0);
        await autosave.flush();
        expect((await loadGame(store)).needsTutorial, isFalse);
      },
    );
  }
  testWidgets(
    'daily bonus and dive visible, help closes outside and shop has no help',
    (t) async {
      t.view.physicalSize = const Size(320, 568);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(ProgrammableApp(state: GameState(files: [])));
      await t.pumpAndSettle();
      expect(t.widget<Text>(find.text('未セット')).style!.color, Colors.redAccent);
      expect(find.byKey(const Key('dailyBonus')).hitTestable(), findsOneWidget);
      expect(find.textContaining('実行できるファイル'), findsNothing);
      await t.tap(find.byTooltip('ヘルプ'));
      await t.pumpAndSettle();
      expect(find.byType(GuideLayer), findsOneWidget);
      await t.tapAt(const Offset(10, 100));
      await t.pumpAndSettle();
      expect(find.byType(GuideLayer), findsNothing);
      await t.tap(find.text('ショップ'));
      await t.pumpAndSettle();
      expect(find.byTooltip('ヘルプ'), findsNothing);
    },
  );
  testWidgets('replay in settings uses disposable practice data', (t) async {
    final game = GameState(gold: 1777, files: [], inventory: []);
    await t.pumpWidget(ProgrammableApp(state: game));
    await t.tap(find.byTooltip('設定'));
    await t.pumpAndSettle();
    final play = find.text('チュートリアルを始める');
    await t.scrollUntilVisible(
      play,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await t.tap(play);
    await t.pumpAndSettle();
    expect(find.text('1 / 15'), findsOneWidget);
    await t.tap(find.text('練習を終了'));
    await t.pumpAndSettle();
    expect(find.byType(Practice), findsNothing);
    expect(game.gold, 1777);
    expect(game.files, isEmpty);
    expect(game.inventory, isEmpty);
  });
  test('existing top power supplies use 1100W', () {
    final g = GameState(gold: 120000);
    g.buyPart(partCatalog['psu_380']!);
    g.fitPart(
      g.rig.spare(PartKind.psu).single,
      replacing: g.rig.fitted(PartKind.psu).single,
    );
    expect((GameState()..restore(g.toJson())).powerLimit, 1100);
  });
}
