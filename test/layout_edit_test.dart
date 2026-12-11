import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/battle/dps.dart';
import 'package:programmable/battle/hardware.dart';
import 'package:programmable/battle/program.dart';
import 'package:programmable/game/catalog.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/main.dart';
import 'package:programmable/ui/battle_screen.dart';
import 'package:programmable/ui/home_shell.dart';
import 'package:programmable/ui/program_edit_screen.dart';
import 'package:programmable/ui/settings_screen.dart';
import 'package:programmable/ui/theme.dart';

void phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
}

Future<void> openEditor(WidgetTester tester, GameState state, SavedFile f) {
  return tester.pumpWidget(
    GameScope(
      state: state,
      child: MaterialApp(
        theme: AppPalette.of(
          DesignTheme.terminal,
          AccentChoice.standard,
        ).toTheme(),
        home: ProgramEditScreen(file: f),
      ),
    ),
  );
}

void main() {
  group('estimateDps', () {
    test('is 0 for an empty file', () {
      expect(estimateDps(const ProgramFile('e', [])), 0);
    });

    test('grows with more attacks and a faster CPU', () {
      const one = ProgramFile('a', [BlockType.normalAttack]);
      const two = ProgramFile('b', [
        BlockType.normalAttack,
        BlockType.heavyAttack,
      ]);
      final a = estimateDps(one);
      expect(a, greaterThan(0));
      expect(estimateDps(one, cpuSpeed: 2), greaterThan(a));
      expect(estimateDps(two), greaterThan(0));
    });
  });

  group('ad slot', () {
    for (final removed in [false, true]) {
      testWidgets('keeps its space in the theme colour (removed: $removed)', (
        tester,
      ) async {
        phone(tester);
        final state = GameState()..setAdsRemoved(removed);
        await tester.pumpWidget(ProgrammableApp(state: state));
        final slot = find.byKey(const Key('adSlot'));
        expect(slot, findsOneWidget);
        expect(tester.getSize(slot).height, greaterThanOrEqualTo(adSlotHeight));
        final box = tester.widget<ColoredBox>(slot);
        expect(box.color, AppPalette.of(state.design, state.accent).navBar);
        expect(
          find.byKey(const Key('adBanner')),
          removed ? findsNothing : findsOneWidget,
        );
        // The tab bar sits right above the slot either way.
        expect(
          tester.getBottomLeft(find.byType(NavigationBar)).dy,
          tester.getTopLeft(slot).dy,
        );
      });
    }

    testWidgets('test builds outline the empty slot after ad removal', (
      tester,
    ) async {
      phone(tester);
      final state = GameState()..setAdsRemoved(true);
      await tester.pumpWidget(ProgrammableApp(state: state));
      final outline = find.byKey(const Key('adSlotOutline'));
      expect(outline, findsOneWidget);
      expect(find.text('広告枠（広告除去中・テスト版のみ表示）'), findsOneWidget);
      final slot = tester.getRect(find.byKey(const Key('adSlot')));
      expect(slot.contains(tester.getCenter(outline)), isTrue);

      state.setAdsRemoved(false);
      await tester.pump();
      expect(outline, findsNothing);
      expect(find.byKey(const Key('adBanner')), findsOneWidget);
    });

    testWidgets('production builds leave the empty slot blank', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppPalette.of(
            DesignTheme.terminal,
            AccentChoice.standard,
          ).toTheme(),
          home: const Scaffold(
            bottomNavigationBar: AdSlot(showAd: false, devOutline: false),
          ),
        ),
      );
      expect(find.byKey(const Key('adSlotOutline')), findsNothing);
      expect(
        tester.getSize(find.byKey(const Key('adSlot'))).height,
        greaterThanOrEqualTo(adSlotHeight),
      );
    });

    testWidgets('the test-build switch in settings turns ad removal off', (
      tester,
    ) async {
      final state = GameState()..setAdsRemoved(true);
      await tester.pumpWidget(
        GameScope(
          state: state,
          child: MaterialApp(
            theme: AppPalette.of(
              DesignTheme.terminal,
              AccentChoice.standard,
            ).toTheme(),
            home: const SettingsScreen(),
          ),
        ),
      );
      final toggle = find.byKey(const Key('devAdsRemoved'));
      await tester.scrollUntilVisible(toggle, 200);
      await tester.tap(toggle);
      await tester.pump();
      expect(state.adsRemoved, isFalse);
      await tester.tap(toggle);
      await tester.pump();
      expect(state.adsRemoved, isTrue);
    });
  });

  testWidgets('battle: enemy HP sits right under the time bar', (tester) async {
    phone(tester);
    await tester.pumpWidget(
      const MaterialApp(
        home: BattleScreen(
          hardware: Hardware(),
          files: [
            ProgramFile('t.prg', [BlockType.normalAttack]),
          ],
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    final time = tester.getBottomLeft(find.text('残り時間')).dy;
    final hp = tester.getTopLeft(find.byKey(const Key('battle-hp'))).dy;
    final bar = tester.getTopLeft(find.byKey(const Key('disruption-bar'))).dy;
    expect(hp, greaterThan(time));
    expect(hp, lessThan(bar));
    expect(hp - time, lessThan(40));
  });

  group('program editor', () {
    testWidgets('shows one row per SSD slot and the estimated DPS', (
      tester,
    ) async {
      phone(tester);
      final state = GameState();
      final f = state.createFile();
      await openEditor(tester, state, f);
      final slots = state.hardware.ssdBlocks;
      for (var i = 0; i < slots; i++) {
        expect(find.byKey(Key('slot-$i')), findsOneWidget);
      }
      expect(find.text('空き'), findsNWidgets(slots));
      expect(find.byKey(const Key('estimated-dps')), findsOneWidget);
      expect(find.text('0.0'), findsOneWidget);

      await tester.tap(find.byKey(const Key('owned-normalAttack-0')));
      await tester.pumpAndSettle();
      expect(f.blockIds, hasLength(1));
      expect(find.text('空き'), findsNWidgets(slots - 1));
      final dps = tester.widget<Text>(find.byKey(const Key('estimated-dps')));
      expect(double.parse(dps.data!), greaterThan(0));
    });

    testWidgets('dragging a block onto a row places it there', (tester) async {
      phone(tester);
      final state = GameState();
      final f = state.createFile();
      state.addBlock(f, BlockType.normalAttack);
      await openEditor(tester, state, f);

      // Onto an empty row: goes at the end.
      Future<void> dragTo(String owned, Finder target) async {
        final from = tester.getCenter(find.byKey(Key(owned)));
        final to = tester.getCenter(target);
        final g = await tester.startGesture(from);
        await g.moveBy(const Offset(0, -30));
        await tester.pump();
        await g.moveBy(const Offset(0, -30));
        await tester.pump();
        await g.moveTo(to);
        await tester.pump();
        await g.up();
        await tester.pumpAndSettle();
      }

      await dragTo('owned-clockUp-0', find.byKey(const Key('slot-2')));
      expect(state.toProgram(f).blocks, [
        BlockType.normalAttack,
        BlockType.clockUp,
      ]);
      // Onto a placed block: goes in its place, the rest move down.
      await dragTo('owned-boost-0', find.byKey(const Key('slot-0')));
      expect(state.toProgram(f).blocks, [
        BlockType.boost,
        BlockType.normalAttack,
        BlockType.clockUp,
      ]);
    });

    testWidgets('holding a block shows its effect until let go', (
      tester,
    ) async {
      phone(tester);
      final state = GameState();
      final f = state.createFile();
      await openEditor(tester, state, f);
      final g = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('owned-boost-0'))),
      );
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byKey(const Key('block-detail')), findsOneWidget);
      expect(find.text(blockDescription(BlockType.boost)), findsOneWidget);
      await g.up();
      await tester.pump();
      expect(find.byKey(const Key('block-detail')), findsNothing);
      // A long press adds nothing.
      expect(f.blockIds, isEmpty);
    });
  });
}
