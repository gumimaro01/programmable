import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/main.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/game/save_store.dart';
import 'package:programmable/game/parts.dart';
import 'package:programmable/ui/practice.dart';
import 'package:programmable/ui/guide.dart';
import 'package:programmable/ui/home_shell.dart';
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
      '$size first play requires actual targets through the first fight and rare gacha',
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
        expect(find.text('1 / 24'), findsOneWidget);
        // The tutorial does not dim the screen: only the frame and message.
        final backdrop = t.widget<ColoredBox>(
          find.descendant(
            of: find.byKey(const Key('guide-backdrop')),
            matching: find.byType(ColoredBox),
          ),
        );
        expect(backdrop.color, Colors.transparent);
        Future<void> lessons() async {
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
            'tab-shop',
            'shop-rare',
            'pull-chip-1',
            'hacking-close',
            'mining-back',
            'tab-code',
            'chip-tweak-0',
            'fuse-chip',
            'fuse-ok',
            'chip-tweak-0',
            'analyze-chip',
            'analyze-ok',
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
            if (id == 'fuse-ok') {
              // The guide leaves the fusion result alone until it is closed.
              expect(find.byKey(const Key('guide-focus')), findsNothing);
              await t.tap(find.byKey(const Key('fusion-result')));
              await t.pumpAndSettle();
            }
            expect(t.takeException(), isNull, reason: id);
          }
        }

        final owned = game.inventory.length;
        await lessons();
        // The end card names the chip from the rare gacha.
        expect(find.byKey(const Key('practice-prize')), findsOneWidget);
        // The end card: going through it again starts over at lesson 1.
        expect(find.text('チュートリアルはこれで終了です。'), findsOneWidget);
        expect(game.needsTutorial, isTrue);
        await t.tap(find.byKey(const Key('practice-replay')));
        await t.pumpAndSettle();
        expect(find.text('1 / 24'), findsOneWidget);
        expect(find.byKey(const Key('tab-customize')), findsOneWidget);
        // Finishing fades to black, then opens the home screen.
        await lessons();
        await t.tap(find.byKey(const Key('practice-complete')));
        await t.pump();
        await t.pump(const Duration(milliseconds: 350));
        final fade = t.widget<FadeTransition>(
          find.byKey(const Key('practice-fade')),
        );
        expect(fade.opacity.value, inInclusiveRange(0.3, 0.7));
        await t.pumpAndSettle();
        expect(find.byType(Practice), findsNothing);
        expect(find.byType(HomeShell), findsOneWidget);
        expect(game.needsTutorial, isFalse);
        expect(game.gold, startingGold);
        // Only the first pull's chip is kept, not the replay's.
        expect(game.inventory.length, owned + 1);
        expect(game.fragments(Rarity.c), 0);
        expect(game.chips, 0);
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
  test('existing top power supplies use 1100W', () {
    final g = GameState(gold: 120000);
    g.buyPart(partCatalog['psu_380']!);
    g.fitPart(
      g.rig.spare(PartKind.psu).single,
      replacing: g.rig.fitted(PartKind.psu).single,
    );
    expect((GameState()..restore(g.toJson())).powerLimit, 1100);
  });
  testWidgets('settings starts the tutorial on practice data', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final game = GameState();
    final owned = game.inventory.length;
    await t.pumpWidget(ProgrammableApp(state: game));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('設定'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.byKey(const Key('replay-tutorial')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.tap(find.byKey(const Key('replay-tutorial')));
    await t.pumpAndSettle();
    expect(find.byType(Practice), findsOneWidget);
    expect(find.text('1 / 24'), findsOneWidget);
    await t.tap(find.text('練習を終了'));
    await t.pumpAndSettle();
    expect(find.byType(Practice), findsNothing);
    expect(find.byKey(const Key('replay-tutorial')), findsOneWidget);
    expect(game.needsTutorial, isFalse);
    expect(game.inventory.length, owned);
  });
}
