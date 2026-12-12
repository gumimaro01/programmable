import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/game/parts.dart';
import 'package:programmable/game/save_store.dart';
import 'package:programmable/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Saves [s] through JSON text and loads it into a fresh state.
GameState roundTrip(GameState s) => GameState()
  ..restore(
    (jsonDecode(jsonEncode(s.toJson())) as Map).cast<String, Object?>(),
  );

void main() {
  test('a played game survives save and load', () {
    final s = GameState(gold: 100000, random: math.Random(1));
    s.mine(10);
    s.recordRun(37);
    s.buyPart(shopParts.firstWhere((p) => p.id == 'ram_2'));
    s.upgradeBoard();
    s.fitPart(s.rig.spare(PartKind.ram).single);
    final extra = s.createFile();
    s.renameFile(extra, 'sub');
    s.addBlock(extra, BlockType.boost);
    s.selectProgram(extra);

    final l = roundTrip(s);

    expect(l.gold, s.gold);
    expect(l.bestFloor, 37);
    expect(
      [for (final b in l.inventory) (b.id, b.type)],
      [for (final b in s.inventory) (b.id, b.type)],
    );
    expect([for (final f in l.files) f.name], ['main.prg', 'sub.prg']);
    expect(l.files.first.note, 'メイン火力');
    expect(l.files[1].blockIds, extra.blockIds);
    expect(l.rig.boardIndex, 1);
    expect(l.hardware.ramGb, [4, 2]);
    expect(l.powerUsed, s.powerUsed);
    expect(l.powerLimit, s.powerLimit);
    expect(l.selectedProgram?.name, 'sub.prg');
    expect(l.runFiles.length, 1);

    // New items after loading get fresh ids.
    final before = {for (final b in l.inventory) b.id};
    l.mine(1);
    expect(before.contains(l.inventory.last.id), isFalse);
    final partIds = {for (final p in l.rig.owned) p.id};
    l.buyPart(shopParts.first);
    expect(partIds.contains(l.rig.owned.last.id), isFalse);
  });

  test('a save from before power supplies gets one matching its HARD', () {
    final s = GameState(gold: 100000);
    for (var i = 0; i < 3; i++) {
      s.upgradeBoard();
    }
    final json = (jsonDecode(jsonEncode(s.toJson())) as Map)
        .cast<String, Object?>();
    final rig = (json['rig'] as Map).cast<String, Object?>();
    final owned = (rig['owned'] as List).cast<Map>();
    final psuIds = {
      for (final p in owned)
        if (p['kind'] == 'psu') p['id'],
    };
    rig['owned'] = [
      for (final p in owned)
        if (p['kind'] != 'psu')
          {...p..remove('power'), 'hardCost': 3, 'spec': 'old_${p['spec']}'},
    ];
    rig['fitted'] = [
      for (final id in rig['fitted'] as List)
        if (!psuIds.contains(id)) id,
    ];

    final l = GameState()..restore(json);

    expect(l.rig.boardIndex, 3);
    expect(l.powerLimit, 280);
    expect(l.powerUsed, 90); // three old parts of hard cost 3
  });

  test('the save format is versioned', () {
    expect(GameState().toJson()['version'], saveVersion);
    final newer = GameState().toJson()..['version'] = saveVersion + 1;
    expect(() => GameState().restore(newer), throwsFormatException);
  });

  test('unknown block types are dropped from inventory and files', () {
    final json = GameState().toJson();
    final blocks = (json['blocks'] as List).cast<Map<String, Object?>>();
    final mainIds = ((json['files'] as List).first as Map)['blocks'] as List;
    blocks.firstWhere((b) => b['id'] == mainIds.first)['type'] = 'removed';

    final l = GameState()..restore(json);
    expect(l.inventory.length, blocks.length - 1);
    expect(l.files.first.blockIds, mainIds.skip(1).toList());
  });

  test('reset goes back to a new game', () {
    final s = GameState(gold: 100000, random: math.Random(2));
    s.mine(10);
    s.recordRun(5);
    s.createFile();
    s.reset();
    expect(jsonEncode(s.toJson()), jsonEncode(GameState().toJson()));
  });

  group('storage', () {
    test('loadGame starts a new game when nothing is saved', () async {
      final s = await loadGame(MemorySaveStore());
      expect(s.gold, GameState().gold);
    });

    test('autosave writes every change and loadGame reads it back', () async {
      final store = MemorySaveStore();
      final s = await loadGame(store);
      final save = GameAutosave(s, store);
      s.recordRun(12);
      await save.flush();
      expect(store.data, isNotNull);

      final l = await loadGame(store);
      expect(l.bestFloor, 12);
      expect(l.gold, s.gold);
      save.dispose();
    });

    test('unreadable data starts a new game and is kept aside', () async {
      SharedPreferences.setMockInitialValues({PrefsSaveStore.key: '{not json'});
      final s = await loadGame(PrefsSaveStore());
      expect(s.bestFloor, 0);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(PrefsSaveStore.brokenKey), '{not json');
    });

    test('PrefsSaveStore writes, reads and clears', () async {
      SharedPreferences.setMockInitialValues({});
      final store = PrefsSaveStore();
      await store.write('x');
      expect(await store.read(), 'x');
      await store.clear();
      expect(await store.read(), isNull);
    });
  });

  testWidgets('home screen reset asks first, then resets', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final state = GameState(gold: 1234)..recordRun(9);
    await tester.pumpWidget(ProgrammableApp(state: state));
    await tester.tap(find.byTooltip('設定'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('セーブデータを消去（テスト用）'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('セーブデータを消去（テスト用）'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('キャンセル'));
    await tester.pumpAndSettle();
    expect(state.bestFloor, 9);

    await tester.tap(find.text('セーブデータを消去（テスト用）'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('消去する'));
    await tester.pumpAndSettle();
    expect(state.bestFloor, 0);
    expect(state.gold, GameState().gold);
  });

  test('startup still opens when device storage throws', () async {
    final (state, store) = await openGame(_ThrowingStore());
    expect(state.gold, GameState().gold);
    expect(store, isA<MemorySaveStore>());
  });

  test('startup still opens when device storage never answers', () async {
    final (state, store) = await openGame(
      _HangingStore(),
      timeout: const Duration(milliseconds: 10),
    );
    expect(state.gold, GameState().gold);
    expect(store, isA<MemorySaveStore>());
  });

  test('startup keeps using device storage when it works', () async {
    final saved = GameState(gold: 1234);
    final device = MemorySaveStore(jsonEncode(saved.toJson()));
    final (state, store) = await openGame(device);
    expect(state.gold, 1234);
    expect(store, same(device));
  });

  test('chips and boss clears survive save and load', () {
    final s = GameState()..recordFloorsCleared(200);
    final l = roundTrip(s);
    expect(l.chips, 2 * bossFirstClearChips);
    expect(l.bestCleared, 200);
    expect(l.recordFloorsCleared(200), 0);
  });

  test('older saves start with no chips and no unpaid boss clears', () {
    final json = GameState().toJson()
      ..remove('chips')
      ..remove('bestCleared')
      ..['version'] = 1
      ..['bestFloor'] = 350;
    final l = GameState()..restore(json);
    expect(l.chips, 0);
    expect(l.recordFloorsCleared(349), 0);
    expect(l.recordFloorsCleared(400), bossFirstClearChips);
  });

  test('v1 energy carries over as chips', () {
    final json = GameState().toJson()
      ..remove('chips')
      ..remove('ads')
      ..remove('adsRemoved')
      ..remove('transfer')
      ..['version'] = 1
      ..['energy'] = 15;
    final l = GameState()..restore(json);
    expect(l.chips, 15);
    expect(l.adsRemoved, isFalse);
    expect(l.pendingTransferId, isNull);
  });

  test('ad removal and the transfer lock survive save and load', () {
    final s = GameState()
      ..setAdsRemoved(true)
      ..beginTransfer('ABCD-EFGH-JKMN-PQRS');
    final l = roundTrip(s);
    expect(l.adsRemoved, isTrue);
    expect(l.pendingTransferId, 'ABCD-EFGH-JKMN-PQRS');
  });

  test('transfer data leaves out ad removal and the lock', () {
    final s = GameState()
      ..setAdsRemoved(true)
      ..beginTransfer('ABCD-EFGH-JKMN-PQRS');
    final json = s.toJson(forTransfer: true);
    expect(json.containsKey('adsRemoved'), isFalse);
    expect(json.containsKey('transfer'), isFalse);
  });
}

class _ThrowingStore implements SaveStore {
  @override
  Future<String?> read() async => throw StateError('SecurityError');
  @override
  Future<void> write(String data) async => throw StateError('SecurityError');
  @override
  Future<void> clear() async => throw StateError('SecurityError');
}

class _HangingStore implements SaveStore {
  @override
  Future<String?> read() => Completer<String?>().future;
  @override
  Future<void> write(String data) => Completer<void>().future;
  @override
  Future<void> clear() => Completer<void>().future;
}
