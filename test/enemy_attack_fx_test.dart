// Boss attack effects: grander for big bosses, grandest for B1000.
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/balance.dart';
import 'package:programmable/ui/duel.dart';
import 'package:programmable/ui/enemy_attack_fx.dart';

void main() {
  test('tiers: mid-boss, big boss, then B1000', () {
    expect(enemyAttackTierFor(10), EnemyAttackTier.enemy);
    expect(enemyAttackTierFor(90), EnemyAttackTier.enemy);
    expect(enemyAttackTierFor(100), EnemyAttackTier.boss);
    expect(enemyAttackTierFor(900), EnemyAttackTier.boss);
    expect(enemyAttackTierFor(maxFloor), EnemyAttackTier.finale);
  });

  test('grander attacks last longer but end before the next skill', () {
    final seconds = EnemyAttackTier.values.map(enemyAttackSeconds).toList();
    for (var i = 1; i < seconds.length; i++) {
      expect(seconds[i], greaterThan(seconds[i - 1]));
    }
    expect(seconds.last, lessThan(bossSkillInterval));
    expect(seconds.first, lessThan(midBossSkillInterval));
  });

  test('every tier, skill and outcome paints through its whole run', () {
    for (final tier in EnemyAttackTier.values) {
      for (final skill in [null, ...DisruptSkill.values]) {
        for (final blocked in [false, true]) {
          for (var k = 0.0; k <= 1; k += .05) {
            final recorder = ui.PictureRecorder();
            final fx = EnemyAttackFx(
              canvas: Canvas(recorder),
              size: const Size(400, 200),
              from: const Offset(300, 100),
              to: const Offset(80, 100),
              r: 40,
              k: k,
              tier: tier,
              time: k * 3,
              skill: skill,
              blocked: blocked,
              shieldRadius: 58,
            );
            fx.paint();
            expect(fx.shake.distance, lessThan(40 * .12));
            recorder.endRecording().dispose();
          }
        }
      }
    }
  });

  testWidgets('the arena draws a boss attack on every boss tier', (
    tester,
  ) async {
    for (final floor in [10, 100, maxFloor]) {
      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 400,
            height: 220,
            child: Duel(
              floor: floor,
              shields: 0,
              attacks: const [],
              rank: rankForFloor(floor),
              time: 1,
              hit: 0,
              damage: 0,
              chip: null,
              pulse: 0,
              counter: .4,
              counterSkill: DisruptSkill.corrupt,
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    }
  });
}
