// The new stock after the first dive into 裏: when it comes in, the GPU slot
// and parts, the 究極 gacha, the 50 new chips and UR.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/balance.dart';
import 'package:programmable/battle/battle_engine.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/battle/hardware.dart';
import 'package:programmable/battle/program.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/game/parts.dart';
import 'package:programmable/main.dart';
import 'package:programmable/ui/chip_archive.dart';
import 'package:programmable/ui/chip_card.dart';
import 'package:programmable/ui/result_screen.dart';
import 'package:programmable/ui/unlock_notice.dart';

final newChips = BlockType.values.where((t) => t.expansion).toList();

GameState stocked({int gold = 0, List<BlockType> inventory = const []}) =>
    GameState(
      gold: gold,
      bestFloor: maxFloor,
      bestCleared: maxFloor,
      inventory: inventory,
      files: [],
      random: math.Random(3),
    )..recordRun(5, tower: Tower.reverse);

PartSpec spec(String id) => shopParts.firstWhere((p) => p.id == id);

BattleEngine engine(
  List<BlockType> blocks, {
  double gpuPower = 1,
  int startFloor = 100,
}) => BattleEngine(
  hardware: Hardware(ramGb: const [200], ssdBlocks: 40, gpuPower: gpuPower),
  files: [ProgramFile('t.prg', blocks)],
  startFloor: startFloor,
)..enemyHp = enemyHpForFloor(startFloor) ~/ 2;

List<int> damages(List<BattleEvent> events) => [
  for (final e in events)
    if (e.damage > 0) e.damage,
];

void main() {
  group('unlocking', () {
    test('nothing is on sale before the first dive into 裏', () {
      final s = GameState(
        gold: 1 << 30,
        bestFloor: maxFloor,
        bestCleared: maxFloor,
      );
      while (s.upgradeBoard() == null) {}
      expect(s.rig.board.level, 5);
      expect(s.mine(1, kind: GachaKind.ultimate), isNull);
      for (final p in shopParts) {
        expect(
          s.buyPartError(p) == null,
          !p.expansion && !s.isPartSoldOut(p),
          reason: p.id,
        );
      }
      expect(s.hasNewStock, isFalse);

      s.recordRun(1, tower: Tower.reverse);
      expect(s.hasNewStock, isTrue);
      expect(s.upgradeBoard(), isNull);
      expect(s.rig.board.slotsFor(PartKind.gpu), 1);
      expect(s.mine(1, kind: GachaKind.ultimate), hasLength(1));
    });

    test('the notice goes once seen, and stays gone after a restart', () {
      final s = stocked()..markNewStockSeen();
      expect(s.hasNewStock, isFalse);
      final l = GameState()..restore(s.toJson());
      expect(l.expansionUnlocked, isTrue);
      expect(l.hasNewStock, isFalse);
    });
  });

  group('parts', () {
    test('the GPU raises every hit, and is sold once', () {
      final s = stocked(gold: 1 << 40);
      while (s.upgradeBoard() == null) {}
      expect(s.buyPart(spec('psu_2700')), isNull);
      expect(
        s.fitPart(
          s.rig.spare(PartKind.psu).single,
          replacing: s.rig.fitted(PartKind.psu).single,
        ),
        isNull,
      );
      for (final id in ['gpu_1_2', 'gpu_2_0']) {
        expect(s.buyPart(spec(id)), isNull);
        expect(s.buyPart(spec(id)), isNotNull, reason: 'only once');
      }
      final [small, big] = s.rig.spare(PartKind.gpu);
      expect(s.fitPart(small), isNull);
      expect(s.hardware.gpuPower, 1.2);
      expect(s.fitPart(big), isNotNull, reason: 'one slot');
      expect(s.fitPart(big, replacing: small), isNull);
      expect(s.hardware.gpuPower, 2);

      final l = GameState()..restore(s.toJson());
      expect(l.rig.board.level, 6);
      expect(l.hardware.gpuPower, 2);
      // Unlike the other kinds, it can be taken out for good.
      expect(l.removePart(l.rig.fitted(PartKind.gpu).single), isNull);
      expect(l.hardware.gpuPower, 1);
    });

    test('a GPU says how much it multiplies attack power', () {
      expect(spec('gpu_1_2').label, 'GPU 攻撃力×1.2');
      expect(spec('gpu_2_0').detail, '攻撃力×2.0');
    });

    test('the biggest power supply runs the biggest parts', () {
      final rig = Rig(boardIndex: boardLevels.length - 1);
      void fit(String id, PartKind kind) {
        for (var i = 0; i < rig.board.slotsFor(kind); i++) {
          final error = rig.fit(
            rig.add(spec(id)),
            replacing: i == 0 ? rig.fitted(kind).firstOrNull : null,
          );
          expect(error, isNull, reason: id);
        }
      }

      fit('psu_2700', PartKind.psu);
      fit('cpu_3_5', PartKind.cpu);
      fit('ram_64', PartKind.ram);
      fit('ssd_26', PartKind.ssd);
      fit('gpu_2_0', PartKind.gpu);
      expect(rig.hardware.totalRamGb, 384);
      expect(rig.hardware.ssdBlocks, 78);
    });
  });

  group('chips', () {
    test('50 new ones, all SSR or better, up to UR', () {
      expect(newChips, hasLength(50));
      expect(newChips.every((t) => t.rarity.index >= Rarity.ssr.index), isTrue);
      expect(newChips.map((t) => t.rarity).toSet(), {
        Rarity.ssr,
        Rarity.lr,
        Rarity.xr,
        Rarity.zr,
        Rarity.ur,
      });
      expect(
        BlockType.values.map(chipGlyph).toSet(),
        hasLength(BlockType.values.length),
        reason: 'every chip has its own icon',
      );
    });

    test('only the 究極 gacha has them, from SR to ZR', () {
      expect(GachaKind.ultimate.price(1, GachaCurrency.gold), 100000);
      expect(GachaKind.ultimate.price(1, GachaCurrency.chip), 1);
      expect(GachaKind.ultimate.price(10, GachaCurrency.chip), 10);
      final s = stocked(gold: 1 << 50);
      final got = <GachaKind, Set<BlockType>>{
        for (final k in GachaKind.values)
          k: {
            for (var i = 0; i < 300; i++)
              ...s.mine(10, kind: k, currency: GachaCurrency.gold)!,
          },
      };
      expect(got[GachaKind.normal]!.where((t) => t.expansion), isEmpty);
      expect(got[GachaKind.rare]!.where((t) => t.expansion), isEmpty);
      final ultimate = got[GachaKind.ultimate]!;
      expect(
        ultimate,
        containsAll(newChips.where((t) => t.rarity != Rarity.ur)),
      );
      expect(ultimate.map((t) => t.rarity).toSet(), {
        Rarity.sr,
        Rarity.ssr,
        Rarity.lr,
        Rarity.xr,
        Rarity.zr,
      });
    });

    test('ZR can be analyzed and copied, and five fragments make a UR', () {
      const zr = BlockType.eclipse;
      final s = stocked(inventory: List.filled(6, zr));
      expect(s.analyzable(zr), 6);
      expect(s.analyzeChips(zr, 5), isTrue);
      expect(s.fragments(Rarity.zr), 5);
      final got = s.synthesize(Rarity.zr)!;
      expect(got.rarity, Rarity.ur);
      expect(s.fragments(Rarity.zr), 0);
      // UR is the end of the line.
      expect(s.analyzable(got), 0);
      expect(s.synthesize(Rarity.ur), isNull);
      expect(s.duplicateChip(got), isFalse);

      final copy = stocked(inventory: List.filled(6, zr))..analyzeChips(zr, 5);
      expect(copy.duplicateChip(zr), isTrue);
      expect(copy.ownedCount(zr), 2);
    });

    test('one metal pulls the 究極 gacha once', () {
      final s = stocked()..chips = 1;
      const kind = GachaKind.ultimate, metal = GachaCurrency.chip;
      expect(s.mine(10, kind: kind, currency: metal), isNull);
      expect(s.mine(1, kind: kind, currency: metal), hasLength(1));
      expect(s.chips, 0);
      expect(s.mine(1, kind: kind, currency: metal), isNull);
    });

    test('the 図鑑 grows with the stock; UR hides until found', () {
      final before = GameState(files: [], inventory: []);
      expect(before.archiveEntries, hasLength(117));
      final after = stocked();
      expect(after.archiveEntries, hasLength(166));
      expect(after.archiveEntries.map(after.archiveNo), [
        for (var i = 1; i <= 166; i++) i,
      ]);
      final found = stocked(inventory: [BlockType.omegaCode]);
      expect(found.archiveEntries, hasLength(167));
      expect(found.archiveNo(BlockType.omegaCode), greaterThan(166));
    });
  });

  group('effects', () {
    test('Ray Tracing counts the GPU twice', () {
      final power = BlockType.rayTracing.power;
      int hit(double gpu) =>
          damages(engine([BlockType.rayTracing], gpuPower: gpu).tick(.5))
              .single;
      expect(hit(1), power);
      expect(hit(2), power * 4);
      expect(
        damages(engine([BlockType.jab], gpuPower: 2).tick(.5)).single,
        BlockType.jab.power * 2,
      );
    });

    test('Barrier Code adds two shields, and Shield Bash hits for each', () {
      final e = engine([BlockType.barrierCode, BlockType.shieldBash]);
      e.tick(.5);
      expect(e.shields, 2);
      expect(damages(e.tick(.5)).single, BlockType.shieldBash.power * 3);
    });

    test('Thermal Runaway is strong on every third run', () {
      const t = BlockType.thermalRunaway;
      expect(damages(engine([t]).tick(3)), [
        t.power,
        t.power,
        t.power * 4,
        t.power,
        t.power,
        t.power * 4,
      ]);
    });

    test('Chainsaw gains more with every hit', () {
      final hits = engine([BlockType.chainsaw]).tick(.5);
      expect(hits.fold(0, (sum, x) => sum + x.hits), 5);
      expect(damages(hits), [12 + 16 + 19 + 23 + 24]);
    });
  });

  group('screens', () {
    void phone(WidgetTester tester) {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
    }

    testWidgets('the shop shows the notice and the new gacha', (tester) async {
      phone(tester);
      final s = stocked();
      await tester.pumpWidget(ProgrammableApp(state: s));
      await tester.tap(find.byKey(const Key('tab-shop')));
      await tester.pumpAndSettle();
      expect(find.textContaining('新商品が入荷しました'), findsOneWidget);
      await tester.tap(find.byKey(const Key('shop-ultimate')));
      await tester.pumpAndSettle();
      expect(find.text('ULTIMATE  /  CHIP DRAW'), findsOneWidget);
      expect(find.byKey(const Key('pull-gold-10')), findsOneWidget);
      expect(find.byKey(const Key('pull-chip-1')), findsOneWidget);
      expect(s.hasNewStock, isFalse);
      await tester.tap(find.byKey(const Key('mining-back')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('new-stock')), findsNothing);
    });

    testWidgets('the result says so after the first dive', (tester) async {
      phone(tester);
      await tester.pumpWidget(
        GameScope(
          state: stocked(),
          child: const MaterialApp(
            home: ResultScreen(
              floorReached: 1,
              state: BattleState.timeOver,
              hardware: Hardware(),
              files: [],
              tower: Tower.reverse,
              unlocks: [Unlock.newStock],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final notice = find.byKey(const Key('unlock-newStock'));
      expect(notice, findsOneWidget);
      for (final text in [
        'ショップに新商品が入荷しました',
        '新しいチップ 50種類',
        '攻撃力×1.2〜×2.0',
        'SR〜ZR、メタル1個でも1回',
      ]) {
        expect(
          find.descendant(of: notice, matching: find.text(text)),
          findsOneWidget,
          reason: text,
        );
      }
      await tester.tap(find.byKey(const Key('unlock-ok')));
      await tester.pumpAndSettle();
      expect(notice, findsNothing);
      expect(find.byType(ResultScreen), findsOneWidget);
    });

    testWidgets('the archive of a full collection scrolls to UR', (t) async {
      phone(t);
      await t.pumpWidget(
        GameScope(
          state: stocked(inventory: BlockType.values),
          child: const MaterialApp(home: ChipArchive()),
        ),
      );
      expect(find.text('170 / 170'), findsOneWidget);
      await t.scrollUntilVisible(find.byKey(const Key('registered-170')), 900);
      expect(t.takeException(), isNull);
    });
  });
}
