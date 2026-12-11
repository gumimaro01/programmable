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
///
/// Rough budget used for the lineup: a plain attack deals about 15-20 power
/// per GB, and no block that fits in 4GB deals more than クラッシャー (80) in
/// one run. A MOD gives about +40-50% power (or speed) per GB. Higher rarity
/// buys a better effect, not a much better number.
library;

enum BlockCategory {
  attack('攻撃'),
  special('必殺'),
  mod('MOD');

  const BlockCategory(this.label);
  final String label;
}

/// Rarity (レア度) used by the code list and data mining screens.
/// Seven tiers, lowest first: C, UC, R, SR, SSR, LR, XR.
enum Rarity {
  c('C'),
  uc('UC'),
  r('R'),
  sr('SR'),
  ssr('SSR'),
  lr('LR'),
  xr('XR');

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

  /// +power for every attack or special run since the last block with this
  /// effect.
  combo,

  /// Damage over time on the current enemy: power every
  /// [BlockType.interval] seconds, [BlockType.ticks] times.
  virus,

  /// +[BlockType.perUnit] power per whole second left on the floor timer.
  overflow,

  /// power x number of blocks in the file.
  finale,

  /// +1 power for every [BlockType.perUnit] floors.
  floorScale,

  /// power x number of program files running.
  parallel,

  /// +[BlockType.perUnit] power for each earlier run of this block on this
  /// floor, up to +[BlockType.cap].
  stack,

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

  /// MOD: adds one shield, up to [BlockType.cap] shields held. A shield
  /// blocks one boss disruption skill (妨害スキル). Shields are shared by
  /// every running file and are lost when the floor changes.
  firewall,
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
    code: 'attack(15);',
    desc: '威力15の基本攻撃',
  ),
  jab(
    label: 'ジャブ',
    category: BlockCategory.attack,
    rarity: Rarity.c,
    costGb: 0.5,
    power: 10,
    code: 'jab(10);',
    desc: '威力10。コスト0.5GBと軽い',
  ),
  rapidShot(
    label: '連打',
    category: BlockCategory.attack,
    rarity: Rarity.c,
    costGb: 1.5,
    power: 7,
    hits: 3,
    code: 'rapid(7, 3);',
    desc: '威力7を3回。撃破した後の残りは次の階層の敵に当たる',
  ),
  debugHit(
    label: 'デバッグ',
    category: BlockCategory.attack,
    rarity: Rarity.c,
    costGb: 0.5,
    power: 5,
    hits: 2,
    code: 'debug(5, 2);',
    desc: '威力5を2回。軽くて連鎖と相性がいい',
  ),
  straight(
    label: 'ストレート',
    category: BlockCategory.attack,
    rarity: Rarity.c,
    costGb: 1.5,
    power: 24,
    code: 'straight(24);',
    desc: '威力24。通常攻撃と重撃の間',
  ),
  doubleTap(
    label: 'ダブルタップ',
    category: BlockCategory.attack,
    rarity: Rarity.c,
    costGb: 1,
    power: 7,
    hits: 2,
    code: 'tap(7, 2);',
    desc: '威力7を2回',
  ),
  mobSweep(
    label: '雑魚散らし',
    category: BlockCategory.attack,
    rarity: Rarity.c,
    costGb: 1,
    power: 13,
    effect: BlockEffect.mobHunter,
    mul: 1.5,
    code: 'sweep(13);',
    desc: '威力13。通常の敵にはx1.5',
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
    code: 'finish(10);',
    desc: '威力10。敵のHPが30%以下ならx3',
  ),
  ambush(
    label: '奇襲',
    category: BlockCategory.attack,
    rarity: Rarity.c,
    costGb: 1,
    power: 9,
    effect: BlockEffect.firstStrike,
    mul: 4,
    code: 'ambush(9);',
    desc: '威力9。その階層で最初の一撃ならx4',
  ),
  link(
    label: '連携',
    category: BlockCategory.attack,
    rarity: Rarity.c,
    costGb: 1.5,
    power: 6,
    effect: BlockEffect.combo,
    code: 'link(6);',
    desc: '威力6。前の連携系以降に実行した攻撃・必殺1回につき威力+6',
  ),

  /// spec: power 40, cost 2GB. Same speed as every other block.
  heavyAttack(
    label: '重撃',
    category: BlockCategory.attack,
    rarity: Rarity.uc,
    costGb: 2,
    power: 40,
    code: 'heavy(40);',
    desc: '威力40の重い一撃',
  ),
  sniper(
    label: 'スナイプ',
    category: BlockCategory.attack,
    rarity: Rarity.uc,
    costGb: 2,
    power: 25,
    effect: BlockEffect.sniper,
    mul: 2,
    code: 'snipe(25);',
    desc: '威力25。中ボスと大ボスにはx2',
  ),
  execute(
    label: '処刑',
    category: BlockCategory.attack,
    rarity: Rarity.uc,
    costGb: 2.5,
    power: 25,
    effect: BlockEffect.execute,
    threshold: executeHpRatio,
    mul: executeMultiplier,
    code: 'execute(25);',
    desc: '威力25。敵のHPが30%以下ならx3',
  ),
  firstStrike(
    label: '先制',
    category: BlockCategory.attack,
    rarity: Rarity.uc,
    costGb: 2,
    power: 20,
    effect: BlockEffect.firstStrike,
    mul: 4,
    code: 'first(20);',
    desc: '威力20。その階層で最初の一撃ならx4',
  ),
  triple(
    label: 'トリプル',
    category: BlockCategory.attack,
    rarity: Rarity.r,
    costGb: 2.5,
    power: 12,
    hits: 3,
    code: 'triple(12, 3);',
    desc: '威力12を3回',
  ),
  bossAim(
    label: 'ボス狙い',
    category: BlockCategory.attack,
    rarity: Rarity.uc,
    costGb: 1.5,
    power: 16,
    effect: BlockEffect.sniper,
    mul: 2,
    code: 'aim(16);',
    desc: '威力16。中ボスと大ボスにはx2',
  ),
  sweepAll(
    label: '掃討',
    category: BlockCategory.attack,
    rarity: Rarity.uc,
    costGb: 2,
    power: 26,
    effect: BlockEffect.mobHunter,
    mul: 1.5,
    code: 'sweep_all(26);',
    desc: '威力26。通常の敵にはx1.5',
  ),
  breaker(
    label: 'ブレイカー',
    category: BlockCategory.attack,
    rarity: Rarity.uc,
    costGb: 2,
    power: 22,
    effect: BlockEffect.opener,
    threshold: 0.7,
    mul: 2,
    code: 'break(22);',
    desc: '威力22。敵のHPが70%以上ならx2',
  ),
  lastSpurt(
    label: 'ラストスパート',
    category: BlockCategory.attack,
    rarity: Rarity.uc,
    costGb: 2,
    power: 20,
    effect: BlockEffect.lastSpurt,
    threshold: 10,
    mul: 3,
    code: 'spurt(20);',
    desc: '威力20。残り時間が10秒以下ならx3',
  ),
  deepStrike(
    label: '深層アタック',
    category: BlockCategory.attack,
    rarity: Rarity.uc,
    costGb: 2,
    power: 12,
    effect: BlockEffect.floorScale,
    perUnit: 25,
    code: 'deep(12 + floor / 25);',
    desc: '威力12＋25階層ごとに+1（1000Fで52）',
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
    code: 'stack(10);',
    desc: '威力10。この階層で実行するたびに威力+10（最大50）',
  ),
  pierce(
    label: '貫通',
    category: BlockCategory.attack,
    rarity: Rarity.r,
    costGb: 2.5,
    power: 34,
    effect: BlockEffect.pierce,
    code: 'pierce(34);',
    desc: '威力34。撃破して余ったダメージは次の階層の敵に当たる',
  ),
  hardHit(
    label: 'ハードヒット',
    category: BlockCategory.attack,
    rarity: Rarity.r,
    costGb: 3,
    power: 55,
    code: 'hard(55);',
    desc: '威力55',
  ),

  combo(
    label: 'コンボ',
    category: BlockCategory.attack,
    rarity: Rarity.r,
    costGb: 2,
    power: 12,
    effect: BlockEffect.combo,
    code: 'combo(12);',
    desc: '威力12。前のコンボ系以降に実行した攻撃・必殺1回につき威力+12',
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
  machineGun(
    label: 'マシンガン',
    category: BlockCategory.attack,
    rarity: Rarity.sr,
    costGb: 3,
    power: 5,
    hits: 8,
    code: 'mgun(5, 8);',
    desc: '威力5を8回。撃破した後の残りは次の階層の敵に当たる',
  ),
  megaton(
    label: 'メガトン',
    category: BlockCategory.attack,
    rarity: Rarity.ssr,
    costGb: 5,
    power: 100,
    code: 'megaton(100);',
    desc: '威力100。5GBのRAMが必要',
  ),
  bossKiller(
    label: 'ボスキラー',
    category: BlockCategory.attack,
    rarity: Rarity.sr,
    costGb: 3,
    power: 30,
    effect: BlockEffect.bossHunter,
    mul: 4,
    code: 'bosskill(30);',
    desc: '威力30。大ボスにはx4',
  ),
  blitz(
    label: '電撃戦',
    category: BlockCategory.attack,
    rarity: Rarity.sr,
    costGb: 3,
    power: 25,
    effect: BlockEffect.firstStrike,
    mul: 5,
    code: 'blitz(25);',
    desc: '威力25。その階層で最初の一撃ならx5',
  ),
  fullPower(
    label: 'フルパワー',
    category: BlockCategory.attack,
    rarity: Rarity.r,
    costGb: 2.5,
    power: 24,
    effect: BlockEffect.opener,
    threshold: 1.0,
    mul: 3,
    code: 'full(24);',
    desc: '威力24。敵のHPが満タンならx3',
  ),
  lastStand(
    label: '背水',
    category: BlockCategory.attack,
    rarity: Rarity.r,
    costGb: 3,
    power: 24,
    effect: BlockEffect.lastSpurt,
    threshold: 5,
    mul: 5,
    code: 'last_stand(24);',
    desc: '威力24。残り時間が5秒以下ならx5',
  ),
  parallelHit(
    label: '並列攻撃',
    category: BlockCategory.attack,
    rarity: Rarity.r,
    costGb: 2,
    power: 7,
    effect: BlockEffect.parallel,
    code: 'parallel(7 * files);',
    desc: '威力7×実行中のファイル数',
  ),
  solo(
    label: '一点集中',
    category: BlockCategory.attack,
    rarity: Rarity.r,
    costGb: 2,
    power: 24,
    effect: BlockEffect.solo,
    threshold: 1,
    mul: 2,
    code: 'solo(24);',
    desc: '威力24。このファイルがこのブロックだけならx2',
  ),

  rush(
    label: 'ラッシュ',
    category: BlockCategory.attack,
    rarity: Rarity.ssr,
    costGb: 3,
    power: 20,
    effect: BlockEffect.combo,
    code: 'rush(20);',
    desc: '威力20。前のコンボ系以降に実行した攻撃・必殺1回につき威力+20',
  ),
  judgement(
    label: '断罪',
    category: BlockCategory.attack,
    rarity: Rarity.ssr,
    costGb: 4,
    power: 30,
    effect: BlockEffect.execute,
    threshold: 0.5,
    mul: 3,
    code: 'judge(30);',
    desc: '威力30。敵のHPが50%以下ならx3',
  ),
  gigaBreak(
    label: 'ギガブレイク',
    category: BlockCategory.attack,
    rarity: Rarity.xr,
    costGb: 6,
    power: 130,
    code: 'giga(130);',
    desc: '威力130。6GBのRAMが必要',
  ),
  hunter(
    label: 'ハンター',
    category: BlockCategory.attack,
    rarity: Rarity.ssr,
    costGb: 5,
    power: 40,
    effect: BlockEffect.sniper,
    mul: 3,
    code: 'hunt(40);',
    desc: '威力40。中ボスと大ボスにはx3',
  ),
  meteor(
    label: 'メテオ',
    category: BlockCategory.attack,
    rarity: Rarity.ssr,
    costGb: 5,
    power: 30,
    hits: 4,
    code: 'meteor(30, 4);',
    desc: '威力30を4回',
  ),

  // ==== 必殺 (special) =======================================================

  worm(
    label: 'ワーム',
    category: BlockCategory.special,
    rarity: Rarity.r,
    costGb: 2,
    power: 5,
    effect: BlockEffect.virus,
    ticks: 8,
    interval: 1,
    code: 'worm(5, 8s);',
    desc: '1秒ごとに5ダメージを8回。階層が変わると消える。重ねがけ可',
  ),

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
    ticks: 5,
    interval: 1,
    code: 'virus(12, 5s);',
    desc: '1秒ごとに12ダメージを5回。階層が変わると消える。重ねがけ可',
  ),
  trojan(
    label: 'トロイの木馬',
    category: BlockCategory.special,
    rarity: Rarity.sr,
    costGb: 4,
    power: 25,
    effect: BlockEffect.virus,
    ticks: 3,
    interval: 1,
    code: 'trojan(25, 3s);',
    desc: '1秒ごとに25ダメージを3回。階層が変わると消える。重ねがけ可',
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
    code: 'bomb(70, 2s);',
    desc: '2秒後に70ダメージ。階層が変わると消える。重ねがけ可',
  ),
  bufferOverrun(
    label: 'バッファオーバーラン',
    category: BlockCategory.special,
    rarity: Rarity.r,
    costGb: 3,
    power: 5,
    effect: BlockEffect.overflow,
    perUnit: 2,
    code: 'overrun(5 + time * 2);',
    desc: '威力5＋残り時間1秒につき+2（30秒なら65）',
  ),
  guillotine(
    label: 'ギロチン',
    category: BlockCategory.special,
    rarity: Rarity.sr,
    costGb: 4,
    power: 30,
    effect: BlockEffect.execute,
    threshold: 0.4,
    mul: 4,
    code: 'guillotine(30);',
    desc: '威力30。敵のHPが40%以下ならx4',
  ),
  wipeOut(
    label: '一掃',
    category: BlockCategory.special,
    rarity: Rarity.sr,
    costGb: 4,
    power: 50,
    effect: BlockEffect.mobHunter,
    mul: 1.5,
    code: 'wipe(50);',
    desc: '威力50。通常の敵にはx1.5',
  ),
  ddos(
    label: 'DDoS',
    category: BlockCategory.special,
    rarity: Rarity.sr,
    costGb: 4,
    power: 4,
    hits: 20,
    code: 'ddos(4, 20);',
    desc: '威力4を20回。撃破した後の残りは次の階層の敵に当たる',
  ),
  stackOverflow(
    label: 'スタックオーバーフロー',
    category: BlockCategory.special,
    rarity: Rarity.sr,
    costGb: 4,
    power: 20,
    effect: BlockEffect.stack,
    perUnit: 20,
    cap: 80,
    code: 'stack_over(20);',
    desc: '威力20。この階層で実行するたびに威力+20（最大100）',
  ),
  deepDive(
    label: 'ディープダイブ',
    category: BlockCategory.special,
    rarity: Rarity.ssr,
    costGb: 5,
    power: 20,
    effect: BlockEffect.floorScale,
    perUnit: 10,
    code: 'dive(20 + floor / 10);',
    desc: '威力20＋10階層ごとに+1（1000Fで120）',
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
    code: 'overflow(time);',
    desc: '威力10＋残り時間1秒につき+3（30秒なら100）',
  ),
  finale(
    label: 'フィナーレ',
    category: BlockCategory.special,
    rarity: Rarity.lr,
    costGb: 4,
    power: 15,
    effect: BlockEffect.finale,
    code: 'finale(15 * size);',
    desc: '威力15×このファイルのブロック数',
  ),
  tripleStrike(
    label: '3連撃',
    category: BlockCategory.special,
    rarity: Rarity.lr,
    costGb: 6,
    power: 35,
    hits: 3,
    code: 'triple_strike(35);',
    desc: '威力35を3回',
  ),
  ransomware(
    label: 'ランサムウェア',
    category: BlockCategory.special,
    rarity: Rarity.lr,
    costGb: 5,
    power: 11,
    effect: BlockEffect.virus,
    ticks: 10,
    interval: 1,
    code: 'ransom(11, 10s);',
    desc: '1秒ごとに11ダメージを10回。階層が変わると消える。重ねがけ可',
  ),
  grandFinale(
    label: 'グランドフィナーレ',
    category: BlockCategory.special,
    rarity: Rarity.xr,
    costGb: 6,
    power: 22,
    effect: BlockEffect.finale,
    code: 'grand(22 * size);',
    desc: '威力22×このファイルのブロック数',
  ),
  hyperCombo(
    label: 'ハイパーコンボ',
    category: BlockCategory.special,
    rarity: Rarity.lr,
    costGb: 5,
    power: 30,
    effect: BlockEffect.combo,
    code: 'hyper_combo(30);',
    desc: '威力30。前のコンボ系以降に実行した攻撃・必殺1回につき威力+30',
  ),
  bossBuster(
    label: 'ボスバスター',
    category: BlockCategory.special,
    rarity: Rarity.lr,
    costGb: 6,
    power: 60,
    effect: BlockEffect.sniper,
    mul: 3,
    code: 'buster(60);',
    desc: '威力60。中ボスと大ボスにはx3',
  ),
  fullBurst(
    label: 'フルバースト',
    category: BlockCategory.special,
    rarity: Rarity.lr,
    costGb: 6,
    power: 20,
    hits: 6,
    code: 'burst(20, 6);',
    desc: '威力20を6回',
  ),
  kernelPanic(
    label: 'カーネルパニック',
    category: BlockCategory.special,
    rarity: Rarity.xr,
    costGb: 6,
    power: 110,
    effect: BlockEffect.pierce,
    code: 'panic(110);',
    desc: '威力110。撃破して余ったダメージは次の階層の敵に当たる',
  ),
  multiThread(
    label: 'マルチスレッド',
    category: BlockCategory.special,
    rarity: Rarity.ssr,
    costGb: 6,
    power: 15,
    effect: BlockEffect.parallel,
    code: 'threads(15 * files);',
    desc: '威力15×実行中のファイル数',
  ),
  zeroDay(
    label: 'ゼロデイ',
    category: BlockCategory.special,
    rarity: Rarity.ssr,
    costGb: 5,
    power: 30,
    effect: BlockEffect.firstStrike,
    mul: 6,
    code: 'zero_day(30);',
    desc: '威力30。その階層で最初の一撃ならx6',
  ),

  // ==== 特殊 (MOD) ===========================================================

  tweak(
    label: '微調整',
    category: BlockCategory.mod,
    rarity: Rarity.c,
    costGb: 0.5,
    powerBonus: 0.2,
    code: 'tweak.next();',
    desc: '次の攻撃の威力+20%',
  ),
  tuning(
    label: 'チューニング',
    category: BlockCategory.mod,
    rarity: Rarity.c,
    costGb: 0.5,
    speedBonus: 0.2,
    code: 'tune.next();',
    desc: '次の攻撃の処理速度+20%',
  ),
  minify(
    label: 'ミニファイ',
    category: BlockCategory.mod,
    rarity: Rarity.c,
    costGb: 0.5,
    powerBonus: 0.1,
    speedBonus: 0.1,
    code: 'minify.next();',
    desc: '次の攻撃の威力+10%、処理速度+10%',
  ),
  compress(
    label: '圧縮',
    category: BlockCategory.mod,
    rarity: Rarity.c,
    costGb: 0.5,
    powerBonus: -0.2,
    speedBonus: 0.4,
    code: 'compress.next();',
    desc: '次の攻撃の処理速度+40%、威力-20%',
  ),
  underclock(
    label: 'アンダークロック',
    category: BlockCategory.mod,
    rarity: Rarity.uc,
    costGb: 0.5,
    powerBonus: 0.5,
    speedBonus: -0.4,
    code: 'underclock.next();',
    desc: '次の攻撃の威力+50%、処理速度-40%',
  ),
  focus(
    label: '集中',
    category: BlockCategory.mod,
    rarity: Rarity.c,
    costGb: 1,
    powerBonus: 0.4,
    code: 'focus.next();',
    desc: '次の攻撃の威力+40%',
  ),
  lightweight(
    label: '軽量化',
    category: BlockCategory.mod,
    rarity: Rarity.c,
    costGb: 1,
    powerBonus: -0.3,
    speedBonus: 0.6,
    code: 'light.next();',
    desc: '次の攻撃の処理速度+60%、威力-30%',
  ),
  split(
    label: '分割',
    category: BlockCategory.mod,
    rarity: Rarity.c,
    costGb: 1,
    powerBonus: -0.5,
    extraHits: 1,
    code: 'split.next();',
    desc: '次の攻撃のヒット数+1、威力-50%',
  ),
  cache(
    label: 'キャッシュ',
    category: BlockCategory.mod,
    rarity: Rarity.c,
    costGb: 1,
    powerBonus: 0.2,
    speedBonus: 0.15,
    code: 'cache.next();',
    desc: '次の攻撃の威力+20%、処理速度+15%',
  ),
  garbageCollect(
    label: 'ガベージコレクト',
    category: BlockCategory.mod,
    rarity: Rarity.c,
    costGb: 1,
    powerBonus: 0.1,
    speedBonus: 0.3,
    code: 'gc.next();',
    desc: '次の攻撃の威力+10%、処理速度+30%',
  ),
  idling(
    label: 'アイドリング',
    category: BlockCategory.mod,
    rarity: Rarity.c,
    costGb: 1,
    effect: BlockEffect.warmUp,
    perUnit: 0.05,
    cap: 0.25,
    code: 'idle.up();',
    desc: 'この階層の間、このファイルの処理速度+5%（最大+25%）',
  ),

  overload(
    label: 'オーバーロード',
    category: BlockCategory.mod,
    rarity: Rarity.uc,
    costGb: 1,
    powerBonus: 0.5,
    speedBonus: -0.2,
    code: 'overload.next();',
    desc: '次の攻撃の威力+50%、処理速度-20%',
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
    code: 'firewall.on();',
    desc: 'シールド+1（最大2）。ボスの妨害スキルを1回防ぐ。階層が変わると消える',
  ),

  /// spec: next block's processing speed +30%. Cost 1GB is a PLACEHOLDER.
  clockUp(
    label: 'クロックアップ',
    category: BlockCategory.mod,
    rarity: Rarity.uc,
    costGb: 1,
    speedBonus: clockUpSpeedBonus,
    code: 'clock.up();',
    desc: '次の攻撃の処理速度+30%',
  ),
  prefetch(
    label: 'プリフェッチ',
    category: BlockCategory.mod,
    rarity: Rarity.uc,
    costGb: 1,
    speedBonus: 0.5,
    code: 'prefetch.next();',
    desc: '次の攻撃の処理速度+50%',
  ),
  inlineExpand(
    label: 'インライン展開',
    category: BlockCategory.mod,
    rarity: Rarity.uc,
    costGb: 1,
    powerBonus: 0.7,
    speedBonus: -0.3,
    code: 'inline.next();',
    desc: '次の攻撃の威力+70%、処理速度-30%',
  ),
  powerUp(
    label: 'パワーアップ',
    category: BlockCategory.mod,
    rarity: Rarity.uc,
    costGb: 1.5,
    powerBonus: 0.7,
    code: 'power.next();',
    desc: '次の攻撃の威力+70%',
  ),
  refactor(
    label: 'リファクタ',
    category: BlockCategory.mod,
    rarity: Rarity.uc,
    costGb: 1.5,
    powerBonus: 0.4,
    speedBonus: 0.2,
    code: 'refactor.next();',
    desc: '次の攻撃の威力+40%、処理速度+20%',
  ),
  pipeline(
    label: 'パイプライン',
    category: BlockCategory.mod,
    rarity: Rarity.r,
    costGb: 1.5,
    powerBonus: -0.4,
    speedBonus: 0.2,
    extraHits: 1,
    code: 'pipe.next();',
    desc: '次の攻撃のヒット数+1、威力-40%、処理速度+20%',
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
    rarity: Rarity.uc,
    costGb: 2,
    effect: BlockEffect.warmUp,
    perUnit: warmUpStep,
    cap: warmUpMax,
    code: 'warm.up();',
    desc: 'この階層の間、このファイルの処理速度+10%（最大+50%）',
  ),
  duplex(
    label: '二重化',
    category: BlockCategory.mod,
    rarity: Rarity.uc,
    costGb: 2,
    powerBonus: -0.3,
    extraHits: 1,
    code: 'duplex.next();',
    desc: '次の攻撃のヒット数+1、威力-30%',
  ),
  precise(
    label: '精密',
    category: BlockCategory.mod,
    rarity: Rarity.r,
    costGb: 2,
    powerBonus: 0.8,
    code: 'precise.next();',
    desc: '次の攻撃の威力+80%',
  ),
  backtrack(
    label: 'バックトラック',
    category: BlockCategory.mod,
    rarity: Rarity.r,
    costGb: 2,
    effect: BlockEffect.loop,
    ticks: 2,
    code: 'repeat(prev2);',
    desc: '2つ前のブロックをもう一度実行',
  ),

  /// spec: next block's attack power x2, cost 2GB.
  boost(
    label: '増幅',
    category: BlockCategory.mod,
    rarity: Rarity.r,
    costGb: 2,
    powerBonus: 1.0,
    code: 'boost.next();',
    desc: '次の攻撃の威力+100%（x2）。重ねると+100%ずつ足される',
  ),
  heavyCharge(
    label: 'ヘビーチャージ',
    category: BlockCategory.mod,
    rarity: Rarity.ssr,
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
    rarity: Rarity.r,
    costGb: 2,
    effect: BlockEffect.loop,
    ticks: 1,
    code: 'repeat(prev);',
    desc: '直前のブロックをもう一度実行',
  ),
  focusBeam(
    label: '集束',
    category: BlockCategory.mod,
    rarity: Rarity.sr,
    costGb: 2,
    powerBonus: 1.2,
    speedBonus: -0.2,
    code: 'beam.next();',
    desc: '次の攻撃の威力+120%、処理速度-20%',
  ),
  overclock(
    label: 'オーバークロック',
    category: BlockCategory.mod,
    rarity: Rarity.sr,
    costGb: 2.5,
    powerBonus: 0.2,
    speedBonus: 0.6,
    code: 'overclock.next();',
    desc: '次の攻撃の威力+20%、処理速度+60%',
  ),
  threadSplit(
    label: 'スレッド分割',
    category: BlockCategory.mod,
    rarity: Rarity.sr,
    costGb: 2.5,
    powerBonus: -0.2,
    extraHits: 1,
    code: 'thread.next();',
    desc: '次の攻撃のヒット数+1、威力-20%',
  ),
  booster(
    label: 'ブースター',
    category: BlockCategory.mod,
    rarity: Rarity.sr,
    costGb: 2.5,
    powerBonus: 1.3,
    code: 'booster.next();',
    desc: '次の攻撃の威力+130%',
  ),
  compile(
    label: 'コンパイル',
    category: BlockCategory.mod,
    rarity: Rarity.ssr,
    costGb: 3,
    powerBonus: 1.0,
    speedBonus: 0.2,
    code: 'compile.next();',
    desc: '次の攻撃の威力+100%、処理速度+20%',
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
  ),
  jit(
    label: 'JITコンパイル',
    category: BlockCategory.mod,
    rarity: Rarity.lr,
    costGb: 2,
    speedBonus: 1.0,
    code: 'jit.next();',
    desc: '次の攻撃の処理速度+100%',
  ),
  overdrive(
    label: 'オーバードライブ',
    category: BlockCategory.mod,
    rarity: Rarity.lr,
    costGb: 3,
    powerBonus: 1.5,
    speedBonus: -0.2,
    code: 'overdrive.next();',
    desc: '次の攻撃の威力+150%、処理速度-20%',
  ),
  fullThrottle(
    label: 'フルスロットル',
    category: BlockCategory.mod,
    rarity: Rarity.ssr,
    costGb: 3,
    effect: BlockEffect.warmUp,
    perUnit: 0.2,
    cap: 0.6,
    code: 'throttle.up();',
    desc: 'この階層の間、このファイルの処理速度+20%（最大+60%）',
  ),
  timeExtend(
    label: 'タイムエクステンド',
    category: BlockCategory.mod,
    rarity: Rarity.xr,
    costGb: 3,
    effect: BlockEffect.timeExtend,
    perUnit: 2,
    cap: 6,
    code: 'timer.extend(2s);',
    desc: '階層の制限時間+2秒（1階層で最大+6秒）',
  ),
  limitBreak(
    label: 'リミッター解除',
    category: BlockCategory.mod,
    rarity: Rarity.xr,
    costGb: 4,
    powerBonus: 2.5,
    speedBonus: -0.5,
    code: 'limit.off();',
    desc: '次の攻撃の威力+250%、処理速度-50%',
  ),
  multiplex(
    label: '多重化',
    category: BlockCategory.mod,
    rarity: Rarity.xr,
    costGb: 5,
    powerBonus: -0.5,
    extraHits: 2,
    code: 'multiplex.next();',
    desc: '次の攻撃のヒット数+2、威力-50%',
  ),
  hyperThread(
    label: 'ハイパースレッド',
    category: BlockCategory.mod,
    rarity: Rarity.lr,
    costGb: 4,
    powerBonus: 0.6,
    speedBonus: 0.6,
    code: 'hyper.next();',
    desc: '次の攻撃の威力+60%、処理速度+60%',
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
    this.mul = 1,
    this.threshold = 0,
    this.perUnit = 0,
    this.ticks = 0,
    this.interval = 0,
    this.cap = 0,
  });

  final String label;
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

  /// MOD: extra hits for the next attack.
  final int extraHits;

  final BlockEffect effect;

  /// Damage multiplier when the effect's condition holds.
  final double mul;

  /// Condition for the effect: an HP ratio, seconds left or a block count.
  final double threshold;

  /// Amount per unit for scaling effects (power per second, floors per +1,
  /// speed per run, seconds per run...).
  final double perUnit;

  /// Virus: number of ticks. Loop: how many blocks back it reaches.
  final int ticks;

  /// Virus: seconds between ticks.
  final double interval;

  /// Upper limit for stacking power, warm-up speed or extra time per floor.
  final double cap;

  /// Statement shown in the code view (通常表示).
  final String code;

  /// One-line effect text for the code list.
  final String desc;

  /// Attack and special blocks use up the pending MOD bonuses.
  bool get isAction => category != BlockCategory.mod;

  bool get isAttack => isAction;

  /// True for loop-like MOD blocks (ループ, バックトラック).
  bool get isLoop => effect == BlockEffect.loop;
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

/// Highest fusion level. Each fusion uses up one spare copy of the same
/// block and adds +1.
const int maxBlockLevel = 10;

/// Each +1 raises a block's effect numbers by this share of the base value,
/// so +10 doubles them.
const double levelStep = 0.1;

/// Multiplier for the effect numbers of a block at fusion [level]:
/// 1 + 0.1 x level (+0: x1.0, +5: x1.5, +10: x2.0).
double levelFactor(int level) => 1 + levelStep * level.clamp(0, maxBlockLevel);

/// A block's effect numbers at a fusion level.
///
/// What fusion raises (x [levelFactor]):
/// - attack and special blocks: power (per hit, per virus tick), and the
///   power growth of 蓄積 (stack) and オーバーフロー (overflow) blocks;
/// - MOD blocks: power and speed bonuses that are above zero (penalties stay
///   the same), the speed of ウォームアップ blocks and the extra time of
///   タイムエクステンド, with their caps, and the shield cap of ファイアウォール
///   (rounded down, so +5 and +10 each add one shield).
/// Multipliers, conditions, hit counts and loops do not change.
extension BlockLevel on BlockType {
  bool get _scalesPerUnit => switch (effect) {
    BlockEffect.stack ||
    BlockEffect.overflow ||
    BlockEffect.warmUp ||
    BlockEffect.timeExtend => true,
    _ => false,
  };

  int powerAt(int level) => (power * levelFactor(level)).round();

  double powerBonusAt(int level) =>
      powerBonus > 0 ? powerBonus * levelFactor(level) : powerBonus;

  double speedBonusAt(int level) =>
      speedBonus > 0 ? speedBonus * levelFactor(level) : speedBonus;

  double perUnitAt(int level) =>
      _scalesPerUnit ? perUnit * levelFactor(level) : perUnit;

  double capAt(int level) => _scalesPerUnit || effect == BlockEffect.firewall
      ? cap * levelFactor(level)
      : cap;

  /// ファイアウォール: most shields held at fusion [level].
  int shieldCapAt(int level) => (capAt(level) + 1e-9).floor();
}
