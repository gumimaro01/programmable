import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/game/catalog.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/main.dart';
import 'package:programmable/ui/chip_archive.dart';
import 'package:programmable/ui/duel.dart';
import 'package:programmable/ui/battle_screen.dart';
import 'package:programmable/battle/hardware.dart';
import 'package:programmable/battle/program.dart';

GameState stash() => GameState(
  files: [],
  inventory: [
    ...List.filled(6, BlockType.normalAttack),
    BlockType.jab,
    BlockType.heavyAttack,
  ],
);
void main() {
  const normal = BlockType.normalAttack;
  test('analysis takes every unused chip, leveled and last copies too', () {
    final game = stash();
    final f = game.createFile();
    game.addBlock(f, normal);
    game.inventory[1].level = 2;
    // Six copies: one in a file, one at +2, four free at +0.
    expect(game.analyzable(normal), 4);
    expect(game.analyzable(normal, 2), 1);
    expect(game.analyzeChips(normal, 5), false);
    expect(game.analyzeChips(normal, 4), true);
    expect(game.fragments(Rarity.c), 4);
    // A +2 chip took two more copies to make: three fragments.
    expect(game.analyzeChips(normal, 1, 2), true);
    expect(game.fragments(Rarity.c), 7);
    // The one in the file is kept.
    expect(game.toProgram(f).blocks, [normal]);
    expect(game.analyzable(normal), 0);
  });
  test('a chip analyzed down to zero stays in the archive', () {
    final game = stash();
    expect(game.analyzeChips(BlockType.jab, 1), true);
    expect(game.ownedCount(BlockType.jab), 0);
    expect(game.discovered(BlockType.jab), true);
    final loaded = GameState()..restore(game.toJson());
    expect(loaded.ownedCount(BlockType.jab), 0);
    expect(loaded.discovered(BlockType.jab), true);
    expect(loaded.discoveredCount, game.discoveredCount);
  });
  test('ZR can be analyzed from the first one on, UR never', () {
    final game = GameState(
      files: [],
      inventory: [BlockType.eclipse, BlockType.omegaCode],
    );
    expect(game.analyzable(BlockType.eclipse), 1);
    expect(game.analyzable(BlockType.omegaCode), 0);
    expect(game.analyzeChips(BlockType.omegaCode, 1), isFalse);
    expect(game.ownedCount(BlockType.omegaCode), 1);
  });
  testWidgets('the detail closes after analysis and on leaving the tab', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final game = stash();
    final f = game.createFile();
    game.addBlock(f, BlockType.heavyAttack);
    await t.pumpWidget(ProgrammableApp(state: game));
    final detail = find.byKey(const Key('analyze-chip'));
    Future<void> tap(Finder x) async {
      await t.tap(x);
      await t.pumpAndSettle();
    }

    await tap(find.text('チップ一覧'));
    await tap(find.byKey(const Key('chip-normalAttack-0')));
    await tap(detail);
    await tap(find.byKey(const Key('analyze-ok')));
    expect(game.ownedCount(normal), 5);
    expect(detail, findsNothing);
    // The last copy can go too, with a warning.
    await tap(find.byKey(const Key('chip-jab-0')));
    await tap(detail);
    expect(find.byKey(const Key('analyze-last')), findsOneWidget);
    await tap(find.byKey(const Key('analyze-ok')));
    expect(game.ownedCount(BlockType.jab), 0);
    // A chip in a program only explains why not.
    await tap(find.byKey(const Key('chip-heavyAttack-0')));
    await t.tap(detail);
    await t.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('使用中のチップは解析できません'), findsOneWidget);
    expect(find.byKey(const Key('analyze-ok')), findsNothing);
    await t.pumpAndSettle();
    expect(detail, findsOneWidget);
    await tap(find.byKey(const Key('tab-home')));
    await tap(find.byKey(const Key('tab-code')));
    expect(detail, findsNothing);
    await tap(find.byKey(const Key('chip-normalAttack-0')));
    await tap(find.text('図鑑'));
    // The analyzed chip is still registered.
    expect(find.byKey(const Key('registered-002')), findsOneWidget);
    await tap(find.byType(BackButton));
    expect(detail, findsNothing);
  });
  testWidgets('the chip order is kept after a restart', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final game = stash();
    await t.pumpWidget(ProgrammableApp(state: game));
    await t.tap(find.text('チップ一覧'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('block-sort')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('sort-costDesc')));
    await t.pumpAndSettle();
    expect(game.listSort, BlockSort.costDesc);
    expect(game.editorSort, BlockSort.standard);
    final loaded = GameState()..restore(game.toJson());
    expect(loaded.listSort, BlockSort.costDesc);
    expect(
      (GameState()..restore(GameState().toJson()..remove('settings'))).listSort,
      BlockSort.standard,
    );
  });
  test('fragments and discoveries migrate, transfer and cannot cross rarity or unlock new types', () {
    final game = stash();
    final old = game.toJson()
      ..remove('discovered')
      ..remove('fragments')
      ..['version'] = 2;
    game.restore(old);
    expect(game.discoveredCount, 3);
    expect(game.analyzeChips(normal, 5), true);
    final copy = GameState()..restore(game.toJson(forTransfer: true));
    expect(copy.duplicateChip(BlockType.rapidShot), false);
    expect(copy.duplicateChip(BlockType.heavyAttack), false);
    expect(copy.duplicateChip(BlockType.jab), true);
    expect(copy.ownedCount(BlockType.jab), 2);
    expect(copy.fragments(Rarity.c), 0);
    expect(copy.duplicateChip(BlockType.jab), false);
  });
  testWidgets('analysis and replication from archive', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final game = stash();
    await t.pumpWidget(ProgrammableApp(state: game));
    await t.tap(find.text('チップ一覧'));
    await t.pumpAndSettle();
    expect(
      find.descendant(of: find.byType(CategoryBar), matching: find.text('攻撃')),
      findsOneWidget,
    );
    await t.tap(find.byKey(const Key('chip-normalAttack-0')));
    await t.pumpAndSettle();
    await t.tap(find.text('解析'));
    await t.pumpAndSettle();
    await t.tap(find.text('最大'));
    await t.pumpAndSettle();
    await t.tap(find.text('6枚を解析'));
    await t.pumpAndSettle();
    expect(game.fragments(Rarity.c), 6);
    await t.tap(find.text('図鑑'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('unknown-003')), findsOneWidget);
    expect(find.text(BlockType.rapidShot.label), findsNothing);
    await t.tap(find.byKey(const Key('registered-002')));
    await t.pumpAndSettle();
    await t.tap(find.text('欠片5個で複製'));
    await t.pumpAndSettle();
    expect(game.ownedCount(BlockType.jab), 2);
  });
  testWidgets('home switches file and opposite drawer leaves board fixed', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final game = GameState(inventory: withSpares);
    final f = game.createFile();
    game.addBlock(f, BlockType.boost);
    await t.pumpWidget(ProgrammableApp(state: game));
    await t.tap(find.byKey(const Key('home-program')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('run-1')));
    await t.pumpAndSettle();
    expect(game.selectedProgram, f);
    await t.tap(find.text('カスタマイズ'));
    await t.pumpAndSettle();
    for (final label in ['CPU 0.8x', 'RAM 4GB']) {
      final slot = find.text(label);
      final pos = t.getCenter(slot);
      await t.tap(slot);
      await t.pumpAndSettle();
      final drawer = t.getRect(find.byKey(const Key('equipment-tray')));
      expect(drawer.center.dx > 195, pos.dx < 195);
      expect(t.getCenter(slot), pos);
      await t.tap(find.byTooltip('閉じる'));
      await t.pumpAndSettle();
      expect(t.getCenter(slot), pos);
    }
  });

  testWidgets('shield and hostile effects appear only while active', (t) async {
    t.view.physicalSize = const Size(320, 580);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    for (final shield in [false, true]) {
      await t.pumpWidget(
        MaterialApp(
          home: BattleScreen(
            key: ValueKey(shield),
            hardware: const Hardware(),
            files: [
              ProgramFile('demo.prg', [
                if (shield) BlockType.firewall,
                BlockType.jab,
              ]),
            ],
            startFloor: 10,
          ),
        ),
      );
      for (int i = 0; i < 63; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      final stage = t.widget<Duel>(find.byType(Duel));
      expect(stage.shields > 0, shield);
      expect(
        find.byKey(const Key('received-effects')),
        shield ? findsNothing : findsOneWidget,
      );
      expect(find.textContaining('DMG'), findsNothing);
    }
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
