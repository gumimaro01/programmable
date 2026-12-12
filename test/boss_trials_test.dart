import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/battle_engine.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/battle/hardware.dart';
import 'package:programmable/battle/program.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/game/parts.dart';
import 'package:programmable/main.dart';
import 'package:programmable/ui/chip_archive.dart';

void main() {
  test('model numbers follow performance within each family', () {
    for (final k in PartKind.values) {
      final models = shopParts.where((s) => s.kind == k).toList()
        ..sort((a, b) => a.value.compareTo(b.value));
      for (final (i, spec) in models.indexed) {
        expect(spec.model, endsWith(' Mrk-${i + 1}'));
      }
    }
    expect(cpu10.model, 'VORTEX Mrk-2');
  });
  test(
    'archive follows history including legacy discoveries, not inventory',
    () {
      final game = GameState(files: [], inventory: []);
      expect(game.archiveEntries, BlockType.archive);
      final old = game.toJson()
        ..['version'] = 3
        ..remove('trialBests')
        ..['discovered'] = ['infinityCore'];
      game.restore(old);
      expect(game.archiveEntries.length, 102);
      expect(game.archiveEntries.last, BlockType.infinityCore);
      expect(game.discoveredCount, 1);
      expect(game.totalStars, 0);
    },
  );
  testWidgets(
    'undiscovered secrets leave no number, slot or duplicate action',
    (t) async {
      final game = GameState(files: [], inventory: [BlockType.singularity]);
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        GameScope(
          state: game,
          child: const MaterialApp(home: ChipArchive()),
        ),
      );
      expect(find.text('1 / 102'), findsOneWidget);
      await t.scrollUntilVisible(find.byKey(const Key('registered-103')), 420);
      expect(find.text('No.102'), findsNothing);
      expect(find.text('No.104'), findsNothing);
      expect(find.text('No.103'), findsOneWidget);
      await t.tap(find.byKey(const Key('registered-103')));
      await t.pumpAndSettle();
      expect(find.text('合成限定'), findsOneWidget);
      expect(find.text('欠片5個で複製'), findsNothing);
    },
  );
  test('trial stops on killing blow, independent of frame step', () {
    for (final step in [.01, .4, 10.0]) {
      final engine = BattleEngine(
        hardware: const Hardware(ramGb: [8]),
        files: [
          ProgramFile('boss', [BlockType.eclipse]),
        ],
        startFloor: 10,
        singleFloor: true,
      );
      while (engine.state == BattleState.running) {
        engine.tick(step);
      }
      expect(engine.state, BattleState.cleared);
      expect(engine.floorsCleared, 10);
      expect(engine.totalTime, closeTo(.5, 1e-7));
    }
  });
  test('first stars pay once, best survives transfer and resets cleanly', () {
    final g = GameState(bestCleared: 50);
    expect(g.recordTrial(20, 1), 0);
    expect(g.recordTrial(100, 1), 0);
    expect(g.recordTrial(10, 0), 0);
    expect(g.recordTrial(10, 15001), 1);
    expect(g.recordTrial(10, 15000), 1);
    expect(g.recordTrial(10, 6000), 0);
    expect(g.trialBest(10), 6000);
    expect(g.recordTrial(10, 5000), 1);
    expect(g.recordTrial(50, 4900), 3);
    final copy = GameState()..restore(g.toJson(forTransfer: true));
    expect(copy.recordTrial(10, 9000), 0);
    expect(copy.trialBest(10), 5000);
    expect(copy.totalStars, 6);
    expect(copy.chips, 6);
    expect(copy.bestCleared, 50);
    copy.reset();
    expect(copy.totalStars, 0);
  });
  testWidgets(
    'home launches unlocked trial and replay never duplicates rewards',
    (t) async {
      t.view.physicalSize = const Size(320, 680);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final g = GameState(bestFloor: 11, bestCleared: 10);
      await t.pumpWidget(ProgrammableApp(state: g));
      final open = find.byKey(const Key('boss-trials'));
      await t.ensureVisible(open);
      await t.tap(open);
      await t.pumpAndSettle();
      expect(
        t.widget<InkWell>(find.byKey(const Key('trial-50'))).onTap,
        isNull,
      );
      await t.tap(find.byKey(const Key('trial-10')));
      for (int i = 0; i < 2; i++) {
        for (int j = 0; j < 90; j++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        expect(find.text('再挑戦'), findsOneWidget);
        expect(g.chips, 2);
        expect(g.gold, 3000);
        expect(g.bestFloor, 11);
        await t.tap(find.text(i == 0 ? '再挑戦' : '一覧へ'));
        await t.pump();
      }
      await t.pumpAndSettle();
      expect(find.textContaining('BEST'), findsOneWidget);
    },
  );
}
