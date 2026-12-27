/// Code block definitions (コードブロック).
///
/// Rules every block follows:
/// - Every block takes the same processing time (0.5s at CPU 1.0x). Attack
///   and special blocks never change speed by themselves.
/// - Every hit adds 1 to the combo of the floor, and the combo raises the
///   damage of every hit (comboBonusFor in balance.dart). So many small hits
///   start behind one heavy hit and end ahead of it.
/// - MOD blocks (補助) change the next attack or special block. Their power
///   and speed bonuses are percentages that add up while MOD blocks are
///   chained, copies of the same chip included, and are used up by the next
///   attack or special block. Example: 集中 → 集中 → 重撃 hits with +80%
///   power (x1.8).
/// - Speed bonuses from MOD blocks change how long that next block takes.
///
/// Values come from the spec where it gives them (通常攻撃 15, 重撃 40,
/// 増幅 x2, クロックアップ +30%, ループ). Everything else is a PLACEHOLDER to
/// tune later.
///
/// Rough budget used for the lineup:
/// - A plain attack deals about 15-20 power per GB, and blocks of the same
///   rarity, kind and cost deal the same total, give or take 10%. One heavy
///   hit deals a little more up front; many small hits build the combo and
///   lose less when an enemy falls halfway. MODs that add hits add them in
///   proportion, so both gain the same from them.
/// - A block that needs a combo deals about half of a plain one without it,
///   and 2-6 times as much once the combo is there.
/// - A block with a condition, or one that grows, deals more than the plain
///   ones while the condition holds and less the rest of the time.
/// - Damage over time adds up to 10-30% more, because it comes late and is
///   lost when the enemy falls.
/// - No block that fits in 4GB deals more than クラッシャー (80) without a
///   condition, and a MOD gives about +40-60% power (or speed) per GB.
/// - Higher rarity buys a better effect, not a much better number.
///
/// test/chip_balance_test.dart fails when a block is nothing but a weaker
/// copy of another one of its rarity and kind.
library;

import 'dart:math' as math;

import '../l10n/l10n.dart';

/// The kinds of chips. The Japanese texts write these names in 「」 where they
/// mean the kind ([attackOrSpecialJa]), and say ヒット for the blows of a chip,
/// so that 攻撃 is never both.
enum BlockCategory {
  attack('攻撃'),
  special('特殊'),
  mod('補助');

  const BlockCategory(this._label);
  final String _label;
  String get label => trData(_label);

  /// 「攻撃」「特殊」: the kinds that deal damage, for the Japanese texts.
  static String get attackOrSpecialJa =>
      '「${attack._label}」「${special._label}」';
}

/// Rarity (レア度) used by the code list and data mining screens.
/// Seven public tiers, then ZR (a secret until the first one is found or the
/// first dive into 裏) and UR, which only comes from ZR fragments.
enum Rarity {
  c('C'),
  uc('UC'),
  r('R'),
  sr('SR'),
  ssr('SSR'),
  lr('LR'),
  xr('XR'),
  zr('ZR'),
  ur('UR');

  static final publicTiers = values
      .where((r) => r.index < zr.index)
      .toList(growable: false);
  Rarity? get next => this == ur ? null : values[index + 1];

  const Rarity(this.label);
  final String label;
}

/// What makes a block's damage differ from `power x hits`. The numbers each
/// effect uses live on the block ([BlockType.mul], [BlockType.threshold],
/// [BlockType.perUnit], [BlockType.ticks], [BlockType.interval],
/// [BlockType.cap]), so one effect can back several blocks.
enum BlockEffect {
  /// Plain damage, or a MOD whose numbers say everything.
  none,

  /// x[BlockType.mul] against mid-bosses and big bosses.
  sniper,

  /// x[BlockType.mul] against big bosses only.
  bossHunter,

  /// x[BlockType.mul] against normal enemies (not bosses).
  mobHunter,

  /// x[BlockType.mul] when the enemy has [BlockType.threshold] of its HP or
  /// less.
  execute,

  /// x[BlockType.mul] when the enemy has [BlockType.threshold] of its HP or
  /// more.
  opener,

  /// x[BlockType.mul] on the first hit of each floor.
  firstStrike,

  /// x[BlockType.mul] when [BlockType.threshold] seconds or less are left on
  /// the floor timer.
  lastSpurt,

  /// +[BlockType.perUnit] power for each hit of the combo held, up to
  /// +[BlockType.cap].
  combo,

  /// Like [combo], and the run uses the combo up: it starts again from 0.
  comboSpend,

  /// x[BlockType.mul] when the combo is [BlockType.threshold] or more.
  comboGate,

  /// One more hit for every [BlockType.perUnit] hits of the combo held, up to
  /// [BlockType.cap] more.
  comboHits,

  /// The damage bonus of the combo counts x[BlockType.mul].
  comboSync,

  /// Damage over time on the current enemy: power every
  /// [BlockType.interval] seconds, [BlockType.ticks] times.
  virus,

  /// +[BlockType.perUnit] power per whole second left on the floor timer.
  overflow,

  /// power x number of blocks in the file.
  finale,

  /// +1 power for every [BlockType.perUnit] floors.
  floorScale,

  /// power x number of RAM sticks fitted.
  parallel,

  /// +[BlockType.perUnit] power for each earlier run of this block on this
  /// floor, up to +[BlockType.cap].
  stack,

  /// Every hit after the first deals +[BlockType.perUnit] more than the one
  /// before (as a share of its power), up to +[BlockType.cap].
  crescendo,

  /// +[BlockType.perUnit] power (as a share) for each ファイアウォール shield
  /// held, up to +[BlockType.cap].
  shieldStrike,

  /// x[BlockType.mul] on every [BlockType.ticks]th run on the same floor.
  cycle,

  /// The GPU's attack multiplier counts twice.
  gpu,

  /// x[BlockType.mul] when the file has [BlockType.threshold] blocks or
  /// fewer.
  solo,

  /// Damage left over after a kill hits the next floor's enemy.
  pierce,

  /// MOD: this file runs [BlockType.perUnit] faster for the rest of the
  /// floor, up to [BlockType.cap].
  warmUp,

  /// MOD: re-runs the block [BlockType.ticks] places before it.
  loop,

  /// MOD: adds [BlockType.perUnit] seconds to the floor timer, at most
  /// [BlockType.cap] seconds per floor.
  timeExtend,

  /// MOD: adds [BlockType.ticks] shields (at least one), up to
  /// [BlockType.cap] shields held. A shield blocks one boss disruption skill (妨害スキル). Shields are shared by
  /// every running file and are lost when the floor changes.
  firewall,

  /// MOD: the combo grows by [BlockType.perUnit] at once.
  comboAdd,

  /// MOD: every hit counts [BlockType.perUnit] more for the combo for the
  /// rest of the floor, up to +[BlockType.cap].
  comboGain,

  /// MOD: the damage bonus of the combo grows by [BlockType.perUnit] of itself
  /// for the rest of the floor, up to +[BlockType.cap].
  comboDrive,

  /// MOD: [BlockType.perUnit] of the combo stays when the floor changes. The
  /// strongest one run on the floor counts.
  comboKeep,

  /// MOD: power for the next attack, +[BlockType.perUnit] (as a share) for
  /// each hit of the combo held, up to +[BlockType.cap].
  comboCharge,

  /// MOD: this file runs faster for the rest of the floor,
  /// +[BlockType.perUnit] for every step of the combo held (comboStep in
  /// balance.dart), up to +[BlockType.cap].
  comboFever,
}

enum BlockType {
  // ==== 攻撃 (attack) ========================================================

  /// spec: power 15, cost 1GB.
  normalAttack(
    label: '通常攻撃',
    category: BlockCategory.attack,
    rarity: Rarity.c,
    costGb: 1,
    power: 15,
  ),
  jab(
    label: 'ジャブ',
    category: BlockCategory.attack,
    rarity: Rarity.c,
    costGb: 0.5,
    power: 10,
  ),
  rapidShot(
    label: '連打',
    category: BlockCategory.attack,
    rarity: Rarity.c,
    costGb: 1.5,
    power: 8,
    hits: 3,
  ),
  debugHit(
    label: 'デバッグ',
    category: BlockCategory.attack,
    rarity: Rarity.c,
    costGb: 0.5,
    power: 3,
    hits: 3,
  ),
  straight(
    label: 'ストレート',
    category: BlockCategory.attack,
    rarity: Rarity.c,
    costGb: 1.5,
    power: 25,
  ),
  doubleTap(
    label: 'ダブルタップ',
    category: BlockCategory.attack,
    rarity: Rarity.c,
    costGb: 1,
    power: 7,
    hits: 2,
  ),
  mobSweep(
    label: '雑魚散らし',
    category: BlockCategory.attack,
    rarity: Rarity.c,
    costGb: 1,
    power: 13,
    effect: BlockEffect.mobHunter,
    mul: 1.5,
  ),
  finisher(
    label: 'とどめ',
    category: BlockCategory.attack,
    rarity: Rarity.c,
    costGb: 1,
    power: 10,
    effect: BlockEffect.execute,
    threshold: 0.3,
    mul: 3,
  ),
  ambush(
    label: '奇襲',
    category: BlockCategory.attack,
    rarity: Rarity.c,
    costGb: 1,
    power: 9,
    effect: BlockEffect.firstStrike,
    mul: 4,
  ),
  link(
    label: '連携',
    category: BlockCategory.attack,
    rarity: Rarity.c,
    costGb: 1.5,
    power: 10,
    effect: BlockEffect.combo,
    perUnit: 0.5,
    cap: 40,
  ),
  uppercut(
    label: 'アッパー',
    category: BlockCategory.attack,
    rarity: Rarity.c,
    costGb: 1,
    power: 8,
    effect: BlockEffect.comboGate,
    threshold: 20,
    mul: 4,
  ),

  /// spec: power 40, cost 2GB. Same speed as every other block.
  heavyAttack(
    label: '重撃',
    category: BlockCategory.attack,
    rarity: Rarity.uc,
    costGb: 2,
    power: 40,
  ),
  sniper(
    label: 'スナイプ',
    category: BlockCategory.attack,
    rarity: Rarity.uc,
    costGb: 2,
    power: 25,
    effect: BlockEffect.sniper,
    mul: 2,
  ),
  execute(
    label: '処刑',
    category: BlockCategory.attack,
    rarity: Rarity.uc,
    costGb: 2.5,
    power: 30,
    effect: BlockEffect.execute,
    threshold: executeHpRatio,
    mul: executeMultiplier,
  ),
  firstStrike(
    label: '先制',
    category: BlockCategory.attack,
    rarity: Rarity.uc,
    costGb: 2,
    power: 20,
    effect: BlockEffect.firstStrike,
    mul: 4,
  ),
  triple(
    label: 'トリプル',
    category: BlockCategory.attack,
    rarity: Rarity.r,
    costGb: 2.5,
    power: 16,
    hits: 3,
  ),
  bossAim(
    label: 'ボス狙い',
    category: BlockCategory.attack,
    rarity: Rarity.uc,
    costGb: 1.5,
    power: 13,
    effect: BlockEffect.sniper,
    mul: 4,
  ),
  sweepAll(
    label: '掃討',
    category: BlockCategory.attack,
    rarity: Rarity.uc,
    costGb: 2,
    power: 34,
    effect: BlockEffect.mobHunter,
    mul: 1.5,
  ),
  breaker(
    label: 'ブレイカー',
    category: BlockCategory.attack,
    rarity: Rarity.uc,
    costGb: 2,
    power: 30,
    effect: BlockEffect.opener,
    threshold: 0.7,
    mul: 2,
  ),
  lastSpurt(
    label: 'ラストスパート',
    category: BlockCategory.attack,
    rarity: Rarity.uc,
    costGb: 2,
    power: 25,
    effect: BlockEffect.lastSpurt,
    threshold: 10,
    mul: 3,
  ),
  deepStrike(
    label: '深層アタック',
    category: BlockCategory.attack,
    rarity: Rarity.uc,
    costGb: 2,
    power: 15,
    effect: BlockEffect.floorScale,
    perUnit: 20,
  ),
  windSickle(
    label: 'かまいたち',
    category: BlockCategory.attack,
    rarity: Rarity.uc,
    costGb: 2,
    power: 10,
    hits: 2,
    effect: BlockEffect.comboHits,
    perUnit: 10,
    cap: 8,
  ),
  accumulate(
    label: '蓄積',
    category: BlockCategory.attack,
    rarity: Rarity.r,
    costGb: 2,
    power: 10,
    effect: BlockEffect.stack,
    perUnit: 10,
    cap: 40,
  ),
  pierce(
    label: '貫通',
    category: BlockCategory.attack,
    rarity: Rarity.r,
    costGb: 2.5,
    power: 45,
    effect: BlockEffect.pierce,
  ),
  hardHit(
    label: 'ハードヒット',
    category: BlockCategory.attack,
    rarity: Rarity.r,
    costGb: 3,
    power: 55,
  ),

  combo(
    label: 'コンボ',
    category: BlockCategory.attack,
    rarity: Rarity.r,
    costGb: 2,
    power: 18,
    effect: BlockEffect.combo,
    perUnit: 1,
    cap: 80,
  ),
  comboBreak(
    label: 'コンボブレイク',
    category: BlockCategory.attack,
    rarity: Rarity.r,
    costGb: 2.5,
    power: 25,
    effect: BlockEffect.comboSpend,
    perUnit: 1.5,
    cap: 225,
  ),
  crusher(
    label: 'クラッシャー',
    category: BlockCategory.attack,
    rarity: Rarity.sr,
    costGb: 4,
    power: 80,
  ),
  machineGun(
    label: 'マシンガン',
    category: BlockCategory.attack,
    rarity: Rarity.sr,
    costGb: 3,
    power: 7,
    hits: 8,
  ),
  megaton(
    label: 'メガトン',
    category: BlockCategory.attack,
    rarity: Rarity.ssr,
    costGb: 5,
    power: 100,
  ),
  bossKiller(
    label: 'ボスキラー',
    category: BlockCategory.attack,
    rarity: Rarity.sr,
    costGb: 3,
    power: 30,
    effect: BlockEffect.bossHunter,
    mul: 4,
  ),
  syncAttack(
    label: 'シンクロアタック',
    category: BlockCategory.attack,
    rarity: Rarity.sr,
    costGb: 3,
    power: 45,
    effect: BlockEffect.comboSync,
    mul: 5,
  ),
  blitz(
    label: '電撃戦',
    category: BlockCategory.attack,
    rarity: Rarity.sr,
    costGb: 3,
    power: 25,
    effect: BlockEffect.firstStrike,
    mul: 5,
  ),
  fullPower(
    label: 'フルパワー',
    category: BlockCategory.attack,
    rarity: Rarity.r,
    costGb: 2.5,
    power: 32,
    effect: BlockEffect.opener,
    threshold: 1.0,
    mul: 3,
  ),
  lastStand(
    label: '背水',
    category: BlockCategory.attack,
    rarity: Rarity.r,
    costGb: 3,
    power: 33,
    effect: BlockEffect.lastSpurt,
    threshold: 5,
    mul: 5,
  ),
  parallelHit(
    label: '並列攻撃',
    category: BlockCategory.attack,
    rarity: Rarity.r,
    costGb: 2,
    power: 10,
    effect: BlockEffect.parallel,
  ),
  solo(
    label: '一点集中',
    category: BlockCategory.attack,
    rarity: Rarity.r,
    costGb: 2,
    power: 30,
    effect: BlockEffect.solo,
    threshold: 1,
    mul: 3,
  ),

  rush(
    label: 'ラッシュ',
    category: BlockCategory.attack,
    rarity: Rarity.ssr,
    costGb: 3,
    power: 28,
    effect: BlockEffect.combo,
    perUnit: 2,
    cap: 220,
  ),
  judgement(
    label: '断罪',
    category: BlockCategory.attack,
    rarity: Rarity.ssr,
    costGb: 4,
    power: 40,
    effect: BlockEffect.execute,
    threshold: 0.5,
    mul: 3,
  ),
  gigaBreak(
    label: 'ギガブレイク',
    category: BlockCategory.attack,
    rarity: Rarity.xr,
    costGb: 6,
    power: 130,
  ),
  comboBurst(
    label: 'コンボバースト',
    category: BlockCategory.attack,
    rarity: Rarity.xr,
    costGb: 6,
    power: 60,
    effect: BlockEffect.comboSpend,
    perUnit: 6,
    cap: 1500,
  ),
  hunter(
    label: 'ハンター',
    category: BlockCategory.attack,
    rarity: Rarity.ssr,
    costGb: 5,
    power: 40,
    effect: BlockEffect.sniper,
    mul: 3,
  ),
  meteor(
    label: 'メテオ',
    category: BlockCategory.attack,
    rarity: Rarity.ssr,
    costGb: 5,
    power: 24,
    hits: 4,
  ),
  stardust(
    label: 'スターダスト',
    category: BlockCategory.attack,
    rarity: Rarity.ssr,
    costGb: 5,
    power: 14,
    hits: 4,
    effect: BlockEffect.comboHits,
    perUnit: 10,
    cap: 14,
  ),

  // ==== 特殊 (special) =======================================================

  worm(
    label: 'ワーム',
    category: BlockCategory.special,
    rarity: Rarity.r,
    costGb: 2,
    power: 6,
    effect: BlockEffect.virus,
    ticks: 8,
    interval: 1,
  ),

  /// spec: 2連撃 = two attack blocks' worth of damage.
  doubleStrike(
    label: '2連撃',
    category: BlockCategory.special,
    rarity: Rarity.sr,
    costGb: 4,
    power: 40,
    hits: 2,
  ),

  /// spec: 全体ウイルス攻撃 (damage over time).
  virus(
    label: 'ウイルス',
    category: BlockCategory.special,
    rarity: Rarity.sr,
    costGb: 3,
    power: 15,
    effect: BlockEffect.virus,
    ticks: 5,
    interval: 1,
  ),
  trojan(
    label: 'トロイの木馬',
    category: BlockCategory.special,
    rarity: Rarity.sr,
    costGb: 4,
    power: 30,
    effect: BlockEffect.virus,
    ticks: 3,
    interval: 1,
  ),
  logicBomb(
    label: 'ロジックボム',
    category: BlockCategory.special,
    rarity: Rarity.r,
    costGb: 3,
    power: 70,
    effect: BlockEffect.virus,
    ticks: 1,
    interval: 2,
  ),
  bufferOverrun(
    label: 'バッファオーバーラン',
    category: BlockCategory.special,
    rarity: Rarity.r,
    costGb: 3,
    power: 15,
    effect: BlockEffect.overflow,
    perUnit: 2,
  ),
  rhythmHack(
    label: 'リズムハック',
    category: BlockCategory.special,
    rarity: Rarity.r,
    costGb: 3,
    power: 28,
    effect: BlockEffect.comboGate,
    threshold: 50,
    mul: 4,
  ),
  guillotine(
    label: 'ギロチン',
    category: BlockCategory.special,
    rarity: Rarity.sr,
    costGb: 4,
    power: 36,
    effect: BlockEffect.execute,
    threshold: 0.4,
    mul: 4,
  ),
  wipeOut(
    label: '一掃',
    category: BlockCategory.special,
    rarity: Rarity.sr,
    costGb: 4,
    power: 68,
    effect: BlockEffect.mobHunter,
    mul: 1.5,
  ),
  ddos(
    label: 'DDoS',
    category: BlockCategory.special,
    rarity: Rarity.sr,
    costGb: 4,
    power: 4,
    hits: 18,
  ),
  stackOverflow(
    label: 'スタックオーバーフロー',
    category: BlockCategory.special,
    rarity: Rarity.sr,
    costGb: 4,
    power: 20,
    effect: BlockEffect.stack,
    perUnit: 20,
    cap: 90,
  ),
  feedback(
    label: 'フィードバック',
    category: BlockCategory.special,
    rarity: Rarity.sr,
    costGb: 4,
    power: 35,
    effect: BlockEffect.combo,
    perUnit: 2,
    cap: 160,
  ),
  deepDive(
    label: 'ディープダイブ',
    category: BlockCategory.special,
    rarity: Rarity.ssr,
    costGb: 5,
    power: 40,
    effect: BlockEffect.floorScale,
    perUnit: 10,
  ),

  /// spec: オーバーフロー (stronger the more time is left).
  overflow(
    label: 'オーバーフロー',
    category: BlockCategory.special,
    rarity: Rarity.ssr,
    costGb: 4,
    power: 10,
    effect: BlockEffect.overflow,
    perUnit: overflowPerSecond,
  ),
  finale(
    label: 'フィナーレ',
    category: BlockCategory.special,
    rarity: Rarity.lr,
    costGb: 4,
    power: 15,
    effect: BlockEffect.finale,
  ),
  tripleStrike(
    label: '3連撃',
    category: BlockCategory.special,
    rarity: Rarity.lr,
    costGb: 6,
    power: 42,
    hits: 3,
  ),
  ransomware(
    label: 'ランサムウェア',
    category: BlockCategory.special,
    rarity: Rarity.lr,
    costGb: 5,
    power: 13,
    effect: BlockEffect.virus,
    ticks: 10,
    interval: 1,
  ),
  grandFinale(
    label: 'グランドフィナーレ',
    category: BlockCategory.special,
    rarity: Rarity.xr,
    costGb: 6,
    power: 22,
    effect: BlockEffect.finale,
  ),
  hyperCombo(
    label: 'ハイパーコンボ',
    category: BlockCategory.special,
    rarity: Rarity.lr,
    costGb: 5,
    power: 50,
    effect: BlockEffect.combo,
    perUnit: 4,
    cap: 600,
  ),
  beatCrash(
    label: 'ビートクラッシュ',
    category: BlockCategory.special,
    rarity: Rarity.lr,
    costGb: 6,
    power: 70,
    effect: BlockEffect.comboGate,
    threshold: 200,
    mul: 10,
  ),
  bossBuster(
    label: 'ボスバスター',
    category: BlockCategory.special,
    rarity: Rarity.lr,
    costGb: 6,
    power: 60,
    effect: BlockEffect.sniper,
    mul: 3,
  ),
  fullBurst(
    label: 'フルバースト',
    category: BlockCategory.special,
    rarity: Rarity.lr,
    costGb: 6,
    power: 20,
    hits: 6,
  ),
  kernelPanic(
    label: 'カーネルパニック',
    category: BlockCategory.special,
    rarity: Rarity.xr,
    costGb: 6,
    power: 130,
    effect: BlockEffect.pierce,
  ),
  multiThread(
    label: 'マルチスレッド',
    category: BlockCategory.special,
    rarity: Rarity.ssr,
    costGb: 6,
    power: 25,
    effect: BlockEffect.parallel,
  ),
  zeroDay(
    label: 'ゼロデイ',
    category: BlockCategory.special,
    rarity: Rarity.ssr,
    costGb: 5,
    power: 30,
    effect: BlockEffect.firstStrike,
    mul: 6,
  ),

  // ==== 補助 (MOD) ===========================================================

  tweak(
    label: '微調整',
    category: BlockCategory.mod,
    rarity: Rarity.c,
    costGb: 0.5,
    powerBonus: 0.2,
  ),
  tuning(
    label: 'チューニング',
    category: BlockCategory.mod,
    rarity: Rarity.c,
    costGb: 0.5,
    speedBonus: 0.2,
  ),
  minify(
    label: 'ミニファイ',
    category: BlockCategory.mod,
    rarity: Rarity.c,
    costGb: 0.5,
    powerBonus: 0.1,
    speedBonus: 0.1,
  ),
  compress(
    label: '圧縮',
    category: BlockCategory.mod,
    rarity: Rarity.c,
    costGb: 0.5,
    powerBonus: -0.2,
    speedBonus: 0.4,
  ),
  underclock(
    label: 'アンダークロック',
    category: BlockCategory.mod,
    rarity: Rarity.uc,
    costGb: 0.5,
    powerBonus: 0.5,
    speedBonus: -0.4,
  ),
  focus(
    label: '集中',
    category: BlockCategory.mod,
    rarity: Rarity.c,
    costGb: 1,
    powerBonus: 0.4,
  ),
  lightweight(
    label: '軽量化',
    category: BlockCategory.mod,
    rarity: Rarity.c,
    costGb: 1,
    powerBonus: -0.3,
    speedBonus: 0.6,
  ),
  split(
    label: '分割',
    category: BlockCategory.mod,
    rarity: Rarity.c,
    costGb: 1,
    powerBonus: -0.5,
    extraHits: 1,
  ),
  cache(
    label: 'キャッシュ',
    category: BlockCategory.mod,
    rarity: Rarity.c,
    costGb: 1,
    powerBonus: 0.2,
    speedBonus: 0.15,
  ),
  garbageCollect(
    label: 'ガベージコレクト',
    category: BlockCategory.mod,
    rarity: Rarity.c,
    costGb: 1,
    powerBonus: 0.1,
    speedBonus: 0.3,
  ),
  idling(
    label: 'アイドリング',
    category: BlockCategory.mod,
    rarity: Rarity.c,
    costGb: 1,
    effect: BlockEffect.warmUp,
    perUnit: 0.05,
    cap: 0.25,
  ),

  countUp(
    label: 'カウントアップ',
    category: BlockCategory.mod,
    rarity: Rarity.c,
    costGb: 0.5,
    effect: BlockEffect.comboAdd,
    perUnit: 5,
  ),
  overload(
    label: 'オーバーロード',
    category: BlockCategory.mod,
    rarity: Rarity.uc,
    costGb: 1,
    powerBonus: 0.5,
    speedBonus: -0.2,
  ),

  /// spec: blocks one enemy disruption skill. Cost and shield cap are
  /// PLACEHOLDERs.
  firewall(
    label: 'ファイアウォール',
    category: BlockCategory.mod,
    rarity: Rarity.uc,
    costGb: 1.5,
    effect: BlockEffect.firewall,
    cap: firewallShieldCap,
  ),

  /// spec: next block's processing speed +30%. The cost is a PLACEHOLDER.
  clockUp(
    label: 'クロックアップ',
    category: BlockCategory.mod,
    rarity: Rarity.uc,
    costGb: 0.5,
    speedBonus: clockUpSpeedBonus,
  ),
  prefetch(
    label: 'プリフェッチ',
    category: BlockCategory.mod,
    rarity: Rarity.uc,
    costGb: 1,
    speedBonus: 0.5,
  ),
  inlineExpand(
    label: 'インライン展開',
    category: BlockCategory.mod,
    rarity: Rarity.uc,
    costGb: 1,
    powerBonus: 0.7,
    speedBonus: -0.3,
  ),
  powerUp(
    label: 'パワーアップ',
    category: BlockCategory.mod,
    rarity: Rarity.uc,
    costGb: 1.5,
    powerBonus: 0.7,
  ),
  refactor(
    label: 'リファクタ',
    category: BlockCategory.mod,
    rarity: Rarity.uc,
    costGb: 1.5,
    powerBonus: 0.4,
    speedBonus: 0.2,
  ),
  pipeline(
    label: 'パイプライン',
    category: BlockCategory.mod,
    rarity: Rarity.r,
    costGb: 1.5,
    powerBonus: -0.4,
    speedBonus: 0.2,
    extraHits: 1,
  ),
  turbo(
    label: 'ターボ',
    category: BlockCategory.mod,
    rarity: Rarity.r,
    costGb: 2,
    powerBonus: -0.3,
    speedBonus: 1.0,
  ),
  warmUp(
    label: 'ウォームアップ',
    category: BlockCategory.mod,
    rarity: Rarity.uc,
    costGb: 2,
    effect: BlockEffect.warmUp,
    perUnit: warmUpStep,
    cap: warmUpMax,
  ),
  tempoUp(
    label: 'テンポアップ',
    category: BlockCategory.mod,
    rarity: Rarity.uc,
    costGb: 1,
    effect: BlockEffect.comboGain,
    perUnit: 1,
    cap: 1,
  ),
  duplex(
    label: '二重化',
    category: BlockCategory.mod,
    rarity: Rarity.uc,
    costGb: 2,
    powerBonus: -0.3,
    extraHits: 1,
  ),
  precise(
    label: '精密',
    category: BlockCategory.mod,
    rarity: Rarity.r,
    costGb: 1.5,
    powerBonus: 0.8,
  ),
  backtrack(
    label: 'バックトラック',
    category: BlockCategory.mod,
    rarity: Rarity.r,
    costGb: 2,
    effect: BlockEffect.loop,
    ticks: 2,
  ),

  /// spec: next block's attack power x2, cost 2GB.
  boost(
    label: '増幅',
    category: BlockCategory.mod,
    rarity: Rarity.r,
    costGb: 2,
    powerBonus: 1.0,
  ),
  comboKeep(
    label: 'コンボキープ',
    category: BlockCategory.mod,
    rarity: Rarity.r,
    costGb: 1.5,
    effect: BlockEffect.comboKeep,
    perUnit: 0.2,
  ),
  heavyCharge(
    label: 'ヘビーチャージ',
    category: BlockCategory.mod,
    rarity: Rarity.ssr,
    costGb: 3,
    powerBonus: 2.0,
    speedBonus: -0.4,
  ),
  chain(
    label: '連鎖',
    category: BlockCategory.mod,
    rarity: Rarity.sr,
    costGb: 3,
    extraHits: 1,
  ),

  /// spec: re-runs the previous block, cost 2GB.
  loop(
    label: 'ループ',
    category: BlockCategory.mod,
    rarity: Rarity.r,
    costGb: 2,
    effect: BlockEffect.loop,
    ticks: 1,
  ),
  focusBeam(
    label: '集束',
    category: BlockCategory.mod,
    rarity: Rarity.sr,
    costGb: 2,
    powerBonus: 1.2,
    speedBonus: -0.2,
  ),
  overclock(
    label: 'オーバークロック',
    category: BlockCategory.mod,
    rarity: Rarity.sr,
    costGb: 2.5,
    powerBonus: 0.2,
    speedBonus: 0.6,
  ),
  threadSplit(
    label: 'スレッド分割',
    category: BlockCategory.mod,
    rarity: Rarity.sr,
    costGb: 2.5,
    powerBonus: -0.2,
    extraHits: 1,
  ),
  booster(
    label: 'ブースター',
    category: BlockCategory.mod,
    rarity: Rarity.sr,
    costGb: 2.5,
    powerBonus: 1.3,
  ),
  comboDrive(
    label: 'コンボドライブ',
    category: BlockCategory.mod,
    rarity: Rarity.sr,
    costGb: 2.5,
    effect: BlockEffect.comboDrive,
    perUnit: 0.1,
    cap: 0.5,
  ),
  compile(
    label: 'コンパイル',
    category: BlockCategory.mod,
    rarity: Rarity.ssr,
    costGb: 3,
    powerBonus: 1.0,
    speedBonus: 0.2,
  ),

  optimize(
    label: '最適化',
    category: BlockCategory.mod,
    rarity: Rarity.ssr,
    costGb: 3,
    powerBonus: 0.7,
    speedBonus: 0.7,
  ),
  jit(
    label: 'JITコンパイル',
    category: BlockCategory.mod,
    rarity: Rarity.lr,
    costGb: 2,
    speedBonus: 1.0,
  ),
  overdrive(
    label: 'オーバードライブ',
    category: BlockCategory.mod,
    rarity: Rarity.lr,
    costGb: 3,
    powerBonus: 1.5,
    speedBonus: -0.2,
  ),
  fullThrottle(
    label: 'フルスロットル',
    category: BlockCategory.mod,
    rarity: Rarity.ssr,
    costGb: 3,
    effect: BlockEffect.warmUp,
    perUnit: 0.2,
    cap: 0.6,
  ),
  comboCharge(
    label: 'コンボチャージ',
    category: BlockCategory.mod,
    rarity: Rarity.ssr,
    costGb: 3,
    effect: BlockEffect.comboCharge,
    perUnit: 0.02,
    cap: 2.2,
  ),
  fever(
    label: 'フィーバータイム',
    category: BlockCategory.mod,
    rarity: Rarity.lr,
    costGb: 4,
    effect: BlockEffect.comboFever,
    perUnit: 0.05,
    cap: 0.7,
  ),
  comboInject(
    label: 'コンボインジェクション',
    category: BlockCategory.mod,
    rarity: Rarity.xr,
    costGb: 4,
    effect: BlockEffect.comboAdd,
    perUnit: 50,
  ),
  timeExtend(
    label: 'タイムエクステンド',
    category: BlockCategory.mod,
    rarity: Rarity.xr,
    costGb: 3,
    effect: BlockEffect.timeExtend,
    perUnit: 2,
    cap: 6,
  ),
  limitBreak(
    label: 'リミッター解除',
    category: BlockCategory.mod,
    rarity: Rarity.xr,
    costGb: 4,
    powerBonus: 2.5,
    speedBonus: -0.5,
  ),
  multiplex(
    label: '多重化',
    category: BlockCategory.mod,
    rarity: Rarity.xr,
    costGb: 5,
    powerBonus: -0.5,
    extraHits: 2,
  ),
  hyperThread(
    label: 'ハイパースレッド',
    category: BlockCategory.mod,
    rarity: Rarity.lr,
    costGb: 4,
    powerBonus: 1.0,
    speedBonus: 1.0,
  ),
  eclipse(
    label: '黒蝕連星',
    category: BlockCategory.attack,
    rarity: Rarity.zr,
    costGb: 5,
    power: 150,
    hits: 4,
  ),
  singularity(
    label: '特異点崩壊',
    category: BlockCategory.special,
    rarity: Rarity.zr,
    costGb: 6,
    power: 40,
    effect: BlockEffect.finale,
  ),
  infinityCore(
    label: '無限機関',
    category: BlockCategory.mod,
    rarity: Rarity.zr,
    costGb: 4,
    powerBonus: 2.5,
    speedBonus: 1,
  ),

  // ==== 追加チップ (the expansion) =============================================
  //
  // The 50 chips that arrive after the first dive into 裏: only the 究極 gacha,
  // synthesis and 裏 drops give them ([BlockType.expansion]). Keep them after
  // [infinityCore].

  railgun(
    label: 'レールガン',
    category: BlockCategory.attack,
    rarity: Rarity.ssr,
    costGb: 5,
    power: 95,
    effect: BlockEffect.pierce,
  ),
  gatling(
    label: 'ガトリング',
    category: BlockCategory.attack,
    rarity: Rarity.ssr,
    costGb: 4,
    power: 8,
    hits: 11,
  ),
  chainsaw(
    label: 'チェーンソー',
    category: BlockCategory.attack,
    rarity: Rarity.ssr,
    costGb: 4.5,
    power: 12,
    hits: 5,
    effect: BlockEffect.crescendo,
    perUnit: 0.3,
    cap: 1,
  ),
  sonicEdge(
    label: 'ソニックエッジ',
    category: BlockCategory.attack,
    rarity: Rarity.ssr,
    costGb: 4,
    power: 36,
    effect: BlockEffect.firstStrike,
    mul: 5,
  ),
  counterShell(
    label: 'カウンターシェル',
    category: BlockCategory.attack,
    rarity: Rarity.ssr,
    costGb: 4,
    power: 60,
    effect: BlockEffect.shieldStrike,
    perUnit: 0.6,
    cap: 3,
  ),
  botnet(
    label: 'ボットネット',
    category: BlockCategory.special,
    rarity: Rarity.ssr,
    costGb: 4,
    power: 14,
    effect: BlockEffect.virus,
    ticks: 8,
    interval: 1,
  ),
  packetStorm(
    label: 'パケットストーム',
    category: BlockCategory.special,
    rarity: Rarity.ssr,
    costGb: 5,
    power: 5,
    hits: 18,
  ),
  thermalRunaway(
    label: '熱暴走',
    category: BlockCategory.special,
    rarity: Rarity.ssr,
    costGb: 4,
    power: 45,
    effect: BlockEffect.cycle,
    ticks: 3,
    mul: 4,
  ),
  darkWeb(
    label: 'ダークウェブ',
    category: BlockCategory.special,
    rarity: Rarity.ssr,
    costGb: 5,
    power: 45,
    effect: BlockEffect.lastSpurt,
    threshold: 10,
    mul: 4,
  ),
  followUp(
    label: '追撃',
    category: BlockCategory.mod,
    rarity: Rarity.ssr,
    costGb: 3,
    powerBonus: 0.2,
    extraHits: 1,
  ),
  shader(
    label: 'シェーダー',
    category: BlockCategory.mod,
    rarity: Rarity.ssr,
    costGb: 2.5,
    powerBonus: 1.4,
  ),
  macro(
    label: 'マクロ',
    category: BlockCategory.mod,
    rarity: Rarity.ssr,
    costGb: 2,
    powerBonus: 0.8,
    speedBonus: 0.4,
  ),
  barrierCode(
    label: 'バリアコード',
    category: BlockCategory.mod,
    rarity: Rarity.ssr,
    costGb: 2.5,
    effect: BlockEffect.firewall,
    ticks: 2,
    cap: 3,
  ),
  interleave(
    label: 'インターリーブ',
    category: BlockCategory.mod,
    rarity: Rarity.ssr,
    costGb: 3.5,
    powerBonus: -0.7,
    extraHits: 2,
  ),
  orbitalLaser(
    label: '軌道レーザー',
    category: BlockCategory.attack,
    rarity: Rarity.lr,
    costGb: 6,
    power: 125,
  ),
  missilePod(
    label: 'ミサイルポッド',
    category: BlockCategory.attack,
    rarity: Rarity.lr,
    costGb: 5,
    power: 14,
    hits: 8,
  ),
  assassinCode(
    label: 'アサシンコード',
    category: BlockCategory.attack,
    rarity: Rarity.lr,
    costGb: 5,
    power: 45,
    effect: BlockEffect.execute,
    threshold: 0.4,
    mul: 4,
  ),
  dragonFang(
    label: '竜牙',
    category: BlockCategory.attack,
    rarity: Rarity.lr,
    costGb: 5.5,
    power: 20,
    hits: 4,
    effect: BlockEffect.crescendo,
    perUnit: 0.35,
    cap: 1,
  ),
  timeBomb(
    label: '時限爆弾',
    category: BlockCategory.special,
    rarity: Rarity.lr,
    costGb: 6,
    power: 200,
    effect: BlockEffect.virus,
    ticks: 1,
    interval: 3,
  ),
  rayTracing(
    label: 'レイトレーシング',
    category: BlockCategory.special,
    rarity: Rarity.lr,
    costGb: 5,
    power: 100,
    effect: BlockEffect.gpu,
  ),
  mirrorSite(
    label: 'ミラーサイト',
    category: BlockCategory.special,
    rarity: Rarity.lr,
    costGb: 6,
    power: 30,
    effect: BlockEffect.parallel,
  ),
  cascade(
    label: 'カスケード',
    category: BlockCategory.special,
    rarity: Rarity.lr,
    costGb: 5,
    power: 30,
    effect: BlockEffect.stack,
    perUnit: 30,
    cap: 150,
  ),
  flashMemory(
    label: 'フラッシュメモリ',
    category: BlockCategory.mod,
    rarity: Rarity.lr,
    costGb: 2.5,
    powerBonus: 0.8,
    speedBonus: 0.6,
  ),
  trigger(
    label: 'トリガー',
    category: BlockCategory.mod,
    rarity: Rarity.lr,
    costGb: 3.5,
    powerBonus: -0.55,
    extraHits: 2,
  ),
  fortress(
    label: 'フォートレス',
    category: BlockCategory.mod,
    rarity: Rarity.lr,
    costGb: 3.5,
    effect: BlockEffect.firewall,
    ticks: 3,
    cap: 4,
  ),
  qubit(
    label: '量子ビット',
    category: BlockCategory.mod,
    rarity: Rarity.lr,
    costGb: 3.5,
    powerBonus: 2.0,
  ),
  blackout(
    label: 'ブラックアウト',
    category: BlockCategory.attack,
    rarity: Rarity.xr,
    costGb: 5,
    power: 70,
    effect: BlockEffect.opener,
    threshold: 0.5,
    mul: 3,
  ),
  plasmaLance(
    label: 'プラズマランス',
    category: BlockCategory.attack,
    rarity: Rarity.xr,
    costGb: 6,
    power: 125,
    effect: BlockEffect.pierce,
  ),
  hundredFists(
    label: '百烈コード',
    category: BlockCategory.attack,
    rarity: Rarity.xr,
    costGb: 6,
    power: 4,
    hits: 32,
  ),
  titanKiller(
    label: 'タイタンキラー',
    category: BlockCategory.attack,
    rarity: Rarity.xr,
    costGb: 5,
    power: 60,
    effect: BlockEffect.bossHunter,
    mul: 5,
  ),
  blueScreen(
    label: 'ブルースクリーン',
    category: BlockCategory.special,
    rarity: Rarity.xr,
    costGb: 5.5,
    power: 70,
    effect: BlockEffect.cycle,
    ticks: 3,
    mul: 5,
  ),
  rootkit(
    label: 'ルートキット',
    category: BlockCategory.special,
    rarity: Rarity.xr,
    costGb: 5,
    power: 30,
    effect: BlockEffect.virus,
    ticks: 8,
    interval: 1,
  ),
  shieldBash(
    label: 'シールドバッシュ',
    category: BlockCategory.special,
    rarity: Rarity.xr,
    costGb: 5,
    power: 90,
    effect: BlockEffect.shieldStrike,
    perUnit: 1,
    cap: 5,
  ),
  teraflop(
    label: 'テラフロップ',
    category: BlockCategory.special,
    rarity: Rarity.xr,
    costGb: 6,
    power: 130,
    effect: BlockEffect.gpu,
  ),
  neuralNet(
    label: 'ニューラルネット',
    category: BlockCategory.mod,
    rarity: Rarity.xr,
    costGb: 3.5,
    powerBonus: 1.8,
    speedBonus: 0.5,
  ),
  parallelWorld(
    label: '並行世界',
    category: BlockCategory.mod,
    rarity: Rarity.xr,
    costGb: 5,
    powerBonus: -0.6,
    extraHits: 3,
  ),
  timeLeap(
    label: 'タイムリープ',
    category: BlockCategory.mod,
    rarity: Rarity.xr,
    costGb: 4,
    effect: BlockEffect.timeExtend,
    perUnit: 4,
    cap: 12,
  ),
  zeroLatency(
    label: 'ゼロレイテンシ',
    category: BlockCategory.mod,
    rarity: Rarity.xr,
    costGb: 3,
    speedBonus: 1.8,
  ),
  skyfall(
    label: '天墜',
    category: BlockCategory.attack,
    rarity: Rarity.zr,
    costGb: 6,
    power: 2600,
  ),
  thousandBlades(
    label: '千刃乱舞',
    category: BlockCategory.attack,
    rarity: Rarity.zr,
    costGb: 6,
    power: 110,
    hits: 12,
    effect: BlockEffect.crescendo,
    perUnit: 0.2,
    cap: 1,
  ),
  severance(
    label: '因果断絶',
    category: BlockCategory.attack,
    rarity: Rarity.zr,
    costGb: 5,
    power: 1500,
    effect: BlockEffect.execute,
    threshold: 0.6,
    mul: 3,
  ),
  hadesGate(
    label: '冥府門',
    category: BlockCategory.special,
    rarity: Rarity.zr,
    costGb: 5,
    power: 380,
    effect: BlockEffect.virus,
    ticks: 8,
    interval: 1,
  ),
  stormEmperor(
    label: '雷帝',
    category: BlockCategory.special,
    rarity: Rarity.zr,
    costGb: 6,
    power: 90,
    hits: 12,
    effect: BlockEffect.comboHits,
    perUnit: 10,
    cap: 20,
  ),
  frostDomain(
    label: '氷結界',
    category: BlockCategory.special,
    rarity: Rarity.zr,
    costGb: 5,
    power: 800,
    effect: BlockEffect.stack,
    perUnit: 400,
    cap: 2400,
  ),
  spacetimePress(
    label: '時空圧縮',
    category: BlockCategory.mod,
    rarity: Rarity.zr,
    costGb: 5,
    powerBonus: 0.5,
    extraHits: 3,
  ),
  godspeed(
    label: '神速演算',
    category: BlockCategory.mod,
    rarity: Rarity.zr,
    costGb: 4,
    powerBonus: 1.0,
    speedBonus: 2.5,
  ),
  omegaCode(
    label: '終焉コード',
    category: BlockCategory.attack,
    rarity: Rarity.ur,
    costGb: 6,
    power: 4200,
  ),
  bigBang(
    label: '天地開闢',
    category: BlockCategory.attack,
    rarity: Rarity.ur,
    costGb: 5.5,
    power: 260,
    hits: 8,
    effect: BlockEffect.crescendo,
    perUnit: 0.25,
    cap: 1,
  ),
  genesisEngine(
    label: '創世神機',
    category: BlockCategory.special,
    rarity: Rarity.ur,
    costGb: 6,
    power: 60,
    effect: BlockEffect.finale,
  ),
  coreOfAll(
    label: '万象の核',
    category: BlockCategory.mod,
    rarity: Rarity.ur,
    costGb: 5,
    powerBonus: 4.0,
    speedBonus: 1.5,
  );

  /// ZR and UR: black-and-white emblem, and hidden from the 図鑑 at first.
  bool get secret => rarity.index >= Rarity.zr.index;

  /// One of the 50 chips that arrive after the first dive into 裏.
  bool get expansion => index > infinityCore.index;

  /// The chips the 図鑑 lists from the start.
  static final archive = values
      .where((t) => !t.secret && !t.expansion)
      .toList(growable: false);

  /// 図鑑 numbers: by category, then from the lowest rarity up. Blocks that
  /// stay [hidden] until found come last, so finding one moves no number.
  static Map<BlockType, int> _numbers(
    Iterable<BlockType> types,
    bool Function(BlockType) hidden,
  ) {
    final sorted = [...types]
      ..sort((a, b) {
        if (hidden(a) != hidden(b)) return hidden(a) ? 1 : -1;
        final category = a.category.index - b.category.index;
        if (category != 0) return category;
        final rarity = a.rarity.index - b.rarity.index;
        return rarity != 0 ? rarity : a.index - b.index;
      });
    return {for (final (i, t) in sorted.indexed) t: i + 1};
  }

  static final _baseNo = _numbers(
    values.where((t) => !t.expansion),
    (t) => t.secret,
  );
  static final _expandedNo = _numbers(values, (t) => t.rarity == Rarity.ur);

  /// Number in the 図鑑, from 1. The [expanded] 図鑑 (after the first dive
  /// into 裏) also lists ZR and the 50 new chips in rarity order; only UR
  /// stays hidden until found.
  int archiveNo({bool expanded = false}) =>
      (expanded ? null : _baseNo[this]) ?? _expandedNo[this]!;

  const BlockType({
    required this._label,
    required this.category,
    required this.rarity,
    required this.costGb,
    this.power = 0,
    this.hits = 1,
    this.powerBonus = 0,
    this.speedBonus = 0,
    this.extraHits = 0,
    this.effect = BlockEffect.none,
    this.mul = 1,
    this.threshold = 0,
    this.perUnit = 0,
    this.ticks = 0,
    this.interval = 0,
    this.cap = 0,
  });

  final String _label;

  /// Name of the chip in the language in use.
  String get label => trData(_label);
  final BlockCategory category;
  final Rarity rarity;

  /// RAM used by this block (GB).
  final double costGb;

  /// Damage per hit (per tick for virus blocks) before bonuses.
  final int power;

  /// Number of hits.
  final int hits;

  /// MOD: added to the next attack's power, as a fraction (+0.4 = +40%).
  final double powerBonus;

  /// MOD: added to the next attack's processing speed (+0.3 = +30%).
  final double speedBonus;

  /// MOD: extra hits for the next attack, in shares of its own: 1 doubles
  /// them (+100%), whether it has 1 or 30.
  final int extraHits;

  final BlockEffect effect;

  /// Damage multiplier when the effect's condition holds.
  final double mul;

  /// Condition for the effect: an HP ratio, seconds left, a block count or a
  /// combo.
  final double threshold;

  /// Amount per unit for scaling effects (power per second or per hit of the
  /// combo, floors per +1, speed per run, seconds per run...).
  final double perUnit;

  /// Virus: number of ticks. Loop: how many blocks back it reaches. Cycle:
  /// how many runs until the strong one. Firewall: shields per run.
  final int ticks;

  /// Virus: seconds between ticks.
  final double interval;

  /// Upper limit for growing power, extra hits, warm-up speed or extra time
  /// per floor.
  final double cap;

  /// MOD whose bonuses wait for the next attack. Copies chained before one
  /// attack add up.
  bool get stacks =>
      !isAction &&
      (effect == BlockEffect.none || effect == BlockEffect.comboCharge);

  /// Attack and special blocks use up the pending MOD bonuses.
  bool get isAction => category != BlockCategory.mod;

  bool get isAttack => isAction;

  /// MOD that changes the combo itself, or what it does.
  bool get changesCombo => switch (effect) {
    BlockEffect.comboAdd ||
    BlockEffect.comboGain ||
    BlockEffect.comboDrive ||
    BlockEffect.comboKeep => true,
    _ => false,
  };

  /// Works with the combo in any way.
  bool get usesCombo => switch (effect) {
    BlockEffect.combo ||
    BlockEffect.comboSpend ||
    BlockEffect.comboGate ||
    BlockEffect.comboHits ||
    BlockEffect.comboSync ||
    BlockEffect.comboCharge ||
    BlockEffect.comboFever => true,
    _ => changesCombo,
  };

  /// True for loop-like MOD blocks (ループ, バックトラック).
  bool get isLoop => effect == BlockEffect.loop;

  /// MOD that saves up bonuses for the next attack or special. The others
  /// work on their own.
  bool get boostsNext => switch (effect) {
    BlockEffect.warmUp ||
    BlockEffect.comboFever ||
    BlockEffect.firewall ||
    BlockEffect.timeExtend ||
    BlockEffect.loop => false,
    _ => !isAction && !changesCombo,
  };
}

/// 増幅's power bonus (spec: x2).
const double boostMultiplier = 2.0;

/// クロックアップ's speed bonus (spec: +30%).
const double clockUpSpeedBonus = 0.30;

/// Lowest power and speed factor MOD penalties can bring a block to.
const double minPowerFactor = 0.1;
const double minSpeedFactor = 0.2;

/// 処刑: x3 at 30% HP or less.
const double executeHpRatio = 0.3;
const double executeMultiplier = 3;

/// オーバーフロー: power per whole second left on the floor timer.
const double overflowPerSecond = 3;

/// ファイアウォール: most shields held at +0. Fusion raises it (+5: 3, +10:
/// 4).
const double firewallShieldCap = 2;

/// ウォームアップ: speed per run, and the cap per floor.
const double warmUpStep = 0.10;
const double warmUpMax = 0.50;

// ---- 強化合成 (fusion) --------------------------------------------------------

/// Highest fusion level until 無限 opens. Each fusion uses up spare copies
/// of the same block and adds their levels (+1 for a copy at +0).
const int maxBlockLevel = 10;

/// Highest fusion level once 無限 is open. Only power keeps growing past
/// +[maxBlockLevel] ([BlockLevel]).
const int endlessBlockLevel = 100000000;

/// Each +1 raises a block's effect numbers by this share of the base value,
/// so +10 gives x3.5. Tuned so that a fused SSR build clears 1000F (test/floor_curve_test.dart).
const double levelStep = 0.25;

/// Multiplier for the power of a block at fusion [level]:
/// 1 + 0.25 x level (+0: x1.0, +5: x2.25, +10: x3.5).
double levelFactor(int level) =>
    1 + levelStep * level.clamp(0, endlessBlockLevel);

/// The same for speed, time, shields and the combo, which stop growing at
/// +[maxBlockLevel]: without a limit a program would run endlessly fast and a
/// floor would never run out of time.
double limitedLevelFactor(int level) =>
    levelFactor(math.min(level, maxBlockLevel));

/// A block's effect numbers at a fusion level.
///
/// What fusion raises:
/// - power (x [levelFactor]): the power of attack and special blocks (per
///   hit, per virus tick), what 蓄積, オーバーフロー and コンボ-type blocks add
///   to it with their limits, and the power bonuses of MOD blocks that are
///   above zero (penalties stay the same);
/// - the rest (x [limitedLevelFactor]): speed bonuses above zero, the speed
///   of ウォームアップ blocks and the extra time of タイムエクステンド with their
///   limits, the shield limit of ファイアウォール (rounded down, so +5 and +10
///   each add one shield), and what コンボ MODs do.
/// Multipliers, conditions, hit counts and loops do not change.
extension BlockLevel on BlockType {
  /// Factor of hit number [i] (from 0) of one run.
  double hitFactor(int i) =>
      effect == BlockEffect.crescendo ? 1 + math.min(cap, perUnit * i) : 1.0;

  int powerAt(int level) => (power * levelFactor(level)).round();

  double powerBonusAt(int level) =>
      powerBonus > 0 ? powerBonus * levelFactor(level) : powerBonus;

  double speedBonusAt(int level) =>
      speedBonus > 0 ? speedBonus * limitedLevelFactor(level) : speedBonus;

  double perUnitAt(int level) => switch (effect) {
    BlockEffect.stack ||
    BlockEffect.overflow ||
    BlockEffect.combo ||
    BlockEffect.comboSpend ||
    BlockEffect.comboCharge => perUnit * levelFactor(level),
    BlockEffect.warmUp ||
    BlockEffect.timeExtend ||
    BlockEffect.comboAdd ||
    BlockEffect.comboDrive ||
    BlockEffect.comboKeep ||
    BlockEffect.comboFever => perUnit * limitedLevelFactor(level),
    _ => perUnit,
  };

  double capAt(int level) => switch (effect) {
    BlockEffect.stack ||
    BlockEffect.combo ||
    BlockEffect.comboSpend ||
    BlockEffect.comboCharge => cap * levelFactor(level),
    BlockEffect.warmUp ||
    BlockEffect.timeExtend ||
    BlockEffect.firewall ||
    BlockEffect.comboGain ||
    BlockEffect.comboFever => cap * limitedLevelFactor(level),
    _ => cap,
  };

  /// False when fusion changes nothing about the block (分割, 連鎖, ループ).
  bool get growsWithLevel => _growsFrom(0);

  /// False when the block has reached all it can at +[maxBlockLevel]: it has
  /// no power of its own and gives none.
  bool get growsPastMax => _growsFrom(maxBlockLevel);

  bool _growsFrom(int level) {
    // Rounding can hide what a single step adds.
    final later = level + maxBlockLevel;
    return powerAt(later) != powerAt(level) ||
        powerBonusAt(later) != powerBonusAt(level) ||
        speedBonusAt(later) != speedBonusAt(level) ||
        perUnitAt(later) != perUnitAt(level) ||
        capAt(later) != capAt(level);
  }

  /// ファイアウォール: most shields held at fusion [level].
  int shieldCapAt(int level) => (capAt(level) + 1e-9).floor();
}
