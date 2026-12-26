import 'dart:math' as math;

import '../l10n/l10n.dart';
import 'blocks.dart';

/// Tunable numbers for the battle loop.
///
/// Values tagged `spec` come from the Notion spec. Values tagged
/// `PLACEHOLDER` are not specified yet and are guesses for the prototype.

/// Base processing time of one block at CPU 1.0x and weight 1 (spec: 0.5s).
const double baseBlockSeconds = 0.5;

/// Time limit per floor in seconds (spec example: 30s per floor).
/// The timer resets on every new floor (PLACEHOLDER interpretation).
const double floorTimeLimit = 30.0;

/// How a floor is shown to the player. The story goes underground, so
/// floors read as basement levels: B1, B2 … B1000.
/// The other sides mark their floors: 裏B1 … 裏B1000, 無限B1 …
String floorLabel(int floor, [Tower tower = Tower.front]) => switch (tower) {
  Tower.front => 'B$floor',
  Tower.reverse => tr('裏B$floor', 'Rev B$floor'),
  Tower.endless => tr('無限B$floor', 'End B$floor'),
};

/// The sides of cyberspace, each with its own records. Clearing B1000 of one
/// opens the next.
/// - 裏: the same 1000 floors with far tougher enemies
///   ([reverseHpMultiplierAt]), one more disruption skill, better rewards.
/// - 無限: no last floor. Enemies keep growing ([endlessHpGrowth]), and chips
///   can be fused past +[maxBlockLevel].
enum Tower {
  front('表'),
  reverse('裏'),
  endless('無限');

  const Tower(this._label);
  final String _label;
  String get label => trData(_label);

  /// The floor that ends it, or null when it never ends.
  int? get lastFloor => this == endless ? null : maxFloor;

  /// Whether [floor] is the one that ends it.
  bool isLast(int floor) => floor == lastFloor;

  /// The floor whose enemy and scenery are drawn on [floor]: 無限 goes round
  /// the 1000 floors again and again.
  int sceneFloor(int floor) =>
      this == endless && floor > 0 ? (floor - 1) % maxFloor + 1 : floor;
}

/// Highest floor of 表 and 裏 (spec: 1000).
const int maxFloor = 1000;

/// Start floors unlock in steps of this many floors.
const int startFloorStep = 10;

/// Floors a run can start from: 1F always, and each multiple of
/// [startFloorStep] once the player has gone past it (reached a higher floor).
List<int> startFloorOptionsFor(int bestFloor, [Tower tower = Tower.front]) {
  final last = tower.lastFloor ?? bestFloor;
  return [
    1,
    for (var f = startFloorStep; f < last && f < bestFloor; f += startFloorStep)
      f,
  ];
}

enum EnemyRank {
  normal(''),
  midBoss('中ボス'),
  boss('大ボス');

  const EnemyRank(this._label);
  final String _label;
  String get label => trData(_label);
}

/// Mid-boss every 10 floors, big boss every 100 floors (spec).
EnemyRank rankForFloor(int floor) {
  if (floor % 100 == 0) return EnemyRank.boss;
  if (floor % 10 == 0) return EnemyRank.midBoss;
  return EnemyRank.normal;
}

/// Enemy HP of a normal enemy on floor 1.
const double enemyHpBase = 60;

/// Extra HP that builds up over the first [enemyHpEarlyFloors] floors (+0 on
/// 1F, the full amount from 11F), so that the starting gear (CPU 0.8x, a
/// program of 通常攻撃 only) is stopped by the 20F mid-boss.
const double enemyHpEarly = 100;
const int enemyHpEarlyFloors = 10;

/// Enemy HP grows as `enemyHpBase + early + enemyHpScale x (floor - 1) ^
/// enemyHpExponent`, where early is [enemyHpEarly] reached over the first
/// [enemyHpEarlyFloors] floors.
///
/// Tuned with test/floor_curve_test.dart so that:
/// - a Lv5 board with CPU 3.5x, RAM 24GB + 10GB and SSD 16 can run a
///   single SSR-or-lower +5 program through 1000F, taking about 60 seconds
///   from 990F to victory;
/// - the same program without fusion (+0) does not reach 1000F;
/// - the starting gear (CPU 0.8x, one RAM 4GB running 通常攻撃 only) stops
///   at the 20F mid-boss, and CPU 1.0x gets past it.
/// If stronger parts or blocks are added, retune these with that test.
const double enemyHpScale = 0.98;
const double enemyHpExponent = 1.42;

/// Late floors get extra HP on top of that curve, so 1000F needs fused
/// (強化合成) blocks: x(1 + [enemyHpLateBoost] x t ^ [enemyHpLateExponent]),
/// where t goes from 0 at 1F to 1 at 1000F. Early floors barely change
/// (100F: about +1%, 500F: +25%, 1000F: x2).
const double enemyHpLateBoost = 1.0;
const double enemyHpLateExponent = 2;

/// Mid-boss and big-boss HP multipliers.
const double midBossHpMultiplier = 3.0;
const double bossHpMultiplier = 8.0;

/// Enemy HP on the reverse side, as a multiple of the same front floor (spec
/// 5.6): x[reverseHpMultiplier] on 裏B1 and x[reverseHpGrowth] more every 100
/// floors (裏B101 x25, 裏B501 x977, 裏B1000 x94,496).
///
/// 裏B1000 (27.2 billion HP) is set by the strongest programs a full rig can
/// run (78 chips, 384GB, GPU x2): one attack at the end of dozens of power
/// and extra hit MODs. Before the time is up (72 seconds with タイムリープ +10)
/// they deal
/// - 19 billion with chips up to XR, all at +10: not enough;
/// - 32 billion with a ZR attack at +10 and mostly SSR and XR MODs: that
///   clears it with 5 to 10 seconds left;
/// - 100 billion with nothing but UR and ZR at +10, some 800 of them.
/// See test/reverse_tower_test.dart.
const double reverseHpMultiplier = 10;
const double reverseHpGrowth = 2.5;

/// HP multiplier of [floor] on the reverse side.
double reverseHpMultiplierAt(int floor) =>
    reverseHpMultiplier * math.pow(reverseHpGrowth, (floor - 1) / 100);

/// 無限: HP of a normal enemy on its first floor, about that of 裏B700, and
/// how many times more it gets every 100 floors. A program that just cleared
/// 裏B1000 gets to about 無限B500.
const double endlessHpBase = 100000000;
const double endlessHpGrowth = 2;

/// Enemy HP for a floor, x3 for mid-bosses and x8 for big bosses, and
/// x[reverseHpMultiplierAt] on the reverse side. 無限 has a curve of its own.
/// Examples: 1F 60, 10F mid-boss 517, 20F mid-boss 673, 100F boss 6,692,
/// 995F 35,504, 1000F boss 287,484.
int enemyHpForFloor(int floor, [Tower tower = Tower.front]) {
  final mult = switch (rankForFloor(floor)) {
    EnemyRank.normal => 1.0,
    EnemyRank.midBoss => midBossHpMultiplier,
    EnemyRank.boss => bossHpMultiplier,
  };
  if (tower == Tower.endless) {
    final growth = math.pow(endlessHpGrowth, (floor - 1) / 100);
    return toAmount(endlessHpBase * growth * mult);
  }
  final late =
      1 +
      enemyHpLateBoost *
          math.pow((floor - 1) / (maxFloor - 1), enemyHpLateExponent);
  final early = enemyHpEarly * math.min(1.0, (floor - 1) / enemyHpEarlyFloors);
  final base =
      (enemyHpBase +
          early +
          enemyHpScale * math.pow(floor - 1, enemyHpExponent)) *
      late;
  final front = (base * mult).round();
  return tower == Tower.reverse
      ? (front * reverseHpMultiplierAt(floor)).round()
      : front;
}

/// Largest enemy HP and damage: near the limit of a 64-bit integer. Sums stay
/// at it instead of running over ([addAmounts]).
const int maxAmount = 9000000000000000000;

/// [amount] as a whole number, at most [maxAmount].
int toAmount(double amount) => amount >= maxAmount ? maxAmount : amount.round();

/// [a] + [b], at most [maxAmount]. Neither may be negative.
int addAmounts(int a, int b) => a >= maxAmount - b ? maxAmount : a + b;

// ---- コンボ -------------------------------------------------------------------

/// Every hit that lands adds 1 to the combo, damage over time included. Each
/// [comboStep] of them raise the damage of every hit by [comboBonusStep], up
/// to +[comboBonusMax] (at 1000). It starts again on every floor.
///
/// Kept low on purpose: a program of single heavy hits lands 30-60 of them in
/// a 30 second boss fight (+2-6% at the end), one of many small hits a few
/// hundred.
const int comboStep = 20;
const double comboBonusStep = 0.02;
const double comboBonusMax = 1.0;

/// Damage bonus with [combo] hits held (+0.1 = +10%).
double comboBonusFor(int combo) =>
    math.min(comboBonusMax, comboBonusStep * (combo ~/ comboStep));

// ---- 妨害スキル (boss disruption, spec 4.3) ----------------------------------
//
// Mid-bosses and big bosses use disruption skills on a fixed schedule. A
// ファイアウォール shield blocks one skill completely. All numbers below are
// PLACEHOLDERs (the spec names the skills but gives no values).

enum DisruptSkill {
  /// The device program stops processing for [freezeSeconds].
  freeze('フリーズ'),

  /// The device program processes at [clockDownSpeedFactor] for
  /// [clockDownSeconds]. A new cast restarts the timer; it does not stack.
  clockDown('クロックダウン'),

  /// The strongest attack or special block not yet corrupted
  /// deals x[corruptPowerFactor] for [corruptSeconds]. A new cast corrupts
  /// one more block and restarts the timer for all of them.
  corrupt('データ破損'),

  /// Big bosses past the front only: every support effect saved up for the
  /// next attack is lost. Hits builds that stack many boosts onto one attack.
  rollback('ロールバック');

  const DisruptSkill(this._label);
  final String _label;
  String get label => trData(_label);
}

/// Seconds into the floor of a mid-boss's first skill, and between skills.
const double midBossFirstSkill = 6;
const double midBossSkillInterval = 12;

/// Seconds into the floor of a big boss's first skill, and between skills.
const double bossFirstSkill = 4;
const double bossSkillInterval = 7;

/// フリーズ: seconds every file stops.
const double freezeSeconds = 2;

/// クロックダウン: processing speed factor (0.6 = 40% slower) and duration.
const double clockDownSpeedFactor = 0.6;
const double clockDownSeconds = 6;

/// データ破損: power factor of a corrupted block, and how long it lasts.
const double corruptPowerFactor = 0.5;
const double corruptSeconds = 5;

String _secs(double s) =>
    s == s.roundToDouble() ? s.toStringAsFixed(0) : s.toStringAsFixed(1);

int _percentLess(double factor) => ((1 - factor) * 100).round();

/// One-line summary for help text, e.g. "フリーズ  2秒間停止". Built from the
/// constants above so the help never drifts from the battle numbers.
String disruptSummary(DisruptSkill s) => switch (s) {
  DisruptSkill.freeze => tr(
    'フリーズ  ${_secs(freezeSeconds)}秒間停止',
    'Freeze  stops for ${_secs(freezeSeconds)}s',
  ),
  DisruptSkill.clockDown => tr(
    'クロックダウン  ${_secs(clockDownSeconds)}秒間、速度−${_percentLess(clockDownSpeedFactor)}%',
    'Clock Down  speed −${_percentLess(clockDownSpeedFactor)}% for ${_secs(clockDownSeconds)}s',
  ),
  DisruptSkill.corrupt => tr(
    'データ破損  ${_secs(corruptSeconds)}秒間、対象の威力−${_percentLess(corruptPowerFactor)}%',
    'Data Corruption  target power −${_percentLess(corruptPowerFactor)}% for ${_secs(corruptSeconds)}s',
  ),
  DisruptSkill.rollback => tr(
    'ロールバック  溜めた補助の効果を消去',
    'Rollback  wipes saved-up support effects',
  ),
};

/// Longer help text for [s].
String disruptDetail(DisruptSkill s) => switch (s) {
  DisruptSkill.freeze => tr(
    '${_secs(freezeSeconds)}秒間、プログラムの処理が止まります。制限時間は経過します。',
    'Your program stops for ${_secs(freezeSeconds)}s. The timer keeps running.',
  ),
  DisruptSkill.clockDown => tr(
    '${_secs(clockDownSeconds)}秒間、処理速度が${_percentLess(clockDownSpeedFactor)}%低下します。再発動で残り時間が更新されます。',
    'Processing speed drops by ${_percentLess(clockDownSpeedFactor)}% for ${_secs(clockDownSeconds)}s. Casting again resets the timer.',
  ),
  DisruptSkill.corrupt => tr(
    '${_secs(corruptSeconds)}秒間、対象となる${BlockCategory.attackOrSpecialJa}チップの威力が${_percentLess(corruptPowerFactor)}%低下します。重なると対象が増えます。',
    'The targeted attack or special chip loses ${_percentLess(corruptPowerFactor)}% power for ${_secs(corruptSeconds)}s. Repeats hit more chips.',
  ),
  DisruptSkill.rollback => tr(
    '次の攻撃・特殊のために溜めた補助チップの効果が、すべて消えます。裏と無限の大ボスだけが使います。',
    'Every support effect saved up for the next attack or special is lost. Only big bosses on the reverse and endless sides use it.',
  ),
};

/// Skills the boss on [floor] uses, in order; it repeats the list. Normal
/// floors have none. Each mid-boss uses one skill (10F フリーズ, 20F
/// クロックダウン, 30F データ破損, 40F フリーズ...). Big bosses use all three
/// in turn. Past the front (裏, 無限) mid-bosses use two, and big bosses add
/// ロールバック.
List<DisruptSkill> bossSkillsFor(int floor, [Tower tower = Tower.front]) {
  const basic = [
    DisruptSkill.freeze,
    DisruptSkill.clockDown,
    DisruptSkill.corrupt,
  ];
  final hard = tower != Tower.front;
  final i = floor ~/ 10 - 1;
  return switch (rankForFloor(floor)) {
    EnemyRank.normal => const [],
    EnemyRank.midBoss => [
      basic[i % basic.length],
      if (hard) basic[(i + 1) % basic.length],
    ],
    EnemyRank.boss when hard => const [
      DisruptSkill.freeze,
      DisruptSkill.rollback,
      DisruptSkill.clockDown,
      DisruptSkill.corrupt,
    ],
    EnemyRank.boss => basic,
  };
}

/// Seconds into the floor of the first skill, and between skills, for
/// [rank]. Null for normal enemies.
({double first, double interval})? skillTimingFor(EnemyRank rank) =>
    switch (rank) {
      EnemyRank.normal => null,
      EnemyRank.midBoss => (
        first: midBossFirstSkill,
        interval: midBossSkillInterval,
      ),
      EnemyRank.boss => (first: bossFirstSkill, interval: bossSkillInterval),
    };
