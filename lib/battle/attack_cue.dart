import 'blocks.dart';

enum Voice {
  laser,
  punch,
  fire,
  bits,
  wind,
  blade,
  chime,
  lock,
  crash,
  rise,
  spark,
  gravity,
}

/// One score for the animation and the synthesized sound. Beats are
/// audiovisual accents, independent of the engine's damage calculation.
enum AttackCue {
  normalAttack(BlockType.normalAttack, 0xff44eaff, Voice.laser, 880, 1),
  jab(BlockType.jab, 0xffffe785, Voice.punch, 310, 1),
  rapidShot(BlockType.rapidShot, 0xff42ffb6, Voice.fire, 620, 3),
  debugHit(BlockType.debugHit, 0xffaaff3b, Voice.bits, 1250, 2),
  straight(BlockType.straight, 0xff8abaff, Voice.laser, 510, 1),
  doubleTap(BlockType.doubleTap, 0xffff87ba, Voice.fire, 950, 2),
  mobSweep(BlockType.mobSweep, 0xff87ffdc, Voice.wind, 540, 3),
  finisher(BlockType.finisher, 0xffff5263, Voice.blade, 730, 1),
  ambush(BlockType.ambush, 0xffae8cff, Voice.wind, 820, 1),
  link(BlockType.link, 0xff7ffff6, Voice.chime, 490, 3),
  heavyAttack(BlockType.heavyAttack, 0xffff973d, Voice.punch, 180, 1),
  sniper(BlockType.sniper, 0xff52eeff, Voice.lock, 1720, 1),
  execute(BlockType.execute, 0xffff3568, Voice.blade, 530, 2),
  firstStrike(BlockType.firstStrike, 0xffffff90, Voice.laser, 1450, 2),
  triple(BlockType.triple, 0xff43ffbb, Voice.fire, 730, 3),
  bossAim(BlockType.bossAim, 0xffff6854, Voice.lock, 960, 2),
  sweepAll(BlockType.sweepAll, 0xffffa541, Voice.wind, 610, 2),
  breaker(BlockType.breaker, 0xff5daaff, Voice.crash, 380, 2),
  lastSpurt(BlockType.lastSpurt, 0xffffd65e, Voice.rise, 320, 3),
  deepStrike(BlockType.deepStrike, 0xff457fff, Voice.punch, 225, 2),
  accumulate(BlockType.accumulate, 0xff45ffe2, Voice.rise, 245, 4),
  pierce(BlockType.pierce, 0xff69dbff, Voice.laser, 1220, 1),
  hardHit(BlockType.hardHit, 0xffffc766, Voice.punch, 275, 2),
  combo(BlockType.combo, 0xffff6a89, Voice.punch, 385, 3),
  crusher(BlockType.crusher, 0xffff9845, Voice.crash, 290, 2),
  machineGun(BlockType.machineGun, 0xffffc75c, Voice.fire, 440, 8),
  megaton(BlockType.megaton, 0xffff641e, Voice.crash, 140, 1),
  bossKiller(BlockType.bossKiller, 0xffff3048, Voice.lock, 680, 3),
  blitz(BlockType.blitz, 0xffe1fdff, Voice.spark, 1540, 4),
  fullPower(BlockType.fullPower, 0xffffd02d, Voice.rise, 180, 2),
  lastStand(BlockType.lastStand, 0xffff3259, Voice.punch, 160, 3),
  parallelHit(BlockType.parallelHit, 0xff57e9ff, Voice.laser, 695, 2),
  solo(BlockType.solo, 0xffffffff, Voice.lock, 1310, 1),
  rush(BlockType.rush, 0xffff6b30, Voice.wind, 890, 5),
  judgement(BlockType.judgement, 0xfffff190, Voice.chime, 550, 3),
  gigaBreak(BlockType.gigaBreak, 0xffff3576, Voice.crash, 115, 3),
  hunter(BlockType.hunter, 0xff91ff5e, Voice.lock, 1140, 3),
  meteor(BlockType.meteor, 0xffff8640, Voice.crash, 240, 4),
  worm(BlockType.worm, 0xffadff41, Voice.bits, 390, 5),
  doubleStrike(BlockType.doubleStrike, 0xff66eaff, Voice.blade, 790, 2),
  virus(BlockType.virus, 0xff69ff66, Voice.bits, 1120, 4),
  trojan(BlockType.trojan, 0xffff983f, Voice.bits, 510, 3),
  logicBomb(BlockType.logicBomb, 0xffff563c, Voice.spark, 720, 3),
  bufferOverrun(BlockType.bufferOverrun, 0xff5afaff, Voice.bits, 860, 6),
  guillotine(BlockType.guillotine, 0xffff1f61, Voice.blade, 340, 1),
  wipeOut(BlockType.wipeOut, 0xff43ffce, Voice.wind, 460, 1),
  ddos(BlockType.ddos, 0xff68deff, Voice.bits, 1580, 10),
  stackOverflow(BlockType.stackOverflow, 0xffffa62c, Voice.rise, 405, 5),
  deepDive(BlockType.deepDive, 0xff448eff, Voice.wind, 325, 3),
  overflow(BlockType.overflow, 0xff44ddff, Voice.wind, 680, 4),
  finale(BlockType.finale, 0xffffe472, Voice.chime, 660, 5),
  tripleStrike(BlockType.tripleStrike, 0xff74ffdf, Voice.blade, 1050, 3),
  ransomware(BlockType.ransomware, 0xffff285e, Voice.bits, 280, 4),
  grandFinale(BlockType.grandFinale, 0xffffb63a, Voice.chime, 784, 7),
  hyperCombo(BlockType.hyperCombo, 0xffff49d9, Voice.punch, 440, 6),
  bossBuster(BlockType.bossBuster, 0xffff8043, Voice.crash, 190, 3),
  fullBurst(BlockType.fullBurst, 0xffffe447, Voice.fire, 320, 6),
  kernelPanic(BlockType.kernelPanic, 0xffff154b, Voice.spark, 430, 6),
  multiThread(BlockType.multiThread, 0xff66ffed, Voice.spark, 980, 4),
  zeroDay(BlockType.zeroDay, 0xffbb9aff, Voice.bits, 1960, 2),
  eclipse(BlockType.eclipse, 0xffa876ff, Voice.gravity, 370, 4),
  singularity(BlockType.singularity, 0xff46eeff, Voice.gravity, 130, 1);

  const AttackCue(this.chip, this.argb, this.voice, this.hz, this.beats);
  final BlockType chip;
  final int argb, beats;
  final Voice voice;
  final double hz;

  int get tier => chip.rarity.index;
  double get seconds => .24 + tier * .048;
  double get beatGap => seconds * .46 / beats;
  static final byChip = {for (final cue in values) cue.chip: cue};
}
