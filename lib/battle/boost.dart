import 'dart:math' as math;

import 'blocks.dart';
import 'program.dart';

/// Bonuses that MOD blocks save up for the next attack or special block.
/// They add together: two of +100% are +200%.
class Boost {
  const Boost({this.power = 0, this.speed = 0, this.extraHits = 0});

  /// Nothing saved up.
  static const none = Boost();

  /// Power and processing speed (+1.0 = +100%).
  final double power;
  final double speed;

  /// How many times the block's own hits come on top of them.
  final int extraHits;

  bool get isEmpty => power == 0 && speed == 0 && extraHits == 0;

  /// What the block's own power, speed and hits are multiplied by.
  double get powerTimes => math.max(minPowerFactor, 1 + power);
  double get speedTimes => math.max(minSpeedFactor, 1 + speed);
  int get hitTimes => 1 + extraHits;

  Boost operator +(Boost o) => Boost(
    power: power + o.power,
    speed: speed + o.speed,
    extraHits: extraHits + o.extraHits,
  );
}

/// What one run of [b] at fusion [level] saves up while [combo] hits are
/// held. Only for the blocks that do ([BlockType.boostsNext]).
Boost boostOf(BlockType b, int level, int combo) => Boost(
  power: b.effect == BlockEffect.comboCharge
      ? math.min(b.capAt(level), b.perUnitAt(level) * combo)
      : b.powerBonusAt(level),
  speed: b.speedBonusAt(level),
  extraHits: b.extraHits,
);

/// The totals for the next attack or special block at one row of a program.
class RowBoost {
  const RowBoost({
    required this.added,
    required this.total,
    this.lands = false,
    this.upTo = false,
    this.carried = false,
  });

  /// What this row itself puts on top.
  final Boost added;

  /// Everything saved up once the row has run.
  final Boost total;

  /// Whether the row is the attack or special that gets the [total].
  final bool lands;

  /// Whether the power hangs on the combo (コンボチャージ). [total] then holds
  /// the most it can be.
  final bool upTo;

  /// Whether this is the first row to show what the round before left over,
  /// from blocks after the last attack of the program.
  final bool carried;

  /// The part of [total] worth showing here: what the row changed, and all of
  /// it on the attack that gets it.
  Boost get shown => lands ? total : added;
}

/// [RowBoost] of every row of [file], as from its second round on: a program
/// repeats, so what is left at the end counts for the first attack.
List<RowBoost> rowBoosts(ProgramFile file) {
  // Enough hits for any コンボチャージ to be full.
  const fullCombo = 1000000000;
  final rows = <RowBoost>[];
  var saved = Boost.none;
  var upTo = false;
  var carried = false;
  void round() {
    rows.clear();
    for (var i = 0; i < file.blocks.length; i++) {
      final at = file.effectiveIndex(i);
      final b = at == null ? null : file.blocks[at];
      var added = Boost.none;
      if (b != null && b.boostsNext) {
        added = boostOf(b, file.levelAt(at!), fullCombo);
        saved += added;
        upTo |= b.effect == BlockEffect.comboCharge;
      }
      final lands = b != null && b.isAction;
      final shows = !(lands ? saved : added).isEmpty;
      rows.add(
        RowBoost(
          added: added,
          total: saved,
          lands: lands,
          upTo: upTo,
          carried: carried && shows,
        ),
      );
      if (shows) carried = false;
      if (!lands) continue;
      saved = Boost.none;
      upTo = carried = false;
    }
  }

  round();
  // Without an attack nothing is ever used up: the first round will do.
  carried = !saved.isEmpty && rows.any((r) => r.lands);
  if (carried) round();
  return rows;
}
