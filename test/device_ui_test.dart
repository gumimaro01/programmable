import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/ui/chip_card.dart';
import 'package:programmable/ui/program_edit_screen.dart';
import 'package:programmable/services/services.dart';
import 'package:programmable/ui/chip_finish.dart';
import 'package:programmable/ui/hacking_screen.dart';
import 'package:programmable/ui/customize_screen.dart';
import 'package:programmable/ui/widgets.dart' show Meter;
import 'package:programmable/game/game_state.dart';
import 'package:programmable/game/parts.dart';

void main() {
  test('every chip has a distinct glyph, independent of its category', () {
    expect(
      BlockType.values.map((b) => chipGlyph(b).codePoint).toSet(),
      hasLength(BlockType.values.length),
    );
  });
  test('foil grows one tier per rarity starting at SR', () {
    expect(
      Rarity.values.map(sparkleTier),
      orderedEquals([0, 0, 0, 1, 2, 3, 4, 5, 6]),
    );
  });
  testWidgets('ten-pull uses the collection art and reveals each chip', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final chips = [
      for (final r in Rarity.publicTiers)
        BlockType.values.firstWhere((b) => b.rarity == r),
      BlockType.tweak,
      BlockType.virus,
      BlockType.boost,
    ];
    await t.pumpWidget(MaterialApp(home: HackingScreen(pulled: chips)));
    expect(find.byKey(const Key('mining-core')), findsOneWidget);
    await t.tap(find.byKey(const Key('hacking')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byIcon(Icons.lock_outline), findsWidgets);
    expect(find.byType(ChipCard), findsWidgets);
    await t.pumpAndSettle();
    for (final (i, b) in chips.indexed) {
      final card = find.byKey(Key('hacking-chip-$i'));
      expect(
        find.descendant(of: card, matching: find.byIcon(chipGlyph(b))),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.byType(ChipFinish)),
        b.rarity.index >= Rarity.sr.index ? findsOneWidget : findsNothing,
      );
      expect(
        t.getBottomLeft(card).dy,
        lessThan(t.getTopLeft(find.byKey(const Key('hacking-close'))).dy),
      );
    }
    expect(t.takeException(), isNull);
  });
  testWidgets(
    'power supply has its own bay outside the board on narrow screens',
    (t) async {
      t.view.physicalSize = const Size(320, 700);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final state = GameState();
      await t.pumpWidget(
        GameScope(
          state: state,
          child: const MaterialApp(home: Scaffold(body: CustomizeScreen())),
        ),
      );
      final board = find.byKey(const Key('system-board'));
      final power = find.byKey(const Key('power-bay'));
      expect(
        t.widget<Meter>(find.byType(Meter)).color,
        const Color(0xffffc772),
      );
      for (final kind in PartKind.values) {
        if (kind == PartKind.gpu) continue; // no slot on this HARD level
        final part = state.rig.fitted(kind).first;
        expect(
          find.descendant(
            of: kind == PartKind.psu ? power : board,
            matching: find.byKey(Key('slot-${kind.name}-${part.id}')),
          ),
          findsOneWidget,
        );
      }
      expect(t.getBottomLeft(board).dy, lessThan(t.getTopLeft(power).dy));
    },
  );

  testWidgets(
    'inserted cartridge shows its own glyph and disappears on removal',
    (t) async {
      final game = GameState();
      final file = game.files.first;
      await t.pumpWidget(
        ServicesScope(
          services: AppServices(),
          child: GameScope(
            state: game,
            child: MaterialApp(home: ProgramEditScreen(file: file)),
          ),
        ),
      );
      final last = file.blockIds.length - 1;
      final row = find.byKey(Key('slot-$last'));
      final icon = chipGlyph(game.block(file.blockIds.last).type);
      expect(
        find.descendant(of: row, matching: find.byIcon(icon)),
        findsOneWidget,
      );
      await t.tap(find.descendant(of: row, matching: find.byTooltip('外す')));
      await t.pumpAndSettle();
      expect(
        find.descendant(of: row, matching: find.byIcon(icon)),
        findsNothing,
      );
      expect(
        find.descendant(of: row, matching: find.text('空き')),
        findsOneWidget,
      );
    },
  );
}
