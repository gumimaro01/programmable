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
  test('before the new stock, ZR only comes from XR fragments', () {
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
    for (final t in secret) {
      expect(BlockType.archive, isNot(contains(t)));
    }
    for (final g in [GachaKind.normal, GachaKind.rare]) {
      expect(g.effectiveRates.containsKey(Rarity.zr), isFalse);
      expect(g.guaranteeRates.containsKey(Rarity.zr), isFalse);
    }
  });
  test('ZR goes by fragments from the first one found, UR from 裏 on', () {
    const zr = BlockType.eclipse;
    expect(
      GameState(files: [], inventory: [xr]).fragmentTiers,
      Rarity.publicTiers,
      reason: 'ZR is a secret until found',
    );
    final game = GameState(files: [], inventory: List.filled(11, zr));
    expect(game.fragmentTiers.last, Rarity.zr);
    expect(game.analyzeChips(zr, 10), isTrue);
    expect(game.fragments(Rarity.zr), 10);
    expect(game.duplicateChip(zr), isTrue);
    expect(game.ownedCount(zr), 2);
    expect(game.fragments(Rarity.zr), 5);

    expect(game.canSynthesize(Rarity.zr), isFalse);
    expect(game.synthesize(Rarity.zr), isNull);
    expect(game.fragments(Rarity.zr), 5, reason: 'nothing is spent');
    game.reverseBestFloor = 1;
    expect(game.canSynthesize(Rarity.zr), isTrue);
    expect(game.synthesize(Rarity.zr)!.rarity, Rarity.ur);
    expect(game.fragments(Rarity.zr), 0);
  });
  test('XR chips in hand are never spent, only their fragments', () {
    final game = GameState(files: [], inventory: List.filled(10, xr));
    expect(game.synthesize(Rarity.xr), isNull);
    expect(game.ownedCount(xr), 10);
    expect(game.analyzeChips(xr, 5), isTrue);
    expect(game.synthesize(Rarity.xr)!.rarity, Rarity.zr);
    expect(game.ownedCount(xr), 5);
    expect(game.synthesize(Rarity.xr), isNull);
    expect(game.ownedCount(xr), 5);
  });
  testWidgets('XR fragments: cancel, animation and black icon on a narrow '
      'screen, with no chips to pick', (t) async {
    t.view.physicalSize = const Size(320, 650);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final game = GameState(files: [], inventory: List.filled(10, xr))
      ..analyzeChips(xr, 5);
    await t.pumpWidget(
      GameScope(
        state: game,
        child: const MaterialApp(home: SynthesisScreen()),
      ),
    );
    expect(find.text(xr.label), findsNothing);
    expect(find.textContaining('枚選択'), findsNothing);
    // ZR is a secret here, and has no row of its own yet.
    expect(find.text('???'), findsOneWidget);
    expect(find.text('ZR'), findsNothing);
    final start = find.byKey(const Key('combine-xr'));
    await t.ensureVisible(start);
    await t.tap(start);
    await t.pumpAndSettle();
    expect(find.textContaining('XRの欠片を5個消費します'), findsOneWidget);
    expect(find.textContaining('？？？のチップ'), findsOneWidget);
    await t.tap(find.text('キャンセル'));
    await t.pumpAndSettle();
    expect(game.fragments(Rarity.xr), 5);
    await t.tap(start);
    await t.pumpAndSettle();
    await t.tap(find.text('合成する'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byType(ChipCard), findsNothing);
    expect(
      find.byWidgetPredicate(
        (w) => w is Icon && w.icon == Icons.diamond && w.size == 48,
      ),
      findsNWidgets(5),
    );
    await t.pump(const Duration(seconds: 2));
    final result = game.inventory.last.type;
    expect(result.secret, isTrue);
    expect(t.widget<Icon>(find.byIcon(chipGlyph(result))).color, Colors.black);
    await t.tap(find.text('閉じる'));
    await t.pumpAndSettle();
    expect(game.fragments(Rarity.xr), 0);
    expect(game.ownedCount(xr), 5);

    // The first ZR brings in its row; UR has to wait for 裏.
    expect(find.text('ZR'), findsNWidgets(2));
    expect(find.text('???'), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const Key('zr-fragments-note')), 80);
    expect(t.takeException(), isNull);
  });
  testWidgets('ZR fragments make a UR once the new stock is in', (t) async {
    t.view.physicalSize = const Size(320, 650);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    const zr = BlockType.eclipse;
    final game = GameState(files: [], inventory: List.filled(10, zr))
      ..reverseBestFloor = 1
      ..analyzeChips(zr, 5);
    await t.pumpWidget(
      GameScope(
        state: game,
        child: const MaterialApp(home: SynthesisScreen()),
      ),
    );
    expect(find.byKey(const Key('zr-fragments-note')), findsNothing);
    final start = find.byKey(const Key('combine-zr'));
    await t.ensureVisible(start);
    await t.tap(start);
    await t.pumpAndSettle();
    expect(find.textContaining('ZRの欠片を5個消費します'), findsOneWidget);
    expect(find.textContaining('URのチップ'), findsOneWidget);
    await t.tap(find.text('合成する'));
    await t.pumpAndSettle();
    expect(find.text('SECRET  /  UR'), findsOneWidget);
    await t.tap(find.text('閉じる'));
    await t.pumpAndSettle();
    expect(game.inventory.last.type.rarity, Rarity.ur);
    expect(game.fragments(Rarity.zr), 0);
    expect(game.ownedCount(zr), 5);
    expect(t.takeException(), isNull);
  });
  test('synthesizeMany makes them all or none', () {
    final game = GameState(files: [], inventory: List.filled(20, xr))
      ..analyzeChips(xr, 17);
    expect(game.synthesizable(Rarity.xr), 3);
    expect(game.synthesizeMany(Rarity.xr, 4), isNull);
    expect(game.synthesizeMany(Rarity.xr, 0), isNull);
    expect(game.fragments(Rarity.xr), 17);
    final got = game.synthesizeMany(Rarity.xr, 3)!;
    expect(got.map((b) => b.rarity), List.filled(3, Rarity.zr));
    expect(game.fragments(Rarity.xr), 2);
    expect(game.inventory.length, 3 + 3);
  });
  testWidgets('several are made at once, as many as picked', (t) async {
    t.view.physicalSize = const Size(320, 650);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    const c = BlockType.normalAttack;
    final game = GameState(files: [], inventory: List.filled(203, c))
      ..analyzeChips(c, 203);
    await t.pumpWidget(
      GameScope(
        state: game,
        child: const MaterialApp(home: SynthesisScreen()),
      ),
    );
    String? count() =>
        t.widget<Text>(find.byKey(const Key('combine-count'))).data;
    await t.tap(find.byKey(const Key('combine-c')));
    await t.pumpAndSettle();
    expect(count(), '1 / 40 枚');
    await t.tap(find.byKey(const Key('combine-max')));
    await t.pump();
    expect(find.textContaining('Cの欠片を200個消費します'), findsOneWidget);
    await t.tap(find.byKey(const Key('combine-minus')));
    await t.pump();
    expect(count(), '39 / 40 枚');
    await t.tap(find.byKey(const Key('combine-ok')));
    await t.pumpAndSettle();
    expect(find.text('39枚獲得'), findsOneWidget);
    expect(find.byKey(const Key('synthesis-rewards')), findsOneWidget);
    expect(game.fragments(Rarity.c), 8);
    expect(game.inventory.length, 39);
    await t.tap(find.text('閉じる'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('synthesis-rewards')), findsNothing);
    expect(t.takeException(), isNull);
  });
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
