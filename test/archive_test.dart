import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/main.dart';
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
  test('analysis protects equipped items, upgrades and last copies', () {
    final game = stash();
    final f = game.createFile();
    game.addBlock(f, normal);
    game.inventory[1].level = 1;
    expect(game.analyzable(normal), 4);
    expect(game.analyzeChips(normal, 5), false);
    expect(game.analyzeChips(normal, 4), true);
    expect(game.bestLevel(normal), 1);
    expect(game.toProgram(f).blocks, [normal]);
    expect(game.analyzeChips(BlockType.jab, 1), false);
    expect(game.fragments(Rarity.c), 4);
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
  test('all six attack patterns are reachable', () {
    final shown = {
      for (final b in BlockType.values.where((t) => t.isAction))
        for (int i = 0; i < 4; i++) attackStyle(b, i),
    };
    expect(shown, containsAll(AttackStyle.values));
  });
  testWidgets('analysis and replication from archive', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final game = stash();
    await t.pumpWidget(ProgrammableApp(state: game));
    await t.tap(find.text('チップ一覧'));
    await t.pumpAndSettle();
    expect(find.textContaining('ATK  /'), findsOneWidget);
    await t.tap(find.byKey(const Key('chip-normalAttack-0')));
    await t.pumpAndSettle();
    await t.tap(find.text('解析'));
    await t.pumpAndSettle();
    await t.tap(find.text('最大'));
    await t.pumpAndSettle();
    await t.tap(find.text('5枚を解析'));
    await t.pumpAndSettle();
    expect(game.fragments(Rarity.c), 5);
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
