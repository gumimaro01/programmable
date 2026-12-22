import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/battle/hardware.dart';
import 'package:programmable/battle/program.dart';
import 'package:programmable/game/catalog.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/main.dart';
import 'package:programmable/ui/battle_screen.dart';
import 'package:programmable/ui/settings_screen.dart';
import 'package:programmable/ui/theme.dart';

void main() {
  group('design settings', () {
    test('the dark terminal design with its own accent is the default', () {
      final state = GameState();
      expect(state.design, DesignTheme.terminal);
      expect(state.accent, AccentChoice.standard);
      final p = AppPalette.of(state.design, state.accent);
      expect(p.dark, isTrue);
      expect(p.accent, const Color(0xFF39FF88));
    });

    test('an accent choice replaces the design accent', () {
      final p = AppPalette.of(DesignTheme.terminal, AccentChoice.pink);
      expect(p.accent, AccentChoice.pink.colorOn(dark: true));
      final light = AppPalette.of(DesignTheme.blueprint, AccentChoice.pink);
      expect(light.accent, AccentChoice.pink.colorOn(dark: false));
    });

    test('design and accent are saved and carried by a transfer', () {
      final state = GameState()
        ..setDesign(DesignTheme.blueprint)
        ..setAccent(AccentChoice.amber);
      final restored = GameState()..restore(state.toJson());
      expect(restored.design, DesignTheme.blueprint);
      expect(restored.accent, AccentChoice.amber);
      final moved = GameState()..restore(state.toJson(forTransfer: true));
      expect(moved.design, DesignTheme.blueprint);
      expect(moved.accent, AccentChoice.amber);
    });

    test('older saves without settings load the default design', () {
      final json = GameState().toJson()..remove('settings');
      final state = GameState()
        ..setDesign(DesignTheme.mono)
        ..restore(json);
      expect(state.design, DesignTheme.terminal);
    });

    testWidgets('picking a design and accent in settings restyles the app', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      final state = GameState();
      await tester.pumpWidget(ProgrammableApp(state: state));
      await tester.tap(find.byTooltip('設定'));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);

      await tester.tap(find.byKey(const Key('design-mono')));
      await tester.pumpAndSettle();
      expect(state.design, DesignTheme.mono);
      final context = tester.element(find.byType(SettingsScreen));
      expect(context.pal.design, DesignTheme.mono);
      expect(Theme.of(context).scaffoldBackgroundColor, Colors.white);

      await tester.tap(find.byKey(const Key('accent-cyan')));
      await tester.pumpAndSettle();
      expect(state.accent, AccentChoice.cyan);
      expect(
        tester.element(find.byType(SettingsScreen)).pal.accent,
        AccentChoice.cyan.colorOn(dark: false),
      );
    });
  });

  group('battle screen', () {
    Widget battle() => const MaterialApp(
      home: BattleScreen(
        hardware: Hardware(ramGb: [24], ssdBlocks: 10),
        files: [
          ProgramFile('t.prg', [BlockType.boost, BlockType.heavyAttack]),
        ],
      ),
    );

    testWidgets('speed and retreat stay at the bottom', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(battle());
      await tester.pump(const Duration(milliseconds: 50));
      final controls = tester.getRect(find.byKey(const Key('battle-controls')));
      final screen = tester.getRect(find.byType(BattleScreen));
      expect(controls.bottom, screen.bottom);
      expect(
        find.descendant(
          of: find.byKey(const Key('battle-controls')),
          matching: find.text('帰還'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('the blocks slide sideways and a tap shows the detail', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(battle());
      await tester.pump(const Duration(milliseconds: 50));
      final strip = tester.widget<ListView>(
        find.byKey(const Key('battle-blocks')),
      );
      expect(strip.scrollDirection, Axis.horizontal);
      expect(find.byKey(const Key('battle-block-0-0')), findsOneWidget);
      expect(find.byKey(const Key('battle-block-0-1')), findsOneWidget);

      await tester.tap(find.byKey(const Key('battle-block-0-1')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      // Allow the boost and heavy attack to run while inspecting the chip.
      for (var i = 0; i < 21; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('FLOOR B2 / B1000'), findsOneWidget);
      final detail = find.byKey(const Key('block-detail'));
      expect(detail, findsOneWidget);
      expect(
        find.descendant(
          of: detail,
          matching: find.text(blockDescription(BlockType.heavyAttack)),
        ),
        findsOneWidget,
      );
    });
  });
}
