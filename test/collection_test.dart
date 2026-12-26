import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/game/parts.dart';
import 'package:programmable/ui/chip_archive.dart';

void main() {
  test('each discovered secret stays with its own category', () {
    final g = GameState(inventory: BlockType.values, files: []);
    expect(g.archiveEntries, hasLength(154));
    for (final c in BlockCategory.values) {
      final group = g.archiveEntries.where((t) => t.category == c);
      final start = g.archiveEntries.indexOf(group.first);
      expect(
        g.archiveEntries.skip(start).take(group.length),
        orderedEquals(group),
      );
      expect(group.last.secret, isTrue);
    }
  });
  test('archive numbers run in rarity order within each category', () {
    final entries = GameState(files: [], inventory: []).archiveEntries;
    expect(entries.map((t) => t.archiveNo()), [
      for (var i = 1; i <= entries.length; i++) i,
    ]);
    for (final c in BlockCategory.values) {
      final tiers = [
        for (final t in entries)
          if (t.category == c) t.rarity.index,
      ];
      expect(tiers, orderedEquals([...tiers]..sort()));
    }
    // Secrets are numbered after all of them.
    final secrets = BlockType.values.where((t) => t.secret && !t.expansion);
    expect(secrets.map((t) => t.archiveNo()), [102, 103, 104]);
  });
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
      expect(game.archiveEntries, unorderedEquals(BlockType.archive));
      final old = game.toJson()
        ..['version'] = 3
        ..['discovered'] = ['infinityCore'];
      game.restore(old);
      expect(game.archiveEntries.length, 102);
      expect(game.archiveEntries, contains(BlockType.infinityCore));
      expect(game.discoveredCount, 1);
    },
  );
  testWidgets(
    'undiscovered secrets leave no number, slot or duplicate action',
    (t) async {
      final game = GameState(files: [], inventory: [BlockType.eclipse]);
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
      await t.scrollUntilVisible(find.byKey(const Key('registered-102')), 420);
      await t.pumpAndSettle();
      await t.ensureVisible(find.byKey(const Key('registered-102')));
      await t.pumpAndSettle();
      expect(find.text('No.103'), findsNothing);
      expect(find.text('No.104'), findsNothing);
      expect(find.text('No.102'), findsOneWidget);
      await t.tap(find.byKey(const Key('registered-102')));
      await t.pumpAndSettle();
      expect(find.text('合成限定'), findsOneWidget);
      expect(find.text('欠片5個で複製'), findsNothing);
    },
  );
}
