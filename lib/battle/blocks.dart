/// Code block definitions (コードブロック).
///
/// Rules every block follows:
/// - Every block takes the same processing time (0.5s at CPU 1.0x). Attack
///   and special blocks never change speed by themselves.
/// - MOD blocks (特殊) change the next attack or special block. Their power
///   and speed bonuses are percentages that add up while MOD blocks are
///   chained, and are used up by the next attack or special block. Example:
///   増幅 → 増幅 → 重撃 hits with +200% power (x3).
/// - Speed bonuses from MOD blocks change how long that next block takes.
///
/// Values come from the spec where it gives them (通常攻撃 15, 重撃 40,
/// 増幅 x2, クロックアップ +30%, ループ). Everything else is a PLACEHOLDER to
/// tune later.
library;

enum BlockCategory {
  attack('攻撃'),
  special('必殺'),
  mod('特殊');

  const BlockCategory(this.label);
  final String label;
}

/// Rarity (レア度) used by the code list and data mining screens.
enum Rarity {
  n('N'),
  r('R'),
  sr('SR'),
  ssr('SSR');

  const Rarity(this.label);
  final String label;
}

/// What makes a block's damage differ from `power x hits`.
enum BlockEffect {
  /// Plain damage, or a MOD whose numbers say everything.
  none,

  /// x[sniperBossMultiplier] against mid-bosses and big bosses.
  sniper,

  /// x[executeMultiplier] when the enemy has [executeHpRatio] HP or less.
  execute,

  /// x[firstStrikeMultiplier] on the first hit of each floor.
  firstStrike,

  /// +power for every attack or special run since the last コンボ.
  combo,

  /// Damage over time on the current enemy (see [virusTicks]).
  virus,

  /// +[overflowPerSecond] power per whole second left on the floor timer.
  overflow,

  /// power x number of blocks in the file.
  finale,

  /// This file runs faster for the rest of the floor.
  warmUp,

  /// Re-runs the previous block.
  loop,
}

enum BlockType {
  // ---- 攻撃 (attack) ---------------------------------------------------------

  /// spec: power 15, cost 1GB.
  normalAttack(
    label: '通常攻撃',
    category: BlockCategory.attack,
    rarity: Rarity.n,
    costGb: 1,
    power: 15,
    code: 'attack(15);',
    desc: '威力15の基本攻撃',
  ),
  jab(
    label: 'ジャブ',
    category: BlockCategory.attack,
    rarity: Rarity.n,
    costGb: 0.5,
    power: 10,
    code: 'jab(10);',
    desc: '威力10。コスト0.5GBと軽い',
  ),
  rapidShot(
    label: '連打',
    category: BlockCategory.attack,
    rarity: Rarity.n,
    costGb: 1.5,
    power: 7,
    hits: 3,
    code: 'rapid(7, 3);',
    desc: '威力7を3回。撃破した後の残りは次の階層の敵に当たる',
  ),

  /// spec: power 40, cost 2GB. Same speed as every other block.
  heavyAttack(
    label: '重撃',
    category: BlockCategory.attack,
    rarity: Rarity.r,
    costGb: 2,
    power: 40,
    code: 'heavy(40);',
    desc: '威力40の重い一撃',
  ),
  sniper(
    label: 'スナイプ',
    category: BlockCategory.attack,
    rarity: Rarity.r,
    costGb: 2,
    power: 25,
    effect: BlockEffect.sniper,
    code: 'snipe(25);',
    desc: '威力25。中ボスと大ボスにはx2',
  ),
  execute(
    label: '処刑',
    category: BlockCategory.attack,
    rarity: Rarity.r,
    costGb: 2.5,
    power: 25,
    effect: BlockEffect.execute,
    code: 'execute(25);',
    desc: '威力25。敵のHPが30%以下ならx3',
  ),
  firstStrike(
    label: '先制',
    category: BlockCategory.attack,
    rarity: Rarity.r,
    costGb: 2,
    power: 20,
    effect: BlockEffect.firstStrike,
    code: 'first(20);',
    desc: '威力20。その階層で最初の一撃ならx4',
  ),
  combo(
    label: 'コンボ',
    category: BlockCategory.attack,
    rarity: Rarity.sr,
    costGb: 2,
    power: 12,
    effect: BlockEffect.combo,
    code: 'combo(12);',
    desc: '威力12。前のコンボ以降に実行した攻撃・必殺1回につき威力+12',
  ),
  crusher(
    label: 'クラッシャー',
    category: BlockCategory.attack,
    rarity: Rarity.sr,
    costGb: 4,
    power: 80,
    code: 'crush(80);',
    desc: '威力80。RAMを大きく使う',
  ),

  // ---- 必殺 (special) --------------------------------------------------------

  /// spec: 2連撃 = two attack blocks' worth of damage.
  doubleStrike(
    label: '2連撃',
    category: BlockCategory.special,
    rarity: Rarity.sr,
    costGb: 4,
    power: 35,
    hits: 2,
    code: 'double(35);',
    desc: '威力35を2回',
  ),

  /// spec: 全体ウイルス攻撃 (damage over time).
  virus(
    label: 'ウイルス',
    category: BlockCategory.special,
    rarity: Rarity.sr,
    costGb: 3,
    power: 12,
    effect: BlockEffect.virus,
    code: 'virus(12, 5s);',
    desc: '1秒ごとに12ダメージを5回。階層が変わると消える。重ねがけ可',
  ),

  /// spec: オーバーフロー (stronger the more time is left).
  overflow(
    label: 'オーバーフロー',
    category: BlockCategory.special,
    rarity: Rarity.ssr,
    costGb: 4,
    power: 10,
    effect: BlockEffect.overflow,
    code: 'overflow(time);',
    desc: '威力10＋残り時間1秒につき+3（30秒なら100）',
  ),
  finale(
    label: 'フィナーレ',
    category: BlockCategory.special,
    rarity: Rarity.ssr,
    costGb: 4,
    power: 15,
    effect: BlockEffect.finale,
    code: 'finale(15 * size);',
    desc: '威力15×このファイルのブロック数',
  ),

  // ---- 特殊 (MOD) ------------------------------------------------------------

  focus(
    label: '集中',
    category: BlockCategory.mod,
    rarity: Rarity.n,
    costGb: 1,
    powerBonus: 0.4,
    code: 'focus.next();',
    desc: '次の攻撃の威力+40%',
  ),
  lightweight(
    label: '軽量化',
    category: BlockCategory.mod,
    rarity: Rarity.n,
    costGb: 1,
    powerBonus: -0.3,
    speedBonus: 0.6,
    code: 'light.next();',
    desc: '次の攻撃の処理速度+60%、威力-30%',
  ),
  overload(
    label: 'オーバーロード',
    category: BlockCategory.mod,
    rarity: Rarity.r,
    costGb: 1,
    powerBonus: 0.5,
    speedBonus: -0.2,
    code: 'overload.next();',
    desc: '次の攻撃の威力+50%、処理速度-20%',
  ),

  /// spec: next block's processing speed +30%. Cost 1GB is a PLACEHOLDER.
  clockUp(
    label: 'クロックアップ',
    category: BlockCategory.mod,
    rarity: Rarity.r,
    costGb: 1,
    speedBonus: 0.3,
    code: 'clock.up();',
    desc: '次の攻撃の処理速度+30%',
  ),
  turbo(
    label: 'ターボ',
    category: BlockCategory.mod,
    rarity: Rarity.r,
    costGb: 2,
    powerBonus: -0.3,
    speedBonus: 1.0,
    code: 'turbo.next();',
    desc: '次の攻撃の処理速度+100%、威力-30%',
  ),
  warmUp(
    label: 'ウォームアップ',
    category: BlockCategory.mod,
    rarity: Rarity.r,
    costGb: 2,
    effect: BlockEffect.warmUp,
    code: 'warm.up();',
    desc: 'この階層の間、このファイルの処理速度+10%（最大+50%）',
  ),

  /// spec: next block's attack power x2, cost 2GB.
  boost(
    label: '増幅',
    category: BlockCategory.mod,
    rarity: Rarity.sr,
    costGb: 2,
    powerBonus: 1.0,
    code: 'boost.next();',
    desc: '次の攻撃の威力+100%（x2）。重ねると+100%ずつ足される',
  ),
  heavyCharge(
    label: 'ヘビーチャージ',
    category: BlockCategory.mod,
    rarity: Rarity.sr,
    costGb: 3,
    powerBonus: 2.0,
    speedBonus: -0.4,
    code: 'charge.next();',
    desc: '次の攻撃の威力+200%、処理速度-40%',
  ),
  chain(
    label: '連鎖',
    category: BlockCategory.mod,
    rarity: Rarity.sr,
    costGb: 3,
    extraHits: 1,
    code: 'chain.next();',
    desc: '次の攻撃のヒット数+1',
  ),

  /// spec: re-runs the previous block, cost 2GB.
  loop(
    label: 'ループ',
    category: BlockCategory.mod,
    rarity: Rarity.sr,
    costGb: 2,
    effect: BlockEffect.loop,
    code: 'repeat(prev);',
    desc: '直前のブロックをもう一度実行',
  ),
  optimize(
    label: '最適化',
    category: BlockCategory.mod,
    rarity: Rarity.ssr,
    costGb: 3,
    powerBonus: 0.3,
    speedBonus: 0.3,
    code: 'optimize.next();',
    desc: '次の攻撃の威力+30%、処理速度+30%',
  );

  const BlockType({
    required this.label,
    required this.category,
    required this.rarity,
    required this.costGb,
    required this.code,
    required this.desc,
    this.power = 0,
    this.hits = 1,
    this.powerBonus = 0,
    this.speedBonus = 0,
    this.extraHits = 0,
    this.effect = BlockEffect.none,
  });

  final String label;
  final BlockCategory category;
  final Rarity rarity;

  /// RAM used by this block (GB).
  final double costGb;

  /// Damage per hit (per tick for ウイルス) before bonuses.
  final int power;

  /// Number of hits.
  final int hits;

  /// MOD: added to the next attack's power, as a fraction (+0.4 = +40%).
  final double powerBonus;

  /// MOD: added to the next attack's processing speed (+0.3 = +30%).
  final double speedBonus;

  /// MOD: extra hits for the next attack.
  final int extraHits;

  final BlockEffect effect;

  /// Statement shown in the code view (通常表示).
  final String code;

  /// One-line effect text for the code list.
  final String desc;

  /// Attack and special blocks use up the pending MOD bonuses.
  bool get isAction => category != BlockCategory.mod;

  bool get isAttack => isAction;
}

/// 増幅's power bonus (spec: x2).
const double boostMultiplier = 2.0;

/// クロックアップ's speed bonus (spec: +30%).
const double clockUpSpeedBonus = 0.30;

/// Lowest power and speed factor MOD penalties can bring a block to.
const double minPowerFactor = 0.1;
const double minSpeedFactor = 0.2;

const double sniperBossMultiplier = 2;
const double executeHpRatio = 0.3;
const double executeMultiplier = 3;
const double firstStrikeMultiplier = 4;

/// ウイルス: [BlockType.power] damage every [virusInterval] seconds,
/// [virusTicks] times.
const int virusTicks = 5;
const double virusInterval = 1.0;

/// オーバーフロー: power per whole second left on the floor timer.
const int overflowPerSecond = 3;

/// ウォームアップ: speed per run, and the cap per floor.
const double warmUpStep = 0.10;
const double warmUpMax = 0.50;
