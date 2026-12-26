// No chip may be just a weaker copy of another one: against every chip of the
// same rarity and kind (攻撃 / 特殊 / 補助) that costs no more RAM, it has to
// be better at something.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/balance.dart';
import 'package:programmable/battle/battle_engine.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/battle/hardware.dart';
import 'package:programmable/battle/program.dart';

/// A moment in a battle in which chips are compared.
class Moment {
  const Moment(
    this.name, {
    this.floor = 1,
    this.hp = .6,
    this.first = false,
    this.timeLeft = 20,
    this.ramSticks = 3,
    this.chips = 6,
    this.combo = 5,
    this.earlierRuns = 1,
    this.extraHits = 0,
    this.enemyLasts = 60,
    this.shields = 0,
    this.gpuPower = 1,
  });

  final String name;
  final int floor;

  /// HP the enemy has left, as a share of its full HP.
  final double hp;

  /// Nothing has hit the enemy yet.
  final bool first;
  final double timeLeft;
  final int ramSticks;

  /// Chips in the program.
  final int chips;

  /// The combo held.
  final int combo;

  /// Earlier runs of the same chip on this floor.
  final int earlierRuns;

  /// Hits added by MODs, as a multiple of the chip's own.
  final int extraHits;

  /// Seconds until the enemy falls. Damage over time ends there.
  final double enemyLasts;

  /// ファイアウォール shields held.
  final int shields;
  final double gpuPower;
}

const moments = [
  Moment('plain'),
  Moment('+100% hits from MODs', extraHits: 1),
  Moment('+300% hits from MODs', extraHits: 3),
  Moment('fresh enemy', hp: 1, first: true, timeLeft: 30, earlierRuns: 0),
  Moment('enemy above 70% HP', hp: .8),
  Moment('enemy at 40% HP', hp: .4),
  Moment('enemy at 30% HP', hp: .3),
  Moment('mid-boss', floor: 10),
  Moment('big boss', floor: 100),
  Moment('last 10 seconds', timeLeft: 10),
  Moment('last 5 seconds', timeLeft: 5),
  Moment('deep floor', floor: 999),
  Moment('6 RAM sticks', ramSticks: 6),
  Moment('chip on its own', chips: 1, combo: 0, earlierRuns: 5),
  Moment('long program', chips: 16),
  Moment('program that fills the last HARD level', chips: 48),
  Moment('combo of 30', combo: 30),
  Moment('combo of 100', combo: 100),
  Moment('combo of 400', combo: 400),
  Moment('ran often on this floor', earlierRuns: 5),
  Moment('long boss fight', floor: 100, timeLeft: 12, earlierRuns: 8),
  Moment('enemy falls right away', enemyLasts: .5),
  Moment('3 shields up', shields: 3),
  Moment('with a GPU', gpuPower: 2),
];

/// Damage of one run of [b] at [m].
int damageAt(BlockType b, Moment m) {
  final comboHits = b.effect == BlockEffect.comboHits
      ? math.min(b.cap, m.combo / b.perUnit).floor()
      : 0;
  final hits = (b.hits + comboHits) * (1 + m.extraHits);
  if (b.effect == BlockEffect.virus) {
    final ticks = math.min(b.ticks, (m.enemyLasts / b.interval).floor());
    return (b.power * ticks * hits * m.gpuPower * (1 + comboBonusFor(m.combo)))
        .round();
  }
  final e = BattleEngine(
    hardware: Hardware(
      ramGb: List.filled(m.ramSticks, 200),
      ssdBlocks: m.chips,
      gpuPower: m.gpuPower,
    ),
    files: [ProgramFile('f', List.filled(m.chips, BlockType.jab))],
    startFloor: m.floor,
  );
  if (!m.first) e.tick(.5);
  e.enemyMaxHp = 1000000;
  e.enemyHp = (1000000 * m.hp).round();
  e.timeLeft = m.timeLeft;
  e.shields = m.shields;
  final run = ActionRun(
    block: b,
    viaLoop: false,
    powerFactor: 1,
    hits: hits,
    basePower: switch (b.effect) {
      BlockEffect.combo || BlockEffect.comboSpend =>
        b.power + math.min(b.cap, b.perUnit * m.combo).round(),
      BlockEffect.comboGate when m.combo >= b.threshold =>
        (b.power * b.mul).round(),
      BlockEffect.finale => b.power * m.chips,
      BlockEffect.stack =>
        b.power + math.min(b.cap, b.perUnit * m.earlierRuns).round(),
      BlockEffect.solo when m.chips <= b.threshold => (b.power * b.mul).round(),
      // The strong run comes round every few runs: its share of them.
      BlockEffect.cycle => (b.power * (b.ticks - 1 + b.mul) / b.ticks).round(),
      _ => b.power,
    },
  );
  // What is spent no longer raises the damage.
  final combo = b.effect == BlockEffect.comboSpend ? 0 : m.combo;
  final [first, ...others] = [
    for (var i = 0; i < hits; i++) (e..combo = combo + i).damageOf(run, i),
  ];
  final rest = others.fold(0, (a, d) => a + d);
  // Only the first of the hits lands on an enemy that nothing has hit yet.
  return b.effect == BlockEffect.firstStrike && m.first
      ? first + (rest / b.mul).round()
      : first + rest;
}

/// What is left of an attack after a kill goes on to the next enemy. Smaller
/// hits waste less of it.
int wasteOf(BlockType b) => switch (b) {
  BlockType(effect: BlockEffect.pierce) => 0,
  BlockType(hits: > 1) => b.power,
  _ => 1 << 30,
};

/// Whether attack [a] is better than [b] at anything.
bool attackBeats(BlockType a, BlockType b) =>
    wasteOf(a) < wasteOf(b) ||
    moments.any((m) => damageAt(a, m) > damageAt(b, m));

/// The same for MODs that change the next attack.
bool modBeats(BlockType a, BlockType b) =>
    a.powerBonus > b.powerBonus ||
    a.speedBonus > b.speedBonus ||
    a.extraHits > b.extraHits;

void main() {
  test('the moments cover bosses and normal floors', () {
    expect(rankForFloor(1), EnemyRank.normal);
    expect(rankForFloor(10), EnemyRank.midBoss);
    expect(rankForFloor(100), EnemyRank.boss);
    expect(rankForFloor(999), EnemyRank.normal);
  });

  test('the same RAM buys about the same plain damage', () {
    final plain = [
      for (final b in BlockType.values)
        if (b.isAction &&
            (b.effect == BlockEffect.none || b.effect == BlockEffect.pierce))
          b,
    ];
    for (final a in plain) {
      for (final b in plain) {
        if (a.category == b.category &&
            a.rarity.index >= b.rarity.index &&
            a.costGb >= b.costGb) {
          expect(
            a.power * a.hits,
            greaterThanOrEqualTo(b.power * b.hits * .9),
            reason: '${a.label}, ${b.label}',
          );
        }
      }
    }
  });

  test('no chip is just a weaker copy of another', () {
    final weaker = <String>[];
    for (final a in BlockType.values) {
      for (final b in BlockType.values) {
        if (a == b ||
            a.rarity != b.rarity ||
            a.category != b.category ||
            a.effectIsUnique ||
            b.effectIsUnique ||
            b.costGb > a.costGb) {
          continue;
        }
        if (!(a.isAction ? attackBeats(a, b) : modBeats(a, b))) {
          weaker.add('${a.label} < ${b.label}');
        }
      }
    }
    expect(weaker, isEmpty);
  });

  test('a rarer chip of the same cost is not weaker in every way', () {
    final weaker = <String>[];
    for (final a in BlockType.values) {
      for (final b in BlockType.values) {
        if (a.rarity.index <= b.rarity.index ||
            a.category != b.category ||
            a.effectIsUnique ||
            b.effectIsUnique ||
            b.costGb > a.costGb) {
          continue;
        }
        if (!(a.isAction ? attackBeats(a, b) : modBeats(a, b))) {
          weaker.add('${a.label} < ${b.label}');
        }
      }
    }
    expect(weaker, isEmpty);
  });
}

extension on BlockType {
  /// MODs that do something else than add a fixed bonus to the next attack
  /// (loops, shields, the combo, ...) can't be compared by numbers.
  bool get effectIsUnique => !isAction && effect != BlockEffect.none;
}
