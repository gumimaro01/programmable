import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/battle/hardware.dart';
import 'package:programmable/battle/program.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/main.dart';
import 'package:programmable/ui/battle_screen.dart';
import 'package:programmable/ui/chip_card.dart';
import 'package:programmable/ui/duel.dart';
import 'package:programmable/ui/synthesis.dart';

void main() {
  const xr = BlockType.gigaBreak;
  test(
    'five fragments promote one tier, persist and cannot be spent twice',
    () {
      for (final r in Rarity.publicTiers) {
        final t = BlockType.archive.firstWhere((b) => b.rarity == r);
        final game = GameState(files: [], inventory: List.filled(6, t));
        expect(game.analyzeChips(t, 4), isTrue);
        expect(game.synthesize(r), isNull);
        expect(game.fragments(r), 4);
        expect(game.analyzeChips(t, 1), isTrue);
        final got = game.synthesize(r)!;
        expect(got.rarity, r.next);
        expect(game.synthesize(r), isNull);
        final copy = GameState()..restore(game.toJson(forTransfer: true));
        expect(copy.ownedCount(got), 1);
        expect(copy.fragments(r), 0);
        expect(copy.discoveredCount, 2);
      }
    },
  );
  test('before the new stock, ZR is synthesis only and counts once per discovered type', () {
    final secret = BlockType.values
        .where((b) => b.secret && !b.expansion)
        .toList();
    expect(
      secret.map((b) => b.category),
      unorderedEquals(BlockCategory.values),
    );
    final game = GameState(inventory: [...secret, ...secret], files: []);
    expect(game.discoveredCount, 3);
    expect(game.archiveEntries, containsAll(secret));
    expect(game.synthesize(Rarity.zr), isNull);
    for (final t in secret) {
      expect(BlockType.archive, isNot(contains(t)));
      expect(game.analyzeChips(t, 1), isFalse);
      expect(game.duplicateChip(t), isFalse);
    }
    for (final g in [GachaKind.normal, GachaKind.rare]) {
      expect(g.effectiveRates.containsKey(Rarity.zr), isFalse);
      expect(g.guaranteeRates.containsKey(Rarity.zr), isFalse);
    }
  });
  test('XR consumption validates each ID, level and file before spending', () {
    final game = GameState(
      files: [],
      inventory: [...List.filled(6, xr), BlockType.timeExtend, BlockType.jab],
    );
    final file = game.createFile();
    game.addBlock(file, BlockType.timeExtend);
    game.inventory.first.level = 1;
    final ids = game.availableXR.map((b) => b.id).toList();
    expect(ids, hasLength(5));
    for (final bad in [
      ids.first,
      game.inventory.first.id,
      game.inventory.last.id,
      file.blockIds.first,
      -1,
    ]) {
      expect(
        game.synthesize(Rarity.xr, chipIds: [...ids.take(4), bad]),
        isNull,
      );
      expect(game.inventory, hasLength(8));
    }
    expect(game.synthesize(Rarity.xr, chipIds: ids)!.secret, isTrue);
    expect(game.inventory, hasLength(4));
    expect(game.toProgram(file).blocks, [BlockType.timeExtend]);
  });
  testWidgets(
    'XR selection, cancel, animation and black icon on narrow screen',
    (t) async {
      t.view.physicalSize = const Size(320, 650);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final game = GameState(files: [], inventory: List.filled(5, xr));
      await t.pumpWidget(
        GameScope(
          state: game,
          child: const MaterialApp(home: SynthesisScreen()),
        ),
      );
      final add = find.byKey(const Key('add-gigaBreak'));
      await t.scrollUntilVisible(add, 150);
      for (var i = 0; i < 5; i++) {
        await t.tap(add);
        await t.pump();
      }
      final start = find.textContaining('XRを合成');
      await t.ensureVisible(start);
      await t.tap(start);
      await t.pumpAndSettle();
      await t.tap(find.text('キャンセル'));
      await t.pumpAndSettle();
      expect(game.inventory, hasLength(5));
      await t.tap(start);
      await t.pumpAndSettle();
      await t.tap(find.text('合成する'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byType(ChipCard), findsNWidgets(5));
      await t.pump(const Duration(seconds: 2));
      final result = game.inventory.single.type;
      expect(result.secret, isTrue);
      expect(
        t.widget<Icon>(find.byIcon(chipGlyph(result))).color,
        Colors.black,
      );
      await t.tap(find.text('閉じる'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('list opens fragment selection and can synthesize from C', (
    t,
  ) async {
    final game = GameState(
      files: [],
      inventory: List.filled(6, BlockType.normalAttack),
    )..analyzeChips(BlockType.normalAttack, 5);
    await t.pumpWidget(ProgrammableApp(state: game));
    await t.tap(find.text('チップ一覧'));
    await t.pumpAndSettle();
    await t.tap(find.text('合成'));
    await t.pumpAndSettle();
    expect(find.text('所持欠片'), findsOneWidget);
    expect(find.text('ZR'), findsNothing);
    await t.tap(find.byKey(const Key('combine-c')));
    await t.pumpAndSettle();
    await t.tap(find.text('合成する'));
    await t.pumpAndSettle();
    expect(find.text('合成完了'), findsOneWidget);
    expect(game.inventory.last.type.rarity, Rarity.uc);
  });
  testWidgets(
    'defeat burst tracks the previous enemy without stopping the run',
    (t) async {
      await t.pumpWidget(
        MaterialApp(
          home: BattleScreen(
            hardware: const Hardware(ramGb: [8]),
            files: [
              ProgramFile('test', [xr]),
            ],
          ),
        ),
      );
      for (int i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      final duel = t.widget<Duel>(find.byType(Duel));
      expect(duel.floor, 2);
      expect(duel.defeated, 1);
      expect(duel.burst, greaterThan(0));
      await t.pump(const Duration(milliseconds: 380));
      expect(t.widget<Duel>(find.byType(Duel)).burst, 0);
    },
  );
}
