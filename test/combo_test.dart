// The combo: every hit adds 1, each 20 of them raise all damage a little, and
// a new floor starts it over. Chips add to it, spend it or live off it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/audio/sound.dart';
import 'package:programmable/battle/balance.dart';
import 'package:programmable/battle/battle_engine.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/battle/hardware.dart';
import 'package:programmable/battle/program.dart';
import 'package:programmable/ui/battle_screen.dart';
import 'package:programmable/ui/combo_meter.dart';

const hw = Hardware(cpuSpeed: 1, ramGb: [500], ssdBlocks: 100);

/// A battle on an enemy that does not fall.
BattleEngine engine(
  List<BlockType> blocks, {
  int combo = 0,
  int level = 0,
  int floor = 1,
}) =>
    BattleEngine(
        hardware: hw,
        files: [
          ProgramFile('t', blocks, levels: List.filled(blocks.length, level)),
        ],
        startFloor: floor,
      )
      ..enemyMaxHp = 1000000000
      ..enemyHp = 600000000
      ..combo = combo;

/// Damage and hits of the last volley in [seconds].
(int, int) last(BattleEngine e, double seconds) {
  final hits = e.tick(seconds).where((x) => x.damage > 0);
  return (hits.last.damage, hits.last.hits);
}

void main() {
  group('rule', () {
    test('every 20 hits give +2%, up to +100%', () {
      for (final (combo, bonus) in [
        (0, 0.0),
        (19, 0.0),
        (20, .02),
        (39, .02),
        (40, .04),
        (100, .1),
        (1000, 1.0),
        (50000, 1.0),
      ]) {
        expect(comboBonusFor(combo), closeTo(bonus, 1e-9), reason: '$combo');
      }
    });

    test('each hit counts with the combo before it', () {
      final e = engine([BlockType.heavyAttack]);
      e.tick(.5 * 20);
      expect(e.combo, 20);
      // 40 x 1.02.
      expect(last(e, .5), (41, 1));
    });

    test('the same deck keeps about its damage: 60 hits add 6%', () {
      final e = engine([BlockType.heavyAttack]);
      final total = e.tick(30).fold(0, (sum, x) => sum + x.damage);
      expect(e.combo, 60);
      expect(total / (60 * 40), inInclusiveRange(1.01, 1.04));
    });

    test('damage over time adds to the combo too', () {
      final e = engine([BlockType.virus, BlockType.focus]);
      e.tick(1.5);
      expect(e.combo, 1);
    });

    test('a new floor starts it over', () {
      final e = BattleEngine(
        hardware: hw,
        files: const [
          ProgramFile('t', [BlockType.rapidShot]),
        ],
      );
      e.tick(.5);
      expect(e.combo, 3);
      e.enemyHp = 1;
      e.combo = 70;
      e.tick(.5);
      expect(e.floor, 2);
      // The two hits left after the kill are the first ones there.
      expect(e.combo, 2);
      expect(e.comboBonus, 0);
    });
  });

  group('attacks', () {
    test('combo chips grow with it, up to their limit', () {
      for (final b in BlockType.values) {
        if (b.effect != BlockEffect.combo) continue;
        final (few, _) = last(engine([b], combo: 10), .5);
        expect(few, closeTo((b.power + 10 * b.perUnit) * b.hits, b.hits));
        final full = b.power + b.cap;
        final (most, _) = last(engine([b], combo: 5000), .5);
        expect(most, closeTo(full * 2 * b.hits, b.hits * 2), reason: b.label);
      }
    });

    test('some spend it all', () {
      for (final b in [BlockType.comboBreak, BlockType.comboBurst]) {
        final e = engine([b], combo: 100);
        final (damage, _) = last(e, .5);
        expect(damage, (b.power + 100 * b.perUnit).round(), reason: b.label);
        expect(e.combo, 1);
      }
    });

    test('some are strong from a number of hits on', () {
      for (final b in BlockType.values) {
        if (b.effect != BlockEffect.comboGate) continue;
        final at = b.threshold.round();
        final bonus = 1 + comboBonusFor(at);
        final (before, _) = last(engine([b], combo: at - 1), .5);
        final (after, _) = last(engine([b], combo: at), .5);
        expect(before, (b.power * (1 + comboBonusFor(at - 1))).round());
        expect(after, (b.power * b.mul * bonus).round(), reason: b.label);
      }
    });

    test('some hit more often', () {
      for (final b in BlockType.values) {
        if (b.effect != BlockEffect.comboHits) continue;
        expect(last(engine([b], combo: 30), .5).$2, b.hits + 3);
        final most = b.hits + b.cap.round();
        expect(last(engine([b], combo: 9000), .5).$2, most, reason: b.label);
      }
    });

    test('Sync Attack gets more out of it', () {
      // +10% x5.
      final b = BlockType.syncAttack;
      expect(last(engine([b], combo: 100), .5).$1, (b.power * 1.5).round());
    });
  });

  group('support', () {
    test('Count Up and Combo Injection add to it at once', () {
      for (final b in [BlockType.countUp, BlockType.comboInject]) {
        final e = engine([b])..tick(.5);
        expect(e.combo, b.perUnit.round(), reason: b.label);
      }
    });

    test('Tempo Up makes every hit count more, until the next floor', () {
      final e = engine([BlockType.tempoUp, BlockType.rapidShot]);
      e.tick(1);
      expect(e.combo, 3 * 2);
      // It stops at its limit however often it runs.
      e.tick(9);
      expect(e.combo, 10 * 3 * 2);
      e.enemyHp = 1;
      e.tick(1);
      expect(e.floor, 2);
      expect(e.combo, 2);
    });

    test('Combo Drive raises the bonus, up to its limit', () {
      final e = engine([BlockType.comboDrive], combo: 100);
      e.tick(.5);
      expect(e.comboBonus, closeTo(.1 * 1.1, 1e-9));
      e.tick(20);
      expect(e.comboBonus, closeTo(.1 * 1.5, 1e-9));
    });

    test('Combo Keep takes a share to the next floor, once', () {
      final e = engine([
        for (var i = 0; i < 3; i++) BlockType.comboKeep,
        BlockType.jab,
      ], combo: 99);
      e.enemyHp = 1;
      e.tick(2);
      expect(e.floor, 2);
      expect(e.combo, 20);
    });

    test('Combo Charge and Fever Time grow with it', () {
      final charge = engine([
        BlockType.comboCharge,
        BlockType.heavyAttack,
      ], combo: 50);
      // +100%, and +4% from the combo itself.
      expect(last(charge, 1).$1, (40 * 2 * 1.04).round());

      final fever = engine([BlockType.fever, BlockType.jab], combo: 45);
      fever.tick(.5);
      expect(fever.runners.single.warmUp, closeTo(.1, 1e-9));
    });
  });

  group('on screen', () {
    test('milestones every 100 hits, and every 1000 from there', () {
      expect(comboMilestoneBefore(99), 0);
      expect(comboMilestoneBefore(100), 100);
      expect(comboMilestoneBefore(999), 900);
      expect(comboMilestoneBefore(1999), 1000);
      expect(comboMilestoneBefore(2000), 2000);
    });

    test('hits pop, steps and milestones sound', () {
      final show = ComboShow();
      expect(show.update(0, 0), isNull);
      expect(show.life, 0);
      expect(show.update(3, 0), isNull);
      expect((show.count, show.pop, show.life), (3, 1.0, 1.0));
      show.pass(1);
      expect(show.pop, 0);
      expect(show.life, 1);

      // One sound per step, higher and higher, then the milestone's.
      expect(show.update(21, .02), Sfx.comboUp1);
      expect(show.surge, 1);
      expect(show.update(25, .02), isNull);
      expect(show.update(41, .04), Sfx.comboUp2);
      expect(show.update(99, .08), Sfx.comboUp4);
      expect(show.banner, 1);
      expect(show.update(103, .1), Sfx.comboBig);
      expect((show.milestone, show.banner), (100, 0.0));
      expect(show.update(1000, 1), Sfx.comboMax);

      // It fades out on a new floor and starts from the bottom there.
      show.update(0, 0);
      expect(show.count, 1000);
      show.pass(ComboShow.fadeSeconds + .01);
      expect((show.count, show.life), (0, 0.0));
      expect(show.update(1, 0), isNull);
      expect(show.count, 1);
    });

    Future<void> battle(WidgetTester tester, {bool still = false}) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: still),
              child: const BattleScreen(
                hardware: Hardware(cpuSpeed: 3.5, ramGb: [100], ssdBlocks: 10),
                files: [
                  ProgramFile('t', [
                    BlockType.comboInject,
                    BlockType.comboInject,
                    BlockType.firewall,
                    BlockType.firewall,
                    BlockType.jab,
                  ]),
                ],
                startFloor: 900,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('the count, the bonus and a banner show in battle', (
      tester,
    ) async {
      await battle(tester);
      String text(String key) =>
          tester.widget<Text>(find.byKey(Key(key))).data!;
      expect(text('combo-count'), '0');
      expect(find.byKey(const Key('combo-banner')), findsNothing);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(text('combo-count'), '100');
      expect(text('combo-bonus'), 'ダメージ +10%');
      expect(find.byKey(const Key('combo-banner')), findsOneWidget);
      expect(Sound.instance.played, contains(Sfx.comboBig));
      for (var i = 0; i < 14; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.takeException(), isNull);
      // Leave before the time is up.
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('without animations only the numbers change', (tester) async {
      await battle(tester, still: true);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(
        tester.widget<Text>(find.byKey(const Key('combo-count'))).data,
        '100',
      );
      expect(find.byKey(const Key('combo-banner')), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
