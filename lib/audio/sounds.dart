import 'dart:math' as math;
import 'dart:typed_data';

import '../battle/attack_cue.dart';
import '../battle/balance.dart';
import '../battle/blocks.dart';
import 'synth.dart';

/// Sound effects. Each is synthesized by [renderSfx]; see sound.dart for
/// where they play.
enum Sfx {
  /// Light button press.
  tap,

  /// A screen or dialog opens / closes.
  open,
  back,

  /// Bottom tab bar.
  tab,

  /// A switch or option in the settings.
  toggle,

  /// Something could not be done (not enough gold, RAM over, ...).
  error,

  /// Picking up a chip or part ("カチ"), snapping it into a slot
  /// ("カチャッ"), putting it back where it came from.
  dragStart,
  drop,
  cancel,

  /// Fitting / removing hardware, or a program into the device: a latch
  /// clicking shut ("カチャッ") / springing open ("チャカッ").
  equip,
  unequip,

  /// Gold spent / gold received.
  buy,
  reward,

  /// Fusion (+1) and synthesis.
  fuse,

  /// Gacha: start, typing ticks, the rarity "signal" line.
  gachaStart,
  typeTick,
  signal,

  /// Gacha reveal by best rarity. Rarer is longer and brighter.
  revealC,
  revealR,
  revealSR,
  revealSSR,
  revealLR,
  revealXR,

  /// Battle.
  dive,
  hit,
  heavyHit,
  chipRun,
  enemyDown,

  /// A mid-boss / big boss destroyed. Longer than [enemyDown]; the battle
  /// waits for it before the next floor ([defeatHold]).
  midBossDown,
  bossDown,

  /// The alarm when a mid-boss ("WARNING") / big boss ("EMERGENCY")
  /// appears. As long as the red alert on screen ([alertSeconds]).
  midBossAlert,
  bossAlert,
  disrupt,
  timeWarn,
  victory,
  defeat,

  /// The combo's damage bonus going up, a little higher each time, and the
  /// milestones: every 100 hits, and 1000.
  comboUp1,
  comboUp2,
  comboUp3,
  comboUp4,
  comboBig,
  comboMax,

  attackNormalAttack(AttackCue.normalAttack),
  attackJab(AttackCue.jab),
  attackRapidShot(AttackCue.rapidShot),
  attackDebugHit(AttackCue.debugHit),
  attackStraight(AttackCue.straight),
  attackDoubleTap(AttackCue.doubleTap),
  attackMobSweep(AttackCue.mobSweep),
  attackFinisher(AttackCue.finisher),
  attackAmbush(AttackCue.ambush),
  attackLink(AttackCue.link),
  attackHeavyAttack(AttackCue.heavyAttack),
  attackSniper(AttackCue.sniper),
  attackExecute(AttackCue.execute),
  attackFirstStrike(AttackCue.firstStrike),
  attackTriple(AttackCue.triple),
  attackBossAim(AttackCue.bossAim),
  attackSweepAll(AttackCue.sweepAll),
  attackBreaker(AttackCue.breaker),
  attackLastSpurt(AttackCue.lastSpurt),
  attackDeepStrike(AttackCue.deepStrike),
  attackAccumulate(AttackCue.accumulate),
  attackPierce(AttackCue.pierce),
  attackHardHit(AttackCue.hardHit),
  attackCombo(AttackCue.combo),
  attackCrusher(AttackCue.crusher),
  attackMachineGun(AttackCue.machineGun),
  attackMegaton(AttackCue.megaton),
  attackBossKiller(AttackCue.bossKiller),
  attackBlitz(AttackCue.blitz),
  attackFullPower(AttackCue.fullPower),
  attackLastStand(AttackCue.lastStand),
  attackParallelHit(AttackCue.parallelHit),
  attackSolo(AttackCue.solo),
  attackRush(AttackCue.rush),
  attackJudgement(AttackCue.judgement),
  attackGigaBreak(AttackCue.gigaBreak),
  attackHunter(AttackCue.hunter),
  attackMeteor(AttackCue.meteor),
  attackWorm(AttackCue.worm),
  attackDoubleStrike(AttackCue.doubleStrike),
  attackVirus(AttackCue.virus),
  attackTrojan(AttackCue.trojan),
  attackLogicBomb(AttackCue.logicBomb),
  attackBufferOverrun(AttackCue.bufferOverrun),
  attackGuillotine(AttackCue.guillotine),
  attackWipeOut(AttackCue.wipeOut),
  attackDdos(AttackCue.ddos),
  attackStackOverflow(AttackCue.stackOverflow),
  attackDeepDive(AttackCue.deepDive),
  attackOverflow(AttackCue.overflow),
  attackFinale(AttackCue.finale),
  attackTripleStrike(AttackCue.tripleStrike),
  attackRansomware(AttackCue.ransomware),
  attackGrandFinale(AttackCue.grandFinale),
  attackHyperCombo(AttackCue.hyperCombo),
  attackBossBuster(AttackCue.bossBuster),
  attackFullBurst(AttackCue.fullBurst),
  attackKernelPanic(AttackCue.kernelPanic),
  attackMultiThread(AttackCue.multiThread),
  attackZeroDay(AttackCue.zeroDay),
  attackEclipse(AttackCue.eclipse),
  attackSingularity(AttackCue.singularity),
  attackRailgun(AttackCue.railgun),
  attackGatling(AttackCue.gatling),
  attackChainsaw(AttackCue.chainsaw),
  attackSonicEdge(AttackCue.sonicEdge),
  attackCounterShell(AttackCue.counterShell),
  attackBotnet(AttackCue.botnet),
  attackPacketStorm(AttackCue.packetStorm),
  attackThermalRunaway(AttackCue.thermalRunaway),
  attackDarkWeb(AttackCue.darkWeb),
  attackFollowUp(AttackCue.followUp),
  attackShader(AttackCue.shader),
  attackMacro(AttackCue.macro),
  attackBarrierCode(AttackCue.barrierCode),
  attackInterleave(AttackCue.interleave),
  attackOrbitalLaser(AttackCue.orbitalLaser),
  attackMissilePod(AttackCue.missilePod),
  attackAssassinCode(AttackCue.assassinCode),
  attackDragonFang(AttackCue.dragonFang),
  attackTimeBomb(AttackCue.timeBomb),
  attackRayTracing(AttackCue.rayTracing),
  attackMirrorSite(AttackCue.mirrorSite),
  attackCascade(AttackCue.cascade),
  attackFlashMemory(AttackCue.flashMemory),
  attackTrigger(AttackCue.trigger),
  attackFortress(AttackCue.fortress),
  attackQubit(AttackCue.qubit),
  attackBlackout(AttackCue.blackout),
  attackPlasmaLance(AttackCue.plasmaLance),
  attackHundredFists(AttackCue.hundredFists),
  attackTitanKiller(AttackCue.titanKiller),
  attackBlueScreen(AttackCue.blueScreen),
  attackRootkit(AttackCue.rootkit),
  attackShieldBash(AttackCue.shieldBash),
  attackTeraflop(AttackCue.teraflop),
  attackNeuralNet(AttackCue.neuralNet),
  attackParallelWorld(AttackCue.parallelWorld),
  attackTimeLeap(AttackCue.timeLeap),
  attackZeroLatency(AttackCue.zeroLatency),
  attackSkyfall(AttackCue.skyfall),
  attackThousandBlades(AttackCue.thousandBlades),
  attackSeverance(AttackCue.severance),
  attackHadesGate(AttackCue.hadesGate),
  attackStormEmperor(AttackCue.stormEmperor),
  attackFrostDomain(AttackCue.frostDomain),
  attackSpacetimePress(AttackCue.spacetimePress),
  attackGodspeed(AttackCue.godspeed),
  attackOmegaCode(AttackCue.omegaCode),
  attackBigBang(AttackCue.bigBang),
  attackGenesisEngine(AttackCue.genesisEngine),
  attackCoreOfAll(AttackCue.coreOfAll),
  attackUppercut(AttackCue.uppercut),
  attackWindSickle(AttackCue.windSickle),
  attackComboBreak(AttackCue.comboBreak),
  attackSyncAttack(AttackCue.syncAttack),
  attackStardust(AttackCue.stardust),
  attackComboBurst(AttackCue.comboBurst),
  attackRhythmHack(AttackCue.rhythmHack),
  attackFeedback(AttackCue.feedback),
  attackBeatCrash(AttackCue.beatCrash),
  attackCountUp(AttackCue.countUp),
  attackTempoUp(AttackCue.tempoUp),
  attackComboKeep(AttackCue.comboKeep),
  attackComboDrive(AttackCue.comboDrive),
  attackComboCharge(AttackCue.comboCharge),
  attackFever(AttackCue.fever),
  attackComboInject(AttackCue.comboInject);

  const Sfx([this.cue]);
  final AttackCue? cue;
  static final attacks = {
    for (final fx in values)
      if (fx.cue != null) fx.cue!: fx,
  };
}

/// When each explosion of a destroyed mid-boss / big boss goes off, in
/// seconds: "バン、バン、バン、バン" and a last, biggest one. The battle
/// screen flashes a burst at the same moments.
const List<double> midBossBlasts = [0, 0.26, 0.52, 0.86];
const List<double> bossBlasts = [0, 0.24, 0.48, 0.72, 0.96, 1.36];

/// The explosion times for an enemy of [rank] (empty for normal enemies).
List<double> blastsFor(EnemyRank rank) => switch (rank) {
  EnemyRank.normal => const [],
  EnemyRank.midBoss => midBossBlasts,
  EnemyRank.boss => bossBlasts,
};

/// Seconds of [Sfx.midBossDown] / [Sfx.bossDown].
const double midBossDownSeconds = 2.3;
const double bossDownSeconds = 3.2;

/// Seconds from a destroyed boss's last blast until it has faded away.
/// The ship moves on right then; the debris of [Sfx.midBossDown] /
/// [Sfx.bossDown] rings out while it travels.
const double vanishSeconds = 0.5;

/// Seconds of [Sfx.midBossAlert] / [Sfx.bossAlert].
const double midBossAlertSeconds = 1.9;
const double bossAlertSeconds = 2.8;

/// The sound for destroying an enemy of [rank].
Sfx downFor(EnemyRank rank) => switch (rank) {
  EnemyRank.normal => Sfx.enemyDown,
  EnemyRank.midBoss => Sfx.midBossDown,
  EnemyRank.boss => Sfx.bossDown,
};

/// How long the battle waits after destroying an enemy of [rank]: until
/// its blasts are over and it has faded away, then the ship moves on.
/// Zero for normal enemies.
Duration defeatHold(EnemyRank rank) {
  final blasts = blastsFor(rank);
  if (blasts.isEmpty) return Duration.zero;
  final seconds = blasts.last + vanishSeconds;
  return Duration(milliseconds: (seconds * 1000).round());
}

/// The alarm for an enemy of [rank] coming in, or null for normal enemies.
Sfx? alertFor(EnemyRank rank) => switch (rank) {
  EnemyRank.normal => null,
  EnemyRank.midBoss => Sfx.midBossAlert,
  EnemyRank.boss => Sfx.bossAlert,
};

/// Seconds the red alert runs on screen when an enemy of [rank] appears.
double alertSeconds(EnemyRank rank) => switch (rank) {
  EnemyRank.normal => 0,
  EnemyRank.midBoss => midBossAlertSeconds,
  EnemyRank.boss => bossAlertSeconds,
};

/// The battle music for an enemy of [rank].
Bgm battleMusic(EnemyRank rank) => switch (rank) {
  EnemyRank.normal => Bgm.breach,
  EnemyRank.midBoss => Bgm.guardian,
  EnemyRank.boss => Bgm.overlord,
};

/// The reveal sound for a pull whose best chip is [r].
Sfx revealFor(Rarity r) => switch (r) {
  Rarity.c || Rarity.uc => Sfx.revealC,
  Rarity.r => Sfx.revealR,
  Rarity.sr => Sfx.revealSR,
  Rarity.ssr => Sfx.revealSSR,
  Rarity.lr => Sfx.revealLR,
  Rarity.xr || Rarity.zr || Rarity.ur => Sfx.revealXR,
};

/// Background music loops, all in a "cyber space" electronic style.
enum Bgm {
  /// ホーム and the shop: slow pads, a soft arpeggio with echoes.
  lobby,

  /// Building: カスタマイズ, プログラム, チップ一覧. Neon machine room:
  /// pumping synth bass, square arpeggios and a low hum.
  workshop,

  /// Gacha (データマイニング): dark drone, phrygian glints, noise swells,
  /// over a steady pulse that phone speakers can carry.
  deepScan,

  /// A gacha pull (the hacking code and the chips it got): a driving loop
  /// that runs under the effects and on after the reveal.
  decrypt,

  /// Battle: four-on-the-floor, rolling bass, arpeggio and a lead.
  breach,

  /// Mid-boss floors: faster, a tense half-step ostinato and snares.
  guardian,

  /// Big boss floors: heavy detuned bass, siren-like lead, tom rolls.
  overlord,

  /// B1000 only.
  finalCore,
}

// ---------------------------------------------------------------------------
// Sound effects
// ---------------------------------------------------------------------------

/// Renders [s] as a WAV file.
Uint8List renderSfx(Sfx s) => encodeWav(sfxSamples(s));

Float32List sfxSamples(Sfx s) {
  final cue = s.cue;
  if (cue != null) return _attackSamples(cue);
  final (seconds, peak, draw) = _sfx[s]!;
  final t = Track(seconds);
  draw(t);
  t.master(peak: peak, drive: 1.1);
  t.fadeTail();
  return t.data;
}

const _blip = Env(attack: 0.002, decay: 0.03, release: 0.02);
const _pluck = Env(attack: 0.002, decay: 0.12, release: 0.05);

void _arp(
  Track t,
  List<num> notes,
  double step, {
  double amp = 0.3,
  double decay = 0.5,
  double ratio = 3.5,
  double at = 0,
}) {
  for (final (i, n) in notes.indexed) {
    t.bell(at + i * step, midiHz(n), amp: amp, decay: decay, ratio: ratio);
  }
}

void _chord(
  Track t,
  double at,
  List<num> notes, {
  double hold = 0.6,
  double amp = 0.18,
  double cutoff = 2600,
  double release = 0.6,
}) {
  for (final n in notes) {
    t.note(
      at,
      midiHz(n),
      hold: hold,
      amp: amp,
      wave: Wave.saw,
      detune: 9,
      cutoff: cutoff,
      cutoffEnd: cutoff * 0.4,
      env: Env(attack: 0.01, decay: hold, sustain: 0.5, release: release),
    );
  }
}

void _sparkle(
  Track t,
  double at,
  double span,
  int count, {
  int seed = 3,
  double amp = 0.08,
}) {
  final r = math.Random(seed);
  for (var i = 0; i < count; i++) {
    t.bell(
      at + r.nextDouble() * span,
      midiHz(84 + [0, 4, 7, 11, 12, 16][r.nextInt(6)]),
      amp: amp,
      decay: 0.25,
      ratio: 2,
      index: 1.2,
    );
  }
}

/// One step up of the combo's damage bonus: two quick glints from [note].
(double, double, void Function(Track)) _comboUp(int note) => (
  0.5,
  0.3,
  (t) {
    for (final (i, n) in [note, note + 7].indexed) {
      t.bell(i * 0.05, midiHz(n), amp: 0.2, decay: 0.07, ratio: 2, index: 1.4);
      t.note(
        i * 0.05,
        midiHz(n),
        hold: 0.02,
        amp: 0.07,
        wave: Wave.square,
        cutoff: 5200,
        env: _blip,
      );
    }
  },
);

void _whoosh(
  Track t,
  double at,
  double len, {
  double from = 400,
  double to = 6000,
  double amp = 0.25,
}) {
  t.noise(
    at,
    hold: len,
    amp: amp,
    cutoff: from,
    cutoffEnd: to,
    env: Env(attack: len * 0.8, decay: 1, sustain: 1, release: len * 0.25),
  );
}

/// One hard plastic-and-metal click: a sharp noise tick with a few
/// inharmonic rings, like a latch or a card edge hitting a slot. [hz] sets
/// how bright it is; [body] adds a dull thump of the part seating.
void _click(
  Track t,
  double at, {
  double hz = 3200,
  double amp = 0.5,
  double ring = 0.012,
  double body = 0,
  int seed = 41,
}) {
  t.noise(
    at,
    hold: 0.001,
    amp: amp,
    cutoff: hz * 0.8,
    highPass: true,
    env: const Env(attack: 0.0003, decay: 0.004, release: 0.004),
    seed: seed,
  );
  t.noise(
    at,
    hold: 0.002,
    amp: amp * 0.45,
    cutoff: hz * 1.6,
    env: Env(attack: 0.0003, decay: ring * 0.6, release: 0.006),
    seed: seed + 1,
  );
  for (final (i, k) in [1.0, 1.47, 2.09, 2.83].indexed) {
    t.note(
      at,
      hz * k,
      hold: 0.001,
      amp: amp * 0.22 / (i + 1),
      env: Env(attack: 0.0003, decay: ring / (1 + i * 0.4), release: 0.01),
    );
  }
  if (body > 0) {
    t.note(
      at,
      340,
      toHz: 150,
      hold: 0.004,
      amp: body,
      env: const Env(attack: 0.0005, decay: 0.025, release: 0.02),
    );
  }
}

/// Alarm tone: two detuned squares, low-passed so it rings rather than
/// buzzes. Glides from [hz] to [toHz] over [hold].
void _alarm(
  Track t,
  double at,
  double hz,
  double hold, {
  double? toHz,
  double amp = 0.22,
}) {
  for (final (k, a) in [(1.0, 1.0), (1.007, 0.7)]) {
    t.note(
      at,
      hz * k,
      toHz: toHz == null ? null : toHz * k,
      hold: hold,
      amp: amp * a,
      wave: Wave.square,
      cutoff: 2600,
      env: const Env(attack: 0.008, decay: 1, sustain: 1, release: 0.05),
    );
  }
}

/// One explosion: a thump, a burst of noise and a falling growl. [size]
/// 0..1 scales how big it is.
void _bang(Track t, double at, double size, {int seed = 70}) {
  t.kick(at, amp: 0.45 + 0.4 * size, from: 140 - 30 * size, to: 30);
  t.noise(
    at,
    hold: 0.02 + 0.06 * size,
    amp: 0.35 + 0.25 * size,
    cutoff: 6000,
    cutoffEnd: 120 + 200 * (1 - size),
    env: Env(
      attack: 0.001,
      decay: 0.08 + 0.35 * size,
      release: 0.1 + 0.4 * size,
    ),
    seed: seed,
  );
  t.note(
    at,
    110 - 30 * size,
    toHz: 35,
    hold: 0.08 + 0.25 * size,
    amp: 0.15 + 0.15 * size,
    wave: Wave.saw,
    detune: 14,
    cutoff: 900,
    cutoffEnd: 90,
    env: Env(attack: 0.002, decay: 0.1 + 0.3 * size, release: 0.1 + 0.2 * size),
    seed: seed,
  );
}

/// Destroyed boss: a chain of explosions ([blastsFor]), the last one the
/// biggest, then debris and a power-down. [big] is the main boss.
void _bossBlast(Track t, {required bool big}) {
  final times = big ? bossBlasts : midBossBlasts;
  for (final (i, at) in times.indexed) {
    final last = i == times.length - 1;
    _bang(t, at, last ? 1.0 : 0.35 + 0.1 * (i % 2), seed: 70 + i);
  }
  final end = times.last;
  // Falling debris after the last blast.
  for (var i = 0; i < (big ? 12 : 8); i++) {
    t.note(
      end + 0.08 + i * 0.05,
      2400 - i * (big ? 150.0 : 220.0),
      hold: 0.012,
      amp: 0.06 * (1 - i / 14),
      wave: Wave.square,
      cutoff: 5000,
      env: _blip,
    );
  }
  // Power-down: a sinking tone.
  t.note(
    end + 0.1,
    big ? 880 : 660,
    toHz: 55,
    hold: big ? 1.1 : 0.8,
    amp: 0.1,
    wave: Wave.triangle,
    env: const Env(attack: 0.02, decay: 1, sustain: 0.8, release: 0.25),
  );
  t.reverb(mix: 0.3, size: 1);
}

typedef _Def = (double seconds, double peak, void Function(Track));

final Map<Sfx, _Def> _sfx = {
  Sfx.tap: (
    0.08,
    0.32,
    (t) {
      t.note(0, 1500, toHz: 1150, hold: 0.012, amp: 0.5, env: _blip);
    },
  ),
  Sfx.open: (
    0.14,
    0.3,
    (t) {
      t.note(0, 880, hold: 0.02, amp: 0.4, wave: Wave.triangle, env: _blip);
      t.note(
        0.045,
        1320,
        hold: 0.03,
        amp: 0.4,
        wave: Wave.triangle,
        env: _blip,
      );
    },
  ),
  Sfx.back: (
    0.14,
    0.26,
    (t) {
      t.note(0, 1175, hold: 0.02, amp: 0.4, wave: Wave.triangle, env: _blip);
      t.note(0.045, 784, hold: 0.03, amp: 0.4, wave: Wave.triangle, env: _blip);
    },
  ),
  Sfx.tab: (
    0.1,
    0.28,
    (t) {
      t.note(0, 1046, hold: 0.015, amp: 0.4, wave: Wave.triangle, env: _blip);
      t.noise(
        0,
        amp: 0.1,
        cutoff: 7000,
        highPass: true,
        env: const Env(attack: 0.001, decay: 0.006),
      );
    },
  ),
  Sfx.toggle: (
    0.12,
    0.28,
    (t) {
      t.note(
        0,
        700,
        hold: 0.02,
        amp: 0.3,
        wave: Wave.square,
        cutoff: 2500,
        env: _blip,
      );
      t.note(
        0.04,
        1050,
        hold: 0.025,
        amp: 0.3,
        wave: Wave.square,
        cutoff: 2500,
        env: _blip,
      );
    },
  ),
  Sfx.error: (
    0.3,
    0.42,
    (t) {
      for (final at in [0.0, 0.12]) {
        t.note(
          at,
          196,
          hold: 0.07,
          amp: 0.4,
          wave: Wave.square,
          cutoff: 1400,
          env: const Env(
            attack: 0.002,
            decay: 0.2,
            sustain: 0.6,
            release: 0.03,
          ),
        );
        t.note(
          at,
          207.6,
          hold: 0.07,
          amp: 0.25,
          wave: Wave.square,
          cutoff: 1400,
          env: const Env(
            attack: 0.002,
            decay: 0.2,
            sustain: 0.6,
            release: 0.03,
          ),
        );
      }
    },
  ),
  // Picking a chip up: a light "カチ" off the tray and a short slide.
  Sfx.dragStart: (
    0.1,
    0.3,
    (t) {
      _click(t, 0, hz: 4200, amp: 0.4, ring: 0.006);
      t.noise(
        0.006,
        hold: 0.025,
        amp: 0.05,
        cutoff: 5000,
        highPass: true,
        env: const Env(attack: 0.004, decay: 0.03, release: 0.02),
        seed: 43,
      );
    },
  ),
  // Snapping a chip into a slot: "カ" the edge meets the slot, "チャッ" it
  // seats with a small thump.
  Sfx.drop: (
    0.14,
    0.45,
    (t) {
      _click(t, 0, hz: 3600, amp: 0.4, ring: 0.006);
      _click(t, 0.032, hz: 2500, amp: 0.55, ring: 0.016, body: 0.35);
    },
  ),
  // Let go nowhere: the chip drops back into the tray, a soft "コトッ".
  Sfx.cancel: (
    0.12,
    0.24,
    (t) {
      _click(t, 0, hz: 1800, amp: 0.4, ring: 0.008, body: 0.3, seed: 47);
    },
  ),
  // Fitting a part into the device: a firmer "カチャッ" with a latch
  // closing behind it.
  Sfx.equip: (
    0.2,
    0.5,
    (t) {
      _click(t, 0, hz: 3300, amp: 0.45, ring: 0.007);
      _click(t, 0.04, hz: 2300, amp: 0.6, ring: 0.02, body: 0.45, seed: 51);
      _click(t, 0.075, hz: 4100, amp: 0.2, ring: 0.006, seed: 53);
    },
  ),
  // Taking a part out: the latch springs open ("チャ") and the chip lifts
  // out with a lighter "カッ".
  Sfx.unequip: (
    0.16,
    0.42,
    (t) {
      _click(t, 0, hz: 2600, amp: 0.5, ring: 0.014, body: 0.2, seed: 55);
      _click(t, 0.045, hz: 4400, amp: 0.35, ring: 0.006, seed: 57);
    },
  ),
  Sfx.buy: (
    0.5,
    0.45,
    (t) {
      t.note(
        0,
        988,
        hold: 0.06,
        amp: 0.25,
        wave: Wave.square,
        cutoff: 4000,
        env: _blip,
      );
      t.note(
        0.07,
        1319,
        hold: 0.05,
        amp: 0.25,
        wave: Wave.square,
        cutoff: 4000,
        env: const Env(attack: 0.002, decay: 0.18, release: 0.15),
      );
      t.bell(0.07, 2637, amp: 0.08, decay: 0.2, ratio: 2);
    },
  ),
  Sfx.reward: (
    0.9,
    0.5,
    (t) {
      _arp(t, [84, 88, 91, 96], 0.06, amp: 0.25, decay: 0.3, ratio: 2);
      _sparkle(t, 0.2, 0.4, 5);
    },
  ),
  Sfx.fuse: (
    1.1,
    0.55,
    (t) {
      t.note(
        0,
        180,
        toHz: 1400,
        hold: 0.42,
        amp: 0.25,
        wave: Wave.saw,
        cutoff: 600,
        cutoffEnd: 5000,
        env: const Env(attack: 0.3, decay: 1, sustain: 1, release: 0.05),
      );
      _whoosh(t, 0, 0.45, amp: 0.15);
      t.kick(0.45, amp: 0.3, from: 200, to: 60);
      _arp(
        t,
        [79, 83, 86, 91],
        0.0,
        amp: 0.15,
        decay: 0.45,
        ratio: 2,
        at: 0.45,
      );
      _sparkle(t, 0.5, 0.4, 5);
    },
  ),
  Sfx.gachaStart: (
    0.9,
    0.5,
    (t) {
      t.note(
        0,
        110,
        toHz: 880,
        hold: 0.65,
        amp: 0.3,
        wave: Wave.saw,
        detune: 12,
        cutoff: 300,
        cutoffEnd: 4500,
        env: const Env(attack: 0.4, decay: 1, sustain: 1, release: 0.15),
      );
      _whoosh(t, 0, 0.7, amp: 0.2, from: 300, to: 8000);
      t.note(0.68, 1760, hold: 0.02, amp: 0.2, env: _blip);
    },
  ),
  Sfx.typeTick: (
    0.03,
    0.14,
    (t) {
      t.noise(
        0,
        amp: 0.4,
        cutoff: 6000,
        highPass: true,
        env: const Env(attack: 0.0005, decay: 0.004),
        seed: 11,
      );
      t.note(
        0,
        2200,
        hold: 0.003,
        amp: 0.2,
        wave: Wave.square,
        cutoff: 5000,
        env: const Env(attack: 0.0005, decay: 0.006, release: 0.004),
      );
    },
  ),
  Sfx.signal: (
    0.8,
    0.45,
    (t) {
      for (var i = 0; i < 3; i++) {
        t.bell(i * 0.18, 1568, amp: 0.3, decay: 0.08, ratio: 1.5, index: 1.5);
        t.bell(
          i * 0.18 + 0.09,
          2093,
          amp: 0.3,
          decay: 0.08,
          ratio: 1.5,
          index: 1.5,
        );
      }
    },
  ),
  Sfx.revealC: (
    0.6,
    0.38,
    (t) {
      t.bell(0, midiHz(81), amp: 0.3, decay: 0.2, ratio: 2);
      t.bell(0.08, midiHz(88), amp: 0.3, decay: 0.3, ratio: 2);
    },
  ),
  Sfx.revealR: (
    0.8,
    0.45,
    (t) {
      _arp(t, [81, 85, 88], 0.07, amp: 0.28, decay: 0.35, ratio: 2);
      t.bell(0.21, midiHz(93), amp: 0.2, decay: 0.4, ratio: 2);
    },
  ),
  Sfx.revealSR: (
    1.3,
    0.6,
    (t) {
      _whoosh(t, 0, 0.18, amp: 0.15, from: 1500, to: 9000);
      _arp(t, [76, 80, 83, 88, 92], 0.055, amp: 0.25, decay: 0.4, ratio: 2);
      _chord(t, 0.27, [64, 68, 71, 76], hold: 0.4, amp: 0.12);
      _sparkle(t, 0.3, 0.6, 8, seed: 5);
      t.reverb(mix: 0.3);
    },
  ),
  Sfx.revealSSR: (
    1.9,
    0.7,
    (t) {
      _whoosh(t, 0, 0.3, amp: 0.25, from: 800, to: 10000);
      t.kick(0.3, amp: 0.45, from: 160, to: 50);
      _chord(
        t,
        0.3,
        [60, 64, 67, 72, 76],
        hold: 0.7,
        amp: 0.15,
        cutoff: 3500,
        release: 0.8,
      );
      _arp(
        t,
        [72, 76, 79, 84, 88, 91, 96],
        0.05,
        amp: 0.2,
        decay: 0.45,
        ratio: 2,
        at: 0.3,
      );
      _sparkle(t, 0.4, 1.1, 16, seed: 9);
      t.reverb(mix: 0.35);
    },
  ),
  Sfx.revealLR: (
    2.6,
    0.8,
    (t) {
      t.note(
        0,
        80,
        toHz: 900,
        hold: 0.55,
        amp: 0.25,
        wave: Wave.saw,
        detune: 15,
        cutoff: 300,
        cutoffEnd: 6000,
        env: const Env(attack: 0.45, decay: 1, sustain: 1, release: 0.05),
      );
      _whoosh(t, 0, 0.6, amp: 0.3, from: 300, to: 12000);
      t.kick(0.6, amp: 0.7, from: 120, to: 32);
      t.noise(
        0.6,
        hold: 0.05,
        amp: 0.3,
        cutoff: 3000,
        cutoffEnd: 200,
        env: const Env(attack: 0.001, decay: 0.4, release: 0.2),
      );
      _chord(
        t,
        0.6,
        [53, 57, 60, 64, 69, 72],
        hold: 1.0,
        amp: 0.15,
        cutoff: 4000,
        release: 1.0,
      );
      _arp(
        t,
        [69, 72, 76, 77, 81, 84, 88, 89, 93],
        0.045,
        amp: 0.2,
        decay: 0.5,
        ratio: 2,
        at: 0.6,
      );
      _sparkle(t, 0.7, 1.6, 24, seed: 13, amp: 0.1);
      t.reverb(mix: 0.4, size: 1);
    },
  ),
  Sfx.revealXR: (
    3.4,
    0.85,
    (t) {
      t.note(
        0,
        60,
        toHz: 1200,
        hold: 0.75,
        amp: 0.25,
        wave: Wave.saw,
        detune: 18,
        cutoff: 250,
        cutoffEnd: 8000,
        env: const Env(attack: 0.6, decay: 1, sustain: 1, release: 0.05),
      );
      _whoosh(t, 0, 0.8, amp: 0.35, from: 200, to: 14000);
      for (final (i, at) in [0.0, 0.2, 0.4, 0.6].indexed) {
        t.note(
          at,
          1568 + i * 220.0,
          hold: 0.02,
          amp: 0.15,
          wave: Wave.square,
          cutoff: 5000,
          env: _blip,
        );
      }
      t.kick(0.8, amp: 0.8, from: 110, to: 28);
      t.noise(
        0.8,
        hold: 0.06,
        amp: 0.35,
        cutoff: 4000,
        cutoffEnd: 150,
        env: const Env(attack: 0.001, decay: 0.5, release: 0.3),
      );
      // Two chords, the second a whole step up: a brighter "level up".
      _chord(
        t,
        0.8,
        [55, 59, 62, 67, 71, 74],
        hold: 0.6,
        amp: 0.14,
        cutoff: 4500,
        release: 0.3,
      );
      _chord(
        t,
        1.4,
        [57, 61, 64, 69, 73, 76],
        hold: 1.1,
        amp: 0.15,
        cutoff: 5000,
        release: 1.1,
      );
      _arp(
        t,
        [67, 71, 74, 79, 83, 86, 91],
        0.04,
        amp: 0.18,
        decay: 0.4,
        ratio: 2,
        at: 0.8,
      );
      _arp(
        t,
        [69, 73, 76, 81, 85, 88, 93, 97],
        0.04,
        amp: 0.2,
        decay: 0.6,
        ratio: 2,
        at: 1.4,
      );
      _sparkle(t, 0.9, 2.2, 36, seed: 17, amp: 0.1);
      t.reverb(mix: 0.45, size: 1);
    },
  ),
  // Dive into cyberspace, in step with diveRoute (1.25 s): a login
  // handshake, a long fall with data chattering past ever faster, and the
  // break-through at 1.0 s.
  Sfx.dive: (
    2.2,
    0.6,
    (t) {
      // Handshake: three rising chirps.
      for (final (i, n) in [79, 84, 91].indexed) {
        t.note(
          i * 0.055,
          midiHz(n),
          hold: 0.03,
          amp: 0.12,
          wave: Wave.square,
          cutoff: 5000,
          env: _blip,
        );
      }
      // The fall: rising air and a saw climbing with the filter opening.
      _whoosh(t, 0.12, 0.88, amp: 0.3, from: 250, to: 11000);
      t.note(
        0.12,
        110,
        toHz: 1320,
        hold: 0.86,
        amp: 0.13,
        wave: Wave.saw,
        detune: 8,
        cutoff: 500,
        cutoffEnd: 7000,
        env: const Env(attack: 0.6, decay: 1, sustain: 1, release: 0.04),
      );
      // Data rushing past: blips that crowd closer as the fall speeds up.
      final r = math.Random(11);
      for (var at = 0.2; at < 0.98; at += 0.075 - 0.055 * (at - 0.2) / 0.78) {
        t.note(
          at,
          900 + r.nextDouble() * 2600,
          hold: 0.008,
          amp: 0.06,
          wave: Wave.square,
          cutoff: 6000,
          env: _blip,
        );
      }
      // Break-through: a deep hit, a bright burst and a ringing chord.
      t.kick(1.0, amp: 0.75, from: 160, to: 32);
      t.noise(
        1.0,
        hold: 0.04,
        amp: 0.3,
        cutoff: 9000,
        cutoffEnd: 800,
        env: const Env(attack: 0.001, decay: 0.25, release: 0.25),
      );
      for (final n in [72, 79, 84, 88]) {
        t.bell(1.0, midiHz(n), amp: 0.08, decay: 0.55, ratio: 2);
      }
      _sparkle(t, 1.02, 0.4, 8, seed: 23, amp: 0.05);
      t.reverb(mix: 0.35, size: 1);
    },
  ),
  Sfx.hit: (
    0.09,
    0.28,
    (t) {
      t.note(
        0,
        1300,
        toHz: 320,
        hold: 0.04,
        amp: 0.3,
        wave: Wave.square,
        cutoff: 3500,
        env: _blip,
      );
      t.noise(
        0,
        amp: 0.2,
        cutoff: 5000,
        env: const Env(attack: 0.001, decay: 0.015),
      );
    },
  ),
  Sfx.heavyHit: (
    0.3,
    0.5,
    (t) {
      t.kick(0, amp: 0.6, from: 180, to: 45);
      t.note(
        0,
        420,
        toHz: 70,
        hold: 0.12,
        amp: 0.3,
        wave: Wave.saw,
        cutoff: 1800,
        cutoffEnd: 300,
        env: _pluck,
      );
      t.noise(
        0,
        hold: 0.02,
        amp: 0.35,
        cutoff: 4000,
        cutoffEnd: 500,
        env: const Env(attack: 0.001, decay: 0.06),
      );
    },
  ),
  Sfx.chipRun: (
    0.03,
    0.1,
    (t) {
      t.note(
        0,
        2400,
        hold: 0.004,
        amp: 0.3,
        env: const Env(attack: 0.0005, decay: 0.008, release: 0.005),
      );
    },
  ),
  Sfx.enemyDown: (
    0.9,
    0.6,
    (t) {
      t.kick(0, amp: 0.6, from: 130, to: 35);
      t.noise(
        0,
        hold: 0.05,
        amp: 0.45,
        cutoff: 3500,
        cutoffEnd: 120,
        env: const Env(attack: 0.001, decay: 0.3, release: 0.3),
      );
      t.note(
        0,
        900,
        toHz: 90,
        hold: 0.3,
        amp: 0.15,
        wave: Wave.square,
        cutoff: 2500,
        cutoffEnd: 300,
        env: _pluck,
      );
      for (var i = 0; i < 5; i++) {
        t.note(
          0.05 + i * 0.035,
          2000 - i * 260.0,
          hold: 0.01,
          amp: 0.08,
          wave: Wave.square,
          cutoff: 5000,
          env: _blip,
        );
      }
    },
  ),
  Sfx.midBossDown: (midBossDownSeconds, 0.7, (t) => _bossBlast(t, big: false)),
  Sfx.bossDown: (bossDownSeconds, 0.75, (t) => _bossBlast(t, big: true)),
  // "WARNING": a two-tone alarm, high-low, three times.
  Sfx.midBossAlert: (
    midBossAlertSeconds,
    0.4,
    (t) {
      for (var i = 0; i < 3; i++) {
        final at = i * 0.58;
        _alarm(t, at, 932, 0.24);
        _alarm(t, at + 0.27, 698, 0.24);
      }
    },
  ),
  // "EMERGENCY": a whooping klaxon that rises and falls, with a low
  // pulse under it.
  Sfx.bossAlert: (
    bossAlertSeconds,
    0.42,
    (t) {
      for (var i = 0; i < 3; i++) {
        final at = i * 0.88;
        _alarm(t, at, 440, 0.5, toHz: 1040);
        _alarm(t, at + 0.5, 1040, 0.3, toHz: 620);
        t.note(
          at,
          55,
          hold: 0.6,
          amp: 0.3,
          wave: Wave.saw,
          cutoff: 300,
          env: const Env(attack: 0.01, decay: 0.4, sustain: 0.5, release: 0.2),
        );
      }
    },
  ),
  Sfx.disrupt: (
    0.45,
    0.4,
    (t) {
      final r = math.Random(21);
      for (var i = 0; i < 8; i++) {
        t.note(
          i * 0.03,
          150 + r.nextDouble() * 1200,
          hold: 0.022,
          amp: 0.25,
          wave: Wave.square,
          cutoff: 3000,
          env: const Env(attack: 0.001, decay: 1, sustain: 1, release: 0.005),
        );
      }
      t.noise(
        0,
        hold: 0.25,
        amp: 0.15,
        cutoff: 2500,
        env: const Env(attack: 0.001, decay: 0.1, release: 0.1),
      );
      t.note(
        0.24,
        160,
        toHz: 60,
        hold: 0.1,
        amp: 0.3,
        wave: Wave.saw,
        cutoff: 900,
        env: _pluck,
      );
    },
  ),
  Sfx.timeWarn: (
    0.14,
    0.3,
    (t) {
      t.note(
        0,
        1760,
        hold: 0.06,
        amp: 0.3,
        wave: Wave.triangle,
        env: const Env(attack: 0.003, decay: 1, sustain: 1, release: 0.03),
      );
    },
  ),
  Sfx.comboUp1: _comboUp(79),
  Sfx.comboUp2: _comboUp(81),
  Sfx.comboUp3: _comboUp(84),
  Sfx.comboUp4: _comboUp(86),
  Sfx.comboBig: (
    1.0,
    0.5,
    (t) {
      _whoosh(t, 0, 0.09, from: 900, to: 9000, amp: 0.3);
      t.kick(0.09, amp: 0.45, from: 190, to: 52);
      _chord(
        t,
        0.09,
        [72, 76, 79, 84],
        hold: 0.16,
        amp: 0.13,
        cutoff: 5200,
        release: 0.3,
      );
      _arp(t, [84, 88, 91, 96], 0.045, at: 0.1, amp: 0.13, decay: 0.16);
    },
  ),
  Sfx.comboMax: (
    1.8,
    0.6,
    (t) {
      _whoosh(t, 0, 0.12, from: 600, to: 10000, amp: 0.35);
      t.kick(0.12, amp: 0.6, from: 210, to: 42);
      t.kick(0.3, amp: 0.45, from: 210, to: 42);
      _chord(
        t,
        0.12,
        [60, 67, 72, 76, 79, 84],
        hold: 0.5,
        amp: 0.12,
        cutoff: 6000,
        release: 0.6,
      );
      _arp(t, [79, 84, 88, 91, 96, 100], 0.055, at: 0.13, decay: 0.3);
      _sparkle(t, 0.45, 0.7, 12, seed: 23);
    },
  ),
  Sfx.victory: (
    2.6,
    0.7,
    (t) {
      const step = 0.11;
      for (final (i, n) in [72, 76, 79, 84].indexed) {
        t.note(
          i * step,
          midiHz(n),
          hold: 0.07,
          amp: 0.25,
          wave: Wave.square,
          cutoff: 3500,
          env: _pluck,
        );
        t.bell(i * step, midiHz(n + 12), amp: 0.1, decay: 0.2, ratio: 2);
      }
      t.kick(4 * step, amp: 0.5, from: 150, to: 45);
      _chord(
        t,
        4 * step,
        [60, 64, 67, 71, 74, 79],
        hold: 1.0,
        amp: 0.14,
        cutoff: 3500,
        release: 1.0,
      );
      t.note(
        4 * step,
        midiHz(36),
        hold: 1.0,
        amp: 0.3,
        wave: Wave.triangle,
        env: const Env(attack: 0.005, decay: 1.2, sustain: 0.3, release: 0.8),
      );
      _sparkle(t, 4 * step, 1.2, 14, seed: 23);
      t.reverb(mix: 0.35);
    },
  ),
  Sfx.defeat: (
    2.4,
    0.6,
    (t) {
      const step = 0.2;
      for (final (i, n) in [67, 63, 60].indexed) {
        t.note(
          i * step,
          midiHz(n),
          hold: 0.15,
          amp: 0.25,
          wave: Wave.triangle,
          env: const Env(attack: 0.005, decay: 0.3, sustain: 0.4, release: 0.1),
        );
      }
      t.note(
        3 * step,
        midiHz(55),
        toHz: midiHz(43),
        hold: 1.0,
        amp: 0.25,
        wave: Wave.saw,
        detune: 10,
        cutoff: 1200,
        cutoffEnd: 200,
        env: const Env(attack: 0.01, decay: 1.5, sustain: 0.3, release: 0.6),
      );
      final r = math.Random(29);
      for (var i = 0; i < 6; i++) {
        t.note(
          0.8 + i * 0.12 + r.nextDouble() * 0.05,
          300 + r.nextDouble() * 900,
          hold: 0.015,
          amp: 0.06 * (1 - i / 6),
          wave: Wave.square,
          cutoff: 3000,
          env: _blip,
        );
      }
      t.reverb(mix: 0.35);
    },
  ),
};

// ---------------------------------------------------------------------------
// Music
// ---------------------------------------------------------------------------

/// Renders the loop [b] as a WAV file. Takes a moment (a second or so on a
/// phone), so run it off the UI thread.
Uint8List renderBgm(Bgm b) => encodeWav(bgmSamples(b));

Float32List bgmSamples(Bgm b) => _level(switch (b) {
  Bgm.lobby => _lobby(),
  Bgm.workshop => _workshop(),
  Bgm.deepScan => _deepScan(),
  Bgm.decrypt => _decrypt(),
  Bgm.breach => _breach(),
  Bgm.guardian => _guardian(),
  Bgm.overlord => _overlord(),
  Bgm.finalCore => _finalCore(),
});

/// Brings every loop to the same loudness ([rmsDb]), so switching screens
/// does not jump in volume, without letting peaks pass [maxPeak].
Float32List _level(Float32List d, {double rmsDb = -19, double maxPeak = 0.9}) {
  var sum = 0.0, peak = 0.0;
  for (final v in d) {
    sum += v * v;
    peak = math.max(peak, v.abs());
  }
  final rms = math.sqrt(sum / d.length);
  if (rms == 0) return d;
  final g = math.min(math.pow(10, rmsDb / 20) / rms, maxPeak / peak);
  for (var i = 0; i < d.length; i++) {
    d[i] *= g;
  }
  return d;
}

void _pad(
  Track t,
  double at,
  double len,
  List<int> notes, {
  double amp = 0.05,
  double cutoff = 900,
}) {
  for (final n in notes) {
    t.note(
      at,
      midiHz(n),
      hold: len,
      amp: amp,
      wave: Wave.saw,
      detune: 11,
      cutoff: cutoff,
      env: Env(
        attack: math.min(0.9, len * 0.3),
        decay: 1,
        sustain: 1,
        release: 1.2,
      ),
      seed: n,
    );
  }
}

void _hat(
  Track t,
  double at, {
  double amp = 0.05,
  double decay = 0.02,
  int seed = 31,
}) {
  t.noise(
    at,
    amp: amp,
    cutoff: 7000,
    highPass: true,
    env: Env(attack: 0.001, decay: decay),
    seed: seed,
  );
}

/// ホーム: 84 BPM, A minor, Am9 - Fmaj9 - Cmaj7 - Em7, two bars each.
Float32List _lobby() {
  const bpm = 84.0;
  const beat = 60 / bpm;
  const bars = 8;
  final t = Track(bars * 4 * beat, loop: true);
  const chords = [
    [57, 60, 64, 67, 71],
    [53, 57, 60, 64, 67],
    [55, 59, 60, 64, 67],
    [55, 59, 62, 64, 71],
  ];
  const roots = [45, 41, 48, 40];
  final r = math.Random(84);
  for (var c = 0; c < 4; c++) {
    final at = c * 8 * beat;
    _pad(t, at, 8 * beat - 0.3, chords[c], amp: 0.045, cutoff: 850);
    // Sub bass: long, round notes on the root.
    for (var h = 0; h < 4; h++) {
      t.note(
        at + h * 2 * beat,
        midiHz(roots[c] - 12),
        hold: 2 * beat - 0.1,
        amp: 0.2,
        wave: Wave.triangle,
        cutoff: 400,
        env: const Env(attack: 0.02, decay: 0.8, sustain: 0.6, release: 0.2),
      );
    }
    // Arpeggio in sixteenths, rising and falling over the chord.
    const pattern = [0, 2, 4, 1, 3, 2, 4, 3];
    for (var s = 0; s < 32; s++) {
      final n = chords[c][pattern[s % 8]] + 12;
      final accent = s % 4 == 0 ? 1.0 : 0.65;
      t.note(
        at + s * beat / 4,
        midiHz(n),
        hold: 0.05,
        amp: 0.07 * accent,
        wave: Wave.triangle,
        cutoff: 2600,
        env: _pluck,
        seed: s,
      );
    }
    // Soft offbeat hats, and a glint of FM bell now and then.
    for (var e = 0; e < 8; e++) {
      _hat(t, at + (e + 0.5) * beat, amp: 0.025);
    }
    for (var g = 0; g < 2; g++) {
      final n = chords[c][r.nextInt(5)] + 24;
      t.bell(
        at + (g * 4 + 1 + r.nextInt(3)) * beat + beat / 2,
        midiHz(n),
        amp: 0.04,
        decay: 0.5,
        ratio: 3.5,
        index: 1.4,
      );
    }
  }
  t.echo(beat * 0.75, feedback: 0.4, mix: 0.35, tone: 3000);
  t.reverb(mix: 0.25);
  t.master(peak: 0.62);
  return t.data;
}

/// Building screens: 108 BPM, D minor. A neon machine room: a synth bass
/// that pumps against the kick, a square arpeggio through a dotted echo and
/// a low mains hum. No bells, and no chirps or swooshes cutting in.
Float32List _workshop() {
  const bpm = 108.0;
  const beat = 60 / bpm;
  const bars = 8;
  final t = Track(bars * 4 * beat, loop: true);
  final len = t.seconds;
  // Dm - Bb - Gm - A, two bars each.
  const chords = [
    [62, 65, 69, 72],
    [58, 62, 65, 69],
    [55, 58, 62, 65],
    [57, 61, 64, 67],
  ];
  const roots = [38, 34, 43, 33];
  // Mains hum: a low saw a fifth apart, tuned to the loop like the gacha
  // drone so it runs through the seam.
  for (final n in [26, 33]) {
    final hz = (midiHz(n) * len).round() / len;
    t.note(
      0,
      hz,
      hold: len,
      amp: 0.03,
      wave: Wave.saw,
      cutoff: 420,
      env: const Env(attack: 0.01, decay: 1, sustain: 1, release: 0.01),
      seed: n,
    );
  }
  for (var bar = 0; bar < bars; bar++) {
    final c = bar ~/ 2;
    final at = bar * 4 * beat;
    if (bar % 2 == 0) {
      _pad(t, at, 8 * beat - 0.3, chords[c], amp: 0.022, cutoff: 1500);
    }
    for (var b = 0; b < 4; b++) {
      t.kick(at + b * beat, amp: 0.3, from: 130, to: 42);
      _hat(t, at + (b + 0.5) * beat, amp: 0.04, decay: 0.025);
    }
    // Clap-like noise on 2 and 4.
    for (final b in [1, 3]) {
      t.noise(
        at + b * beat,
        hold: 0.01,
        amp: 0.07,
        cutoff: 4000,
        cutoffEnd: 1800,
        env: const Env(attack: 0.001, decay: 0.05, release: 0.04),
        seed: bar * 4 + b,
      );
    }
    // Pumping bass: offbeat sixteenths swell up after each kick.
    for (var s = 0; s < 16; s++) {
      final inBeat = s % 4;
      if (inBeat == 0) continue;
      t.note(
        at + s * beat / 4,
        midiHz(roots[c] + (s == 14 ? 12 : 0)),
        hold: 0.08,
        amp: 0.06 + 0.05 * inBeat,
        wave: Wave.saw,
        detune: 6,
        cutoff: 500 + 350.0 * inBeat,
        cutoffEnd: 200,
        env: const Env(attack: 0.003, decay: 0.09, sustain: 0.2, release: 0.03),
        seed: s,
      );
    }
    // Neon arpeggio: thin squares in sixteenths, brighter in the second
    // half of the loop.
    const pattern = [0, 2, 1, 3, 2, 0, 3, 1];
    final bright = bar >= 4;
    for (var s = 0; s < 16; s++) {
      if (!bright && s % 4 == 3) continue;
      t.note(
        at + s * beat / 4,
        midiHz(chords[c][pattern[s % 8]] + 12),
        hold: 0.035,
        amp: bright ? 0.045 : 0.035,
        wave: Wave.square,
        cutoff: bright ? 3400 : 2400,
        cutoffEnd: 900,
        env: _pluck,
        seed: s,
      );
    }
    // A pulse-wave stab on the "and" of 2, the machine's heartbeat.
    for (final n in chords[c].take(3)) {
      t.note(
        at + 1.5 * beat,
        midiHz(n),
        hold: 0.06,
        amp: 0.03,
        wave: Wave.square,
        cutoff: 1800,
        env: const Env(attack: 0.002, decay: 0.08, sustain: 0.2, release: 0.05),
        seed: n,
      );
    }
  }
  t.echo(beat * 0.75, feedback: 0.4, mix: 0.25, tone: 2800);
  t.reverb(mix: 0.15);
  t.master(peak: 0.6);
  return t.data;
}

/// Gacha: 76 BPM, E phrygian. A low drone, glints and noise swells.
Float32List _deepScan() {
  const bpm = 76.0;
  const beat = 60 / bpm;
  const bars = 8;
  final t = Track(bars * 4 * beat, loop: true);
  final len = t.seconds;
  // Drone: E and B, the whole loop, overlapping itself across the seam.
  // Each drone note is tuned to a whole number of cycles per loop, so its
  // wave lines up with itself at the seam.
  // E2 rather than E1: phone speakers do not play the lower octave, and a
  // sub drone left the loop sounding silent there.
  for (final n in [40, 47, 52]) {
    final hz = (midiHz(n) * len).round() / len;
    t.note(
      0,
      hz,
      hold: len,
      amp: n == 40 ? 0.08 : 0.04,
      wave: n == 40 ? Wave.triangle : Wave.saw,
      cutoff: n == 40 ? 600 : 700,
      env: Env(attack: 0.01, decay: 1, sustain: 1, release: 0.01),
      seed: n,
    );
  }
  const chords = [
    [52, 55, 59, 66],
    [48, 52, 55, 59, 66],
  ];
  for (var c = 0; c < 4; c++) {
    _pad(
      t,
      c * 8 * beat,
      8 * beat - 0.3,
      chords[c % 2],
      amp: 0.03,
      cutoff: 700,
    );
  }
  const scale = [64, 65, 67, 71, 72, 76, 77, 79];
  final r = math.Random(76);
  for (var bar = 0; bar < bars; bar++) {
    final at = bar * 4 * beat;
    t.kick(at, amp: 0.25, from: 120, to: 50);
    t.kick(at + beat * 0.5, amp: 0.12, from: 120, to: 50);
    // Scanner pulse: a muted E in eighths, an octave up on the last two.
    for (var e = 0; e < 8; e++) {
      t.note(
        at + e * beat / 2,
        midiHz(e >= 6 ? 64 : 52),
        hold: 0.06,
        amp: e % 2 == 0 ? 0.08 : 0.05,
        wave: Wave.saw,
        cutoff: 1400,
        cutoffEnd: 400,
        env: _pluck,
        seed: e,
      );
    }
    for (var k = 0; k < 3; k++) {
      final pos = r.nextInt(8) * beat / 2;
      t.note(
        at + pos,
        midiHz(scale[r.nextInt(scale.length)]),
        hold: 0.05,
        amp: 0.07,
        wave: Wave.triangle,
        cutoff: 3000,
        env: _pluck,
        seed: bar * 3 + k,
      );
    }
    for (var s = 0; s < 16; s++) {
      if (s % 2 == 1) {
        _hat(t, at + s * beat / 4, amp: 0.015, decay: 0.012, seed: s);
      }
    }
    if (bar % 4 == 2) {
      t.noise(
        at,
        hold: 4 * beat,
        amp: 0.05,
        cutoff: 250,
        cutoffEnd: 2500,
        env: Env(attack: 4 * beat, decay: 1, sustain: 1, release: 2 * beat),
        seed: bar,
      );
    }
  }
  t.echo(beat * 0.75, feedback: 0.5, mix: 0.4, tone: 2600);
  t.reverb(mix: 0.3, size: 1);
  t.master(peak: 0.6);
  return t.data;
}

/// Gacha pull: 120 BPM, A minor, Am - F - G - Em. A data-stream square
/// arpeggio over a pulsing bass and a steady kick; it keeps going after the
/// chips are revealed, so the result screen is never silent.
Float32List _decrypt() {
  const bpm = 120.0;
  const beat = 60 / bpm;
  const bars = 8;
  final t = Track(bars * 4 * beat, loop: true);
  const chords = [
    [57, 60, 64, 69],
    [53, 57, 60, 65],
    [55, 59, 62, 67],
    [52, 55, 59, 64],
  ];
  const roots = [45, 41, 43, 40];
  for (var bar = 0; bar < bars; bar++) {
    final c = bar % 4;
    final at = bar * 4 * beat;
    _pad(t, at, 4 * beat - 0.2, chords[c], amp: 0.02, cutoff: 1300);
    for (var b = 0; b < 4; b++) {
      t.kick(at + b * beat, amp: 0.28, from: 140, to: 48);
      _hat(t, at + (b + 0.5) * beat, amp: 0.035, decay: 0.02, seed: b);
    }
    // Bass: eighths on the root, the octave on every other one.
    for (var e = 0; e < 8; e++) {
      t.note(
        at + e * beat / 2,
        midiHz(roots[c] + (e.isOdd ? 12 : 0)),
        hold: 0.12,
        amp: 0.11,
        wave: Wave.saw,
        cutoff: 900,
        cutoffEnd: 300,
        env: const Env(attack: 0.003, decay: 0.12, sustain: 0.3, release: 0.04),
        seed: e,
      );
    }
    // Data stream: sixteenth squares running up the chord, two octaves up
    // in the second half of the loop.
    const pattern = [0, 1, 2, 3, 2, 1, 3, 2];
    final high = bar >= 4 ? 24 : 12;
    for (var s = 0; s < 16; s++) {
      t.note(
        at + s * beat / 4,
        midiHz(chords[c][pattern[s % 8]] + high),
        hold: 0.03,
        amp: s % 4 == 0 ? 0.045 : 0.03,
        wave: Wave.square,
        cutoff: 3200,
        cutoffEnd: 1000,
        env: _blip,
        seed: s,
      );
    }
    // A snare-like burst on 2 and 4.
    for (final b in [1, 3]) {
      t.noise(
        at + b * beat,
        hold: 0.01,
        amp: 0.06,
        cutoff: 5000,
        cutoffEnd: 2000,
        env: const Env(attack: 0.001, decay: 0.06, release: 0.04),
        seed: bar * 4 + b,
      );
    }
  }
  t.echo(beat * 0.75, feedback: 0.35, mix: 0.25, tone: 3000);
  t.reverb(mix: 0.15);
  t.master(peak: 0.6);
  return t.data;
}

/// Battle: 128 BPM, C minor, Cm - Ab - Eb - Bb. The second half adds a lead.
Float32List _breach() {
  const bpm = 128.0;
  const beat = 60 / bpm;
  const bars = 16;
  final t = Track(bars * 4 * beat, loop: true);
  const chords = [
    [60, 63, 67, 70],
    [56, 60, 63, 67],
    [55, 58, 63, 67],
    [58, 62, 65, 70],
  ];
  const roots = [36, 32, 39, 34];
  // Lead: two bars a chord, eighth-note grid (0 = rest).
  const lead = [
    [72, 0, 75, 0, 79, 0, 77, 75, 0, 0, 74, 0, 75, 0, 0, 0],
    [72, 0, 75, 0, 80, 0, 79, 77, 0, 0, 75, 0, 72, 0, 0, 0],
    [70, 0, 74, 0, 75, 0, 79, 0, 82, 0, 79, 0, 75, 0, 74, 0],
    [74, 0, 77, 0, 82, 0, 0, 79, 0, 77, 0, 74, 0, 0, 0, 0],
  ];
  for (var bar = 0; bar < bars; bar++) {
    final c = (bar ~/ 2) % 4;
    final at = bar * 4 * beat;
    final second = bar >= 8;
    if (bar % 2 == 0) {
      _pad(t, at, 8 * beat - 0.2, chords[c], amp: 0.03, cutoff: 1300);
    }
    for (var b = 0; b < 4; b++) {
      t.kick(at + b * beat, amp: 0.45, from: 150, to: 42);
      _hat(t, at + (b + 0.5) * beat, amp: 0.05, decay: 0.03);
      if (second) {
        _hat(t, at + (b + 0.75) * beat, amp: 0.02, decay: 0.015, seed: b);
      }
    }
    for (final b in [1, 3]) {
      t.noise(
        at + b * beat,
        hold: 0.02,
        amp: 0.13,
        cutoff: 3500,
        cutoffEnd: 1500,
        env: const Env(attack: 0.001, decay: 0.08, release: 0.05),
        seed: bar * 4 + b,
      );
    }
    // Rolling bass: sixteenths, skipping the one under each kick.
    for (var s = 0; s < 16; s++) {
      if (s % 4 == 0) continue;
      final n = roots[c] + (s % 4 == 2 ? 12 : 0);
      t.note(
        at + s * beat / 4,
        midiHz(n),
        hold: 0.07,
        amp: 0.17,
        wave: Wave.saw,
        cutoff: 1100,
        cutoffEnd: 250,
        env: const Env(attack: 0.002, decay: 0.08, sustain: 0.1, release: 0.03),
        seed: s,
      );
    }
    // Arpeggio.
    const pattern = [0, 1, 2, 3, 2, 1, 0, 2];
    for (var s = 0; s < 16; s++) {
      t.note(
        at + s * beat / 4,
        midiHz(chords[c][pattern[s % 8]] + 12),
        hold: 0.04,
        amp: second ? 0.06 : 0.05,
        wave: Wave.saw,
        cutoff: second ? 3200 : 2200,
        cutoffEnd: 800,
        env: _pluck,
        seed: s,
      );
    }
    if (second) {
      final phrase = lead[c];
      final half = (bar % 2) * 8;
      for (var e = 0; e < 8; e++) {
        final n = phrase[half + e];
        if (n == 0) continue;
        t.note(
          at + e * beat / 2,
          midiHz(n),
          hold: beat / 2 - 0.03,
          amp: 0.07,
          wave: Wave.square,
          cutoff: 2600,
          vibrato: 0.004,
          env: const Env(
            attack: 0.005,
            decay: 0.2,
            sustain: 0.6,
            release: 0.06,
          ),
          seed: e,
        );
      }
    }
  }
  t.echo(beat * 0.75, feedback: 0.3, mix: 0.22, tone: 3000);
  t.reverb(mix: 0.15);
  t.master(peak: 0.64);
  return t.data;
}

/// Mid-boss: 140 BPM, E minor. Driving sixteenth bass, a half-step
/// ostinato (E - F) for tension, snares and a stabbing lead in the second
/// half.
Float32List _guardian() {
  const bpm = 140.0;
  const beat = 60 / bpm;
  const bars = 16;
  final t = Track(bars * 4 * beat, loop: true);
  // Em - C - Am - B, two bars each.
  const chords = [
    [64, 67, 71],
    [60, 64, 67],
    [57, 60, 64],
    [59, 63, 66],
  ];
  const roots = [40, 36, 33, 35];
  const ostinato = [76, 77, 76, 71, 76, 77, 79, 77];
  for (var bar = 0; bar < bars; bar++) {
    final c = (bar ~/ 2) % 4;
    final at = bar * 4 * beat;
    final second = bar >= 8;
    if (bar % 2 == 0) {
      _pad(t, at, 8 * beat - 0.2, chords[c], amp: 0.03, cutoff: 1600);
    }
    for (var b = 0; b < 4; b++) {
      t.kick(at + b * beat, amp: 0.5, from: 160, to: 42);
      _hat(t, at + (b + 0.5) * beat, amp: 0.05, decay: 0.025);
      _hat(t, at + (b + 0.25) * beat, amp: 0.02, decay: 0.012, seed: b);
      _hat(t, at + (b + 0.75) * beat, amp: 0.02, decay: 0.012, seed: b + 5);
    }
    for (final b in [1, 3]) {
      t.noise(
        at + b * beat,
        hold: 0.02,
        amp: 0.16,
        cutoff: 4500,
        cutoffEnd: 1400,
        env: const Env(attack: 0.001, decay: 0.09, release: 0.05),
        seed: bar * 4 + b,
      );
    }
    // Snare roll into every fourth bar.
    if (bar % 4 == 3) {
      for (var s = 12; s < 16; s++) {
        t.noise(
          at + s * beat / 4,
          hold: 0.01,
          amp: 0.05 + 0.02 * (s - 12),
          cutoff: 4000,
          cutoffEnd: 1500,
          env: const Env(attack: 0.001, decay: 0.05, release: 0.03),
          seed: 90 + s,
        );
      }
    }
    // Driving bass: every sixteenth, octave jumps on the offbeats.
    for (var s = 0; s < 16; s++) {
      if (s % 4 == 0) continue;
      t.note(
        at + s * beat / 4,
        midiHz(roots[c] + (s % 2 == 1 ? 0 : 12)),
        hold: 0.06,
        amp: 0.17,
        wave: Wave.saw,
        detune: 8,
        cutoff: 1300,
        cutoffEnd: 260,
        env: const Env(
          attack: 0.002,
          decay: 0.07,
          sustain: 0.15,
          release: 0.03,
        ),
        seed: s,
      );
    }
    // The half-step ostinato, in eighths.
    for (var e = 0; e < 8; e++) {
      t.note(
        at + e * beat / 2,
        midiHz(ostinato[e] - (c == 3 ? 1 : 0)),
        hold: 0.08,
        amp: second ? 0.055 : 0.045,
        wave: Wave.square,
        cutoff: 2800,
        cutoffEnd: 1000,
        env: _pluck,
        seed: e,
      );
    }
    if (second && bar % 2 == 0) {
      // Stabbing lead: three chord tones, an octave up, on the offbeats.
      for (final (i, pos) in [0.5, 1.5, 2.75].indexed) {
        t.note(
          at + pos * beat,
          midiHz(chords[c][i] + 12),
          hold: 0.12,
          amp: 0.07,
          wave: Wave.saw,
          detune: 10,
          cutoff: 3200,
          vibrato: 0.003,
          env: const Env(
            attack: 0.004,
            decay: 0.15,
            sustain: 0.4,
            release: 0.08,
          ),
          seed: i,
        );
      }
    }
  }
  t.echo(beat * 0.75, feedback: 0.3, mix: 0.2, tone: 3200);
  t.reverb(mix: 0.15);
  t.master(peak: 0.64);
  return t.data;
}

/// Big boss: 150 BPM, F# phrygian. A heavy detuned bass with octaves, a
/// lead that slides like a siren, tom rolls and a dark chord stab.
Float32List _overlord() {
  const bpm = 150.0;
  const beat = 60 / bpm;
  const bars = 16;
  final t = Track(bars * 4 * beat, loop: true);
  // F#m - G - F#m - E, two bars each (the G is the phrygian half-step).
  const chords = [
    [54, 57, 61, 66],
    [55, 59, 62, 67],
    [54, 57, 61, 66],
    [52, 56, 59, 64],
  ];
  const roots = [30, 31, 30, 28];
  // Bass rhythm in sixteenths (1 = hit), the same every bar.
  const bassHits = [1, 0, 1, 1, 0, 1, 1, 0, 1, 0, 1, 1, 0, 1, 0, 1];
  for (var bar = 0; bar < bars; bar++) {
    final c = (bar ~/ 2) % 4;
    final at = bar * 4 * beat;
    final second = bar >= 8;
    if (bar % 2 == 0) {
      // Dark chord stab plus a quiet pad under it.
      _pad(t, at, 8 * beat - 0.2, chords[c], amp: 0.028, cutoff: 1100);
      _chord(
        t,
        at,
        chords[c],
        hold: 0.15,
        amp: 0.05,
        cutoff: 2600,
        release: 0.2,
      );
    }
    for (var b = 0; b < 4; b++) {
      t.kick(at + b * beat, amp: 0.55, from: 140, to: 36);
      if (second) t.kick(at + (b + 0.75) * beat, amp: 0.25, from: 120, to: 36);
      _hat(t, at + (b + 0.5) * beat, amp: 0.05, decay: 0.03);
    }
    for (final b in [1, 3]) {
      t.noise(
        at + b * beat,
        hold: 0.025,
        amp: 0.17,
        cutoff: 4000,
        cutoffEnd: 1200,
        env: const Env(attack: 0.001, decay: 0.1, release: 0.06),
        seed: bar * 4 + b,
      );
    }
    for (var s = 0; s < 16; s++) {
      if (bassHits[s] == 0) continue;
      final up = s == 6 || s == 13;
      t.note(
        at + s * beat / 4,
        midiHz(roots[c] + (up ? 12 : 0)),
        hold: 0.07,
        amp: 0.2,
        wave: Wave.saw,
        detune: 14,
        cutoff: 900,
        cutoffEnd: 180,
        env: const Env(attack: 0.002, decay: 0.08, sustain: 0.2, release: 0.03),
        seed: s,
      );
    }
    // Tom roll down at the end of every fourth bar.
    if (bar % 4 == 3) {
      for (var i = 0; i < 6; i++) {
        t.note(
          at + (2.5 + i * 0.25) * beat,
          220 - i * 22.0,
          toHz: 90 - i * 6.0,
          hold: 0.03,
          amp: 0.3,
          env: const Env(attack: 0.001, decay: 0.12, release: 0.08),
        );
      }
    }
    // Siren lead: a long note that slides up a fourth and back, two bars
    // per phrase, only in the second half.
    if (second && bar % 2 == 0) {
      final top = chords[c].last + 12;
      for (final (pos, from, to, hold) in [
        (0.0, top - 5, top, 1.6),
        (2.0, top, top - 2, 1.6),
        (4.0, top - 2, top + 3, 1.2),
        (6.0, top + 3, top - 5, 1.6),
      ]) {
        t.note(
          at + pos * beat,
          midiHz(from),
          toHz: midiHz(to),
          hold: hold * beat,
          amp: 0.06,
          wave: Wave.saw,
          detune: 8,
          cutoff: 3000,
          vibrato: 0.006,
          env: const Env(attack: 0.02, decay: 0.3, sustain: 0.7, release: 0.1),
          seed: pos.round(),
        );
      }
    } else if (!second) {
      // First half: a tense pulse on the fifth, sixteenths.
      for (var s = 0; s < 16; s += 2) {
        t.note(
          at + s * beat / 4,
          midiHz(chords[c][2] + 12),
          hold: 0.03,
          amp: s % 4 == 0 ? 0.04 : 0.028,
          wave: Wave.square,
          cutoff: 2600,
          env: _pluck,
          seed: s,
        );
      }
    }
  }
  t.echo(beat * 0.5, feedback: 0.3, mix: 0.2, tone: 2800);
  t.reverb(mix: 0.18);
  t.master(peak: 0.64);
  return t.data;
}

/// Short, band-limited voices leave space for boss alarms and BGM.
Float32List _attackSamples(AttackCue cue) {
  final t = Track(cue.seconds);
  final f = cue.hz;
  final n = cue.beats;
  final length = math.min(.14, cue.beatGap * 1.45);
  final env = Env(attack: .001, decay: length * .52, release: .018);
  for (var i = 0; i < n; i++) {
    final at = i * cue.beatGap;
    final pitch = f * (1 + i * .05);
    void tone(Wave wave, double from, double to, {double amp = .3}) => t.note(
      at,
      from,
      toHz: to,
      wave: wave,
      hold: length,
      amp: amp,
      cutoff: 3600,
      cutoffEnd: 1200,
      env: env,
    );
    void hiss(double from, double to) => t.noise(
      at,
      hold: length,
      cutoff: from,
      cutoffEnd: to,
      env: env,
      amp: .34,
      seed: i + 7,
    );
    switch (cue.voice) {
      case Voice.laser:
        tone(Wave.triangle, pitch * 1.6, pitch * .19);
        tone(Wave.square, pitch, pitch * .24, amp: .1);
      case Voice.punch:
        t.kick(at, from: pitch, to: 65);
        hiss(2400, 300);
      case Voice.fire:
        hiss(8500, 600);
        tone(Wave.saw, pitch, 90);
      case Voice.bits:
        tone(Wave.square, i.isEven ? pitch : pitch * .5, pitch);
        hiss(4200, 850);
      case Voice.wind:
        t.noise(
          at,
          hold: length,
          cutoff: 450,
          cutoffEnd: 7800,
          env: Env(attack: length * .6, decay: .024),
          amp: .6,
        );
        tone(Wave.sine, pitch, pitch * .3, amp: .14);
      case Voice.blade:
        hiss(9800, 1900);
        t.bell(at, pitch * 1.7, decay: .065, ratio: 2.73, amp: .12);
      case Voice.chime:
        t.bell(at, f * const [1, 1.25, 1.5, 2, 2.5, 3, 4][i], decay: .095);
      case Voice.lock:
        tone(Wave.sine, pitch, pitch);
        if (i == n - 1) {
          t.noise(at + length, amp: .55, cutoff: 6700, cutoffEnd: 650);
          t.kick(at + length);
        }
      case Voice.crash:
        t.kick(at, from: pitch, to: 38);
        hiss(5000, 180);
        tone(Wave.saw, pitch, 48);
      case Voice.rise:
        tone(Wave.triangle, f * (i + 1), f * (i + 2));
        if (i == n - 1) t.kick(at + length);
      case Voice.spark:
        tone(Wave.saw, pitch * 2, pitch * .4);
        hiss(10000, 3600);
      case Voice.gravity:
        t.note(
          at,
          pitch * 3,
          toHz: 46,
          hold: .32,
          wave: Wave.saw,
          detune: 18,
          cutoff: 1800,
          cutoffEnd: 130,
          env: _pluck,
        );
        t.note(at, pitch / 2, toHz: pitch * 3, hold: .27, env: _pluck);
      case Voice.siren:
        // Two tones that wail up and down.
        tone(Wave.saw, pitch, pitch * (i.isEven ? 1.9 : .55), amp: .24);
        tone(Wave.triangle, pitch * 2, pitch * (i.isEven ? 3.1 : 1.2));
      case Voice.glitch:
        // A stutter that jumps between far-off pitches.
        final jump = const [1.0, 2.7, .6, 1.9, 3.4, .8][i % 6];
        tone(Wave.square, f * jump, f * jump * .97, amp: .18);
        hiss(7000 / (1 + i % 3), 2600);
      case Voice.organ:
        // A stacked fifth that swells instead of striking.
        for (final (j, ratio) in const [1.0, 1.5, 2.0, 3.0].indexed) {
          t.note(
            at,
            pitch * ratio,
            hold: length * 1.4,
            amp: .17 / (1 + j * .5),
            wave: Wave.triangle,
            env: Env(attack: length * .4, decay: length, release: .05),
          );
        }
      case Voice.drum:
        t.kick(at, amp: .7, from: pitch, to: pitch * .3);
        t.noise(at, amp: .4, cutoff: 2600, cutoffEnd: 420, env: env);
      case Voice.metal:
        t.bell(at, pitch, ratio: 1.41, index: 4.2, decay: .07, amp: .26);
        hiss(6200, 1400);
      case Voice.charge:
        // Power running up into the own ship.
        tone(Wave.sine, pitch * .5, pitch * 1.5, amp: .26);
        t.bell(at + length * .6, pitch * 2, decay: .06, amp: .1);
    }
  }
  final impact = cue.seconds * .46;
  if (cue.tier >= Rarity.sr.index) t.kick(impact, from: 195, to: 51, amp: .34);
  if (cue.tier >= Rarity.ssr.index)
    t.noise(impact, hold: .09, cutoff: 4500, cutoffEnd: 350);
  if (cue.tier >= Rarity.lr.index)
    t.bell(impact, f * 1.5, amp: .09, decay: .12);
  if (cue.tier >= Rarity.xr.index) t.kick(impact + .09, from: 106, to: 32);
  if (cue.tier >= Rarity.zr.index)
    t.bell(impact + .11, f * 3, amp: .17, decay: .17);
  if (cue.tier >= Rarity.ur.index) {
    // UR: a low boom under a rising fifth.
    t.kick(impact + .02, amp: .7, from: 82, to: 24);
    t.bell(impact + .06, f * 4.5, amp: .12, decay: .2);
  }
  t.master(peak: .29 + .018 * cue.tier, drive: 1.1);
  t.fadeTail();
  return t.data;
}

/// B1000 — Final Core. 160 BPM, D minor, 16 bars. The bell call returns
/// in double time over a high counter-melody in the second eight bars.
Float32List _finalCore() {
  const beat = 60 / 160;
  final t = Track(64 * beat, loop: true);
  const harmony = [
    [38, 53, 57, 62, 64],
    [34, 53, 58, 62, 65],
    [31, 50, 55, 58, 65],
    [33, 52, 57, 61, 64],
    [38, 53, 57, 62, 69],
    [36, 52, 55, 60, 67],
    [34, 53, 58, 62, 65],
    [33, 52, 55, 61, 64],
  ];
  const melody = [
    [74, 81, 77, 76],
    [74, 77, 82, 81],
    [79, 77, 74, 70],
    [73, 76, 81, 85],
    [86, 81, 77, 74],
    [76, 79, 84, 82],
    [81, 77, 74, 70],
    [73, 76, 69, 73],
  ];
  for (int bar = 0; bar < 16; bar++) {
    final chord = harmony[bar % 8], theme = melody[bar % 8];
    final at = bar * 4 * beat;
    final lift = bar >= 8;
    _pad(
      t,
      at,
      beat * 3.65,
      chord.sublist(1),
      amp: .049,
      cutoff: lift ? 2200 : 1200,
    );
    t.bell(at, midiHz(theme.first - 12), amp: .21, decay: .52, ratio: 2.01);
    for (final step in (lift ? const [0, 3, 6, 8, 10, 14] : const [0, 6, 10])) {
      t.kick(at + step * beat / 4, amp: .54, from: 158, to: 40);
    }
    for (final step in (lift ? const [4, 12] : const [8])) {
      final pos = at + step * beat / 4;
      t.noise(
        pos,
        amp: .26,
        cutoff: 6600,
        cutoffEnd: 950,
        env: const Env(decay: .085, release: .12),
      );
      t.note(pos, 216, toHz: 119, amp: .24, env: const Env(decay: .042));
    }
    for (int i = 0; i < 16; i++) {
      final pos = at + i * beat / 4;
      if (i.isOdd) _hat(t, pos, amp: i % 4 == 3 ? .065 : .036, seed: i + bar);
      if (i % 4 != 1) {
        t.note(
          pos,
          midiHz(chord.first + (i % 4 == 3 ? 12 : 0)),
          wave: Wave.saw,
          hold: .062,
          amp: .23,
          cutoff: 850,
          cutoffEnd: 150,
          env: _pluck,
        );
      }
      if (lift || i.isEven) {
        final note = chord[const [1, 2, 3, 4, 3, 2, 4, 2][i % 8]];
        t.note(
          pos,
          midiHz(note + 12),
          wave: Wave.triangle,
          amp: .085,
          hold: .06,
          env: _blip,
        );
      }
    }
    for (int i = 0; i < 4; i++) {
      final pos = at + i * beat;
      t.bell(pos, midiHz(theme[i]), decay: .18, amp: .14, ratio: 2.005);
      if (lift) {
        t.note(
          pos,
          midiHz(theme[i]),
          hold: beat * .82,
          amp: .106,
          wave: Wave.saw,
          detune: 10,
          cutoff: 2900,
          vibrato: .004,
          env: const Env(attack: .018, sustain: .65, release: .09),
        );
        t.bell(
          pos + beat * .5,
          midiHz(theme[(i + 1) % 4] + 12),
          amp: .065,
          decay: .09,
        );
      }
    }
    if (bar % 4 == 3) {
      for (int i = 0; i < 6; i++) {
        t.kick(
          at + (2.5 + i * .25) * beat,
          amp: .24,
          from: 280 - i * 22.0,
          to: 95 - i * 6.0,
        );
      }
    }
  }
  t.echo(beat * .75, feedback: .24, mix: .15, tone: 2800);
  t.reverb(mix: .21);
  t.master(peak: .68);
  return t.data;
}
