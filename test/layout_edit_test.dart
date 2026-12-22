import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/battle/dps.dart';
import 'package:programmable/battle/hardware.dart';
import 'package:programmable/battle/program.dart';
import 'package:programmable/game/catalog.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/main.dart';
import 'package:programmable/services/ad_service.dart' show adSlotHeight;
import 'package:programmable/services/services.dart';
import 'package:programmable/ui/battle_screen.dart';
import 'package:programmable/ui/home_shell.dart';
import 'package:programmable/ui/program_edit_screen.dart';
import 'package:programmable/ui/theme.dart';
import 'package:programmable/ui/widgets.dart' show Meter, cornerCurveGap;

void phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
}

Future<void> openEditor(WidgetTester tester, GameState state, SavedFile f) {
  return tester.pumpWidget(
    ServicesScope(
      services: AppServices(),
      child: GameScope(
        state: state,
        child: MaterialApp(
          theme: AppPalette.of(
            DesignTheme.terminal,
            AccentChoice.standard,
          ).toTheme(),
          home: BannerFrame(child: ProgramEditScreen(file: f)),
        ),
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
    testWidgets('keeps its space in the theme colour while ads show', (
      tester,
    ) async {
      phone(tester);
      final state = GameState();
      await tester.pumpWidget(ProgrammableApp(state: state));
      final slot = find.byKey(const Key('adSlot'));
      expect(slot, findsOneWidget);
      expect(tester.getSize(slot).height, greaterThanOrEqualTo(adSlotHeight));
      final box = tester.widget<ColoredBox>(slot);
      expect(box.color, AppPalette.of(state.design, state.accent).navBar);
      expect(find.byKey(const Key('adBanner')), findsOneWidget);
      // The tab bar sits right above the slot.
      expect(
        tester.getBottomLeft(find.byType(NavigationBar)).dy,
        tester.getTopLeft(slot).dy,
      );
    });

    testWidgets('after ad removal the slot and its frame are gone', (
      tester,
    ) async {
      phone(tester);
      final state = GameState()..setAdsRemoved(true);
      await tester.pumpWidget(ProgrammableApp(state: state));
      final slot = find.byKey(const Key('adSlot'));
      expect(find.byKey(const Key('adBanner')), findsNothing);
      expect(find.textContaining('広告枠'), findsNothing);
      // No safe-area inset on this phone, so nothing is left under the tab bar.
      expect(tester.getSize(slot).height, 0);
      expect(
        tester.getBottomLeft(find.byType(NavigationBar)).dy,
        tester.getTopLeft(slot).dy,
      );

      state.setAdsRemoved(false);
      await tester.pump();
      expect(find.byKey(const Key('adBanner')), findsOneWidget);
      expect(tester.getSize(slot).height, greaterThanOrEqualTo(adSlotHeight));
    });

    for (final inset in [0.0, 34.0]) {
      testWidgets('ad and tab bar clear the rounded corners (inset $inset)', (
        tester,
      ) async {
        phone(tester);
        tester.view.padding = FakeViewPadding(bottom: inset * 2.5);
        tester.view.viewPadding = FakeViewPadding(bottom: inset * 2.5);
        await tester.pumpWidget(ProgrammableApp(state: GameState()));
        final screen = tester.getSize(find.byType(BannerFrame)).height;
        final slot = tester.getRect(find.byKey(const Key('adSlot')));
        final ad = tester.getRect(find.byKey(const Key('adBanner')));
        final nav = tester.getRect(find.byType(NavigationBar));
        expect(slot.bottom, closeTo(screen, 0.5));
        // The tab bar sits right on the ad bar, with no gap of its own.
        expect(nav.bottom, closeTo(slot.top, 0.5));
        final gap = inset == 0 ? 0.0 : inset + cornerCurveGap;
        expect(screen - ad.bottom, greaterThanOrEqualTo(gap));
        expect(slot.height, greaterThanOrEqualTo(adSlotHeight + gap));
      });
    }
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
    Future<void> drag(
      WidgetTester tester,
      Finder from,
      Finder to, {
      bool longPress = false,
    }) async {
      final g = await tester.startGesture(tester.getCenter(from));
      if (longPress) await tester.pump(const Duration(milliseconds: 300));
      await g.moveBy(const Offset(0, -30));
      await tester.pump();
      await g.moveBy(const Offset(0, -30));
      await tester.pump();
      await g.moveTo(tester.getCenter(to));
      await tester.pump();
      await g.up();
      await tester.pumpAndSettle();
    }

    testWidgets('shows one row per SSD slot, the DPS and the ad space', (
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
      expect(find.byKey(const Key('adSlot')), findsOneWidget);
      // No code view, no hints, no up / down buttons.
      expect(find.text('コード'), findsNothing);
      expect(find.textContaining('実行順'), findsNothing);
      expect(find.textContaining('ドラッグ'), findsNothing);
      // Rename and delete sit at the right end, level with the title.
      final title = tester.getCenter(find.text(f.name));
      final pen = tester.getCenter(find.byTooltip('名前を変更'));
      final bin = tester.getCenter(find.byTooltip('ファイルを削除'));
      final width = tester.getSize(find.byType(ProgramEditScreen)).width;
      expect(pen.dx, greaterThan(title.dx));
      expect(bin.dx, greaterThan(pen.dx));
      expect(
        tester.getCenter(find.byTooltip('ヘルプ')).dx,
        greaterThan(width - 40),
      );
      expect(pen.dy, closeTo(title.dy, 1));
      expect(bin.dy, closeTo(title.dy, 1));
      // The owned blocks start right under the rows.
      final rows = tester.getRect(find.byKey(const Key('program-rows')));
      final owned = tester.getRect(find.byKey(const Key('owned-panel')));
      expect(owned.top, closeTo(rows.bottom, 1));
      expect(rows.height, closeTo(programRowHeight * 5 + 6 * 4, 1));
    });

    testWidgets('five rows show and the rest scroll', (tester) async {
      phone(tester);
      final state = GameState(hardware: const Hardware(ssdBlocks: 8));
      final f = state.createFile();
      await openEditor(tester, state, f);
      final rows = tester.getRect(find.byKey(const Key('program-rows')));
      expect(
        tester.getRect(find.byKey(const Key('slot-4'))).bottom,
        lessThanOrEqualTo(rows.bottom + 1),
      );
      final hidden = find.byKey(const Key('slot-7'));
      expect(
        hidden.evaluate().isEmpty ||
            tester.getRect(hidden).top >= rows.bottom - 1,
        isTrue,
      );
      await tester.drag(
        find.byKey(const Key('program-rows')),
        const Offset(0, -300),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('slot-7')), findsOneWidget);
    });

    for (final ssd in [4, 8]) {
      testWidgets('owned chips sit in rows and columns (SSD $ssd)', (
        tester,
      ) async {
        // An iPhone 15 sized screen, under a banner ad.
        tester.view.physicalSize = const Size(1179, 2556);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        final state = GameState(
          hardware: Hardware(ssdBlocks: ssd),
          inventory: withSpares,
        );
        final f = state.createFile();
        await openEditor(tester, state, f);
        final chips = find.descendant(
          of: find.byKey(const Key('owned-blocks')),
          matching: find.byWidgetPredicate(
            (w) => w is Draggable && '${w.key}'.contains('owned-'),
          ),
        );
        final rects = [
          for (final e in chips.evaluate())
            tester.getRect(find.byWidget(e.widget)),
        ];
        expect(
          {for (final r in rects) r.top.round()}.length,
          greaterThanOrEqualTo(2),
        );
        expect({for (final r in rects) r.left.round()}.length, greaterThan(1));
        // A chip stays a chip, not a bar across the whole screen.
        for (final r in rects) {
          expect(r.width, lessThan(200));
          expect(r.height, lessThan(60));
        }
      });
    }

    testWidgets('tapping a block shows its effect; tapping outside hides it', (
      tester,
    ) async {
      phone(tester);
      final state = GameState(inventory: withSpares);
      final f = state.createFile();
      state.addBlock(f, BlockType.boost);
      await openEditor(tester, state, f);
      // The placed row shows the effect itself (two lines at most).
      final desc = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const Key('slot-0')),
          matching: find.text(blockSummary(BlockType.boost)),
        ),
      );
      expect(desc.maxLines, 2);
      expect(desc.overflow, TextOverflow.ellipsis);

      await tester.tap(find.byKey(const Key('placed-0')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('block-detail')), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('block-detail')), findsNothing);
      expect(state.toProgram(f).blocks, [BlockType.boost]);
    });

    testWidgets('dragging owned blocks onto rows places them', (tester) async {
      phone(tester);
      final state = GameState(inventory: withSpares);
      final f = state.createFile();
      state.addBlock(f, BlockType.normalAttack);
      await openEditor(tester, state, f);

      // Onto an empty row: goes at the end.
      await drag(
        tester,
        find.byKey(const Key('owned-clockUp-0')),
        find.byKey(const Key('slot-2')),
      );
      expect(state.toProgram(f).blocks, [
        BlockType.normalAttack,
        BlockType.clockUp,
      ]);
      // Onto a placed block: goes in its place, the rest move down.
      await drag(
        tester,
        find.byKey(const Key('owned-boost-0')),
        find.byKey(const Key('slot-0')),
      );
      expect(state.toProgram(f).blocks, [
        BlockType.boost,
        BlockType.normalAttack,
        BlockType.clockUp,
      ]);
    });

    testWidgets('placed blocks move by drag and come off by drag or X', (
      tester,
    ) async {
      phone(tester);
      final state = GameState(inventory: withSpares);
      final f = state.createFile();
      state.addBlock(f, BlockType.normalAttack);
      state.addBlock(f, BlockType.boost);
      state.addBlock(f, BlockType.clockUp);
      await openEditor(tester, state, f);
      expect(find.byTooltip('上へ'), findsNothing);

      // Last block onto the first row.
      await drag(
        tester,
        find.byKey(const Key('placed-2')),
        find.byKey(const Key('slot-0')),
        longPress: true,
      );
      expect(state.toProgram(f).blocks, [
        BlockType.clockUp,
        BlockType.normalAttack,
        BlockType.boost,
      ]);
      // Out of the rows, onto the owned list: removed.
      await drag(
        tester,
        find.byKey(const Key('placed-0')),
        find.byKey(const Key('owned-panel')),
        longPress: true,
      );
      expect(state.toProgram(f).blocks, [
        BlockType.normalAttack,
        BlockType.boost,
      ]);
      expect(state.freeCount(BlockType.clockUp), 1);
      // The X button.
      await tester.tap(find.byTooltip('外す').first);
      await tester.pumpAndSettle();
      expect(state.toProgram(f).blocks, [BlockType.boost]);
    });

    group('holding a chip at the edge of the rows', () {
      Future<(GameState, SavedFile, Rect)> open(WidgetTester tester) async {
        phone(tester);
        final state = GameState(
          hardware: const Hardware(ssdBlocks: 10),
          inventory: [
            BlockType.boost,
            for (var i = 0; i < 9; i++) BlockType.normalAttack,
            BlockType.loop,
          ],
          files: [],
        );
        final f = state.createFile();
        state.addBlock(f, BlockType.boost);
        for (var i = 0; i < 8; i++) {
          state.addBlock(f, BlockType.normalAttack);
        }
        await openEditor(tester, state, f);
        return (
          state,
          f,
          tester.getRect(find.byKey(const Key('program-rows'))),
        );
      }

      Future<void> hold(WidgetTester tester, int ms) async {
        for (var t = 0; t < ms; t += 16) {
          await tester.pump(const Duration(milliseconds: 16));
        }
      }

      testWidgets('scrolls down to the last row and up again', (tester) async {
        final (state, f, rows) = await open(tester);
        final g = await tester.startGesture(
          tester.getCenter(find.byKey(const Key('placed-0'))),
        );
        await tester.pump(const Duration(milliseconds: 300));
        // The finger stays still at the bottom edge.
        await g.moveTo(Offset(rows.center.dx, rows.bottom - 8));
        await hold(tester, 3000);
        final last = tester.getRect(find.byKey(const Key('slot-9')));
        expect(last.bottom, lessThanOrEqualTo(rows.bottom + 7));
        // Dropped without another move: it lands on the row that is under
        // the finger now, which is an empty one, so it goes last.
        await g.up();
        await tester.pumpAndSettle();
        expect(state.toProgram(f).blocks.last, BlockType.boost);
        expect(f.blockIds, hasLength(9));

        // Back up from the bottom to the first row.
        final up = await tester.startGesture(
          tester.getCenter(find.byKey(const Key('placed-8'))),
        );
        await tester.pump(const Duration(milliseconds: 300));
        await up.moveTo(Offset(rows.center.dx, rows.top + 8));
        await hold(tester, 3000);
        await up.up();
        await tester.pumpAndSettle();
        expect(state.toProgram(f).blocks.first, BlockType.boost);
        expect(f.blockIds, hasLength(9));
      });

      testWidgets('scrolls for owned chips, and stops away from the edge', (
        tester,
      ) async {
        final (state, f, rows) = await open(tester);
        double offset() => tester
            .state<ScrollableState>(
              find
                  .descendant(
                    of: find.byKey(const Key('program-rows')),
                    matching: find.byType(Scrollable),
                  )
                  .first,
            )
            .position
            .pixels;
        final g = await tester.startGesture(
          tester.getCenter(find.byKey(const Key('owned-loop-0'))),
        );
        await g.moveBy(const Offset(0, -30));
        await tester.pump();
        await g.moveTo(Offset(rows.center.dx, rows.bottom - 8));
        await tester.pump();
        // Passing through the edge does not scroll.
        await hold(tester, 100);
        expect(offset(), 0);
        await hold(tester, 500);
        expect(offset(), greaterThan(0));
        await g.moveTo(rows.center);
        await tester.pump();
        final stopped = offset();
        await hold(tester, 500);
        expect(offset(), stopped);
        final row = ((rows.height / 2 + stopped) / (programRowHeight + 6))
            .floor();
        await g.up();
        await tester.pumpAndSettle();
        expect(state.toProgram(f).blocks[row], BlockType.loop);
      });

      testWidgets('a chip that was only lifted in the tray stays there', (
        tester,
      ) async {
        final (state, f, _) = await open(tester);
        final chip = find.byKey(const Key('owned-loop-0'));
        final g = await tester.startGesture(tester.getCenter(chip));
        await g.moveBy(const Offset(0, -20));
        await hold(tester, 1000);
        await g.up();
        await tester.pumpAndSettle();
        expect(f.blockIds, hasLength(9));
        expect(state.toProgram(f).blocks, isNot(contains(BlockType.loop)));
      });
    });

    // The held chip is drawn above the finger: with the chip at the bottom
    // edge, the finger is already below the rows.
    for (final from in ['placed-0', 'owned-loop-0']) {
      testWidgets('a finger just below the rows scrolls down ($from)', (
        tester,
      ) async {
        phone(tester);
        final state = GameState(
          hardware: const Hardware(ssdBlocks: 10),
          inventory: [
            BlockType.boost,
            for (var i = 0; i < 9; i++) BlockType.normalAttack,
            BlockType.loop,
          ],
          files: [],
        );
        final f = state.createFile();
        state.addBlock(f, BlockType.boost);
        for (var i = 0; i < 7; i++) {
          state.addBlock(f, BlockType.normalAttack);
        }
        await openEditor(tester, state, f);
        final rows = tester.getRect(find.byKey(const Key('program-rows')));
        final moved = from == 'placed-0' ? BlockType.boost : BlockType.loop;
        final g = await tester.startGesture(
          tester.getCenter(find.byKey(Key(from))),
        );
        await tester.pump(const Duration(milliseconds: 300));
        await g.moveBy(const Offset(0, -30));
        await tester.pump();
        await g.moveTo(Offset(rows.center.dx, rows.bottom + 37));
        for (var t = 0; t < 3000; t += 16) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(
          tester.getRect(find.byKey(const Key('slot-9'))).bottom,
          lessThanOrEqualTo(rows.bottom + 7),
        );
        await g.up();
        await tester.pumpAndSettle();
        expect(state.toProgram(f).blocks.last, moved);
      });
    }

    group('undo and redo', () {
      IconButton button(WidgetTester tester, String key) =>
          tester.widget<IconButton>(find.byKey(Key(key)));
      Future<void> tap(WidgetTester tester, String key) async {
        await tester.tap(find.byKey(Key(key)));
        await tester.pumpAndSettle();
      }

      testWidgets('step through placing, moving and removing', (tester) async {
        phone(tester);
        final state = GameState(inventory: withSpares);
        final f = state.createFile();
        state.addBlock(f, BlockType.normalAttack);
        await openEditor(tester, state, f);
        expect(button(tester, 'edit-undo').onPressed, isNull);
        expect(button(tester, 'edit-redo').onPressed, isNull);

        final steps = [
          [...f.blockIds],
        ];
        await drag(
          tester,
          find.byKey(const Key('owned-boost-0')),
          find.byKey(const Key('slot-1')),
        );
        steps.add([...f.blockIds]);
        await drag(
          tester,
          find.byKey(const Key('placed-1')),
          find.byKey(const Key('slot-0')),
          longPress: true,
        );
        steps.add([...f.blockIds]);
        await tester.tap(find.byTooltip('外す').first);
        await tester.pumpAndSettle();
        steps.add([...f.blockIds]);
        expect(steps.map((s) => s.length), [1, 2, 2, 1]);

        for (final want in steps.reversed.skip(1)) {
          await tap(tester, 'edit-undo');
          expect(f.blockIds, want);
        }
        expect(button(tester, 'edit-undo').onPressed, isNull);
        for (final want in steps.skip(1)) {
          await tap(tester, 'edit-redo');
          expect(f.blockIds, want);
        }
        expect(button(tester, 'edit-redo').onPressed, isNull);

        // A new edit after an undo drops what could be redone.
        await tap(tester, 'edit-undo');
        await tester.tap(find.byTooltip('外す').last);
        await tester.pumpAndSettle();
        expect(button(tester, 'edit-redo').onPressed, isNull);
      });

      testWidgets('dropping a block back on its own row is not a step', (
        tester,
      ) async {
        phone(tester);
        final state = GameState(inventory: withSpares);
        final f = state.createFile();
        state.addBlock(f, BlockType.normalAttack);
        await openEditor(tester, state, f);
        await drag(
          tester,
          find.byKey(const Key('placed-0')),
          find.byKey(const Key('slot-0')),
          longPress: true,
        );
        expect(f.blockIds, hasLength(1));
        expect(button(tester, 'edit-undo').onPressed, isNull);
      });

      testWidgets(
        'undoing a chip that went over the RAM picks the file again',
        (tester) async {
          phone(tester);
          final state = GameState(
            inventory: [BlockType.heavyAttack, BlockType.boost, BlockType.loop],
            files: [],
          );
          final f = state.createFile();
          state.addBlock(f, BlockType.heavyAttack);
          state.addBlock(f, BlockType.boost);
          expect(state.selectProgram(f), isNull);
          await openEditor(tester, state, f);
          await drag(
            tester,
            find.byKey(const Key('owned-loop-0')),
            find.byKey(const Key('slot-3')),
          );
          expect(state.selectedProgram, isNull);
          await tap(tester, 'edit-undo');
          expect(state.selectedProgram, f);
        },
      );

      testWidgets('sit left of the SSD and RAM meters', (tester) async {
        phone(tester);
        final state = GameState();
        await openEditor(tester, state, state.createFile());
        final undo = tester.getRect(find.byKey(const Key('edit-undo')));
        final redo = tester.getRect(find.byKey(const Key('edit-redo')));
        final ssd = tester.getRect(find.byType(Meter).first);
        final ram = tester.getRect(find.byType(Meter).last);
        expect(undo.right, lessThan(redo.left));
        expect(redo.right, lessThan(ssd.left));
        expect(ssd.right, lessThan(ram.left));
      });
    });

    testWidgets('going over the RAM is allowed and shown in red', (
      tester,
    ) async {
      phone(tester);
      final state = GameState(
        inventory: [BlockType.heavyAttack, BlockType.boost, BlockType.loop],
        files: [],
      );
      final f = state.createFile();
      state.addBlock(f, BlockType.heavyAttack);
      state.addBlock(f, BlockType.boost);
      await openEditor(tester, state, f);
      final pal = AppPalette.of(DesignTheme.terminal, AccentChoice.standard);
      Color? ramColor() => tester
          .widget<Text>(find.byKey(const Key('ram-meter-value')))
          .style
          ?.color;
      expect(ramColor(), isNot(pal.danger));
      await drag(
        tester,
        find.byKey(const Key('owned-loop-0')),
        find.byKey(const Key('slot-3')),
      );
      expect(state.toProgram(f).blocks, hasLength(3));
      expect(state.isOverRam(f), isTrue);
      expect(ramColor(), pal.danger);
      expect(find.text('RAM超過のため実行できません'), findsOneWidget);
    });

    testWidgets('rename with the pen, delete with the bin', (tester) async {
      phone(tester);
      final state = GameState();
      final f = state.createFile();
      await openEditor(tester, state, f);
      await tester.tap(find.byTooltip('名前を変更'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('rename-field')), 'boss');
      await tester.tap(find.byKey(const Key('rename-ok')));
      await tester.pumpAndSettle();
      expect(f.name, 'boss.prg');
      expect(find.text('boss.prg'), findsOneWidget);
      await tester.tap(find.byTooltip('ファイルを削除'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm-delete')));
      await tester.pumpAndSettle();
      expect(state.files.contains(f), isFalse);
    });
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
