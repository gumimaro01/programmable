import 'dart:math' as math;
import 'dart:typed_data';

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

  /// Picking up a chip or part, putting it in, letting it go nowhere.
  dragStart,
  drop,
  cancel,

  /// Fitting / removing hardware, or a program into the device.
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
  bossAlert,
  disrupt,
  timeWarn,
  victory,
  defeat,
}

/// The reveal sound for a pull whose best chip is [r].
Sfx revealFor(Rarity r) => switch (r) {
  Rarity.c || Rarity.uc => Sfx.revealC,
  Rarity.r => Sfx.revealR,
  Rarity.sr => Sfx.revealSR,
  Rarity.ssr => Sfx.revealSSR,
  Rarity.lr => Sfx.revealLR,
  Rarity.xr || Rarity.zr => Sfx.revealXR,
};

/// Background music loops, all in a calm "cyber space" electronic style.
enum Bgm {
  /// ホーム and the shop: slow pads, a soft arpeggio with echoes.
  lobby,

  /// Building: カスタマイズ, プログラム, チップ一覧. Pulsing bass, typing clicks.
  workshop,

  /// Gacha (データマイニング): dark drone, phrygian glints, noise swells.
  deepScan,

  /// Battle: four-on-the-floor, rolling bass, arpeggio and a lead.
  breach,
}

// ---------------------------------------------------------------------------
// Sound effects
// ---------------------------------------------------------------------------

/// Renders [s] as a WAV file.
Uint8List renderSfx(Sfx s) => encodeWav(sfxSamples(s));

Float32List sfxSamples(Sfx s) {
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
  Sfx.dragStart: (
    0.1,
    0.3,
    (t) {
      t.note(
        0,
        520,
        toHz: 980,
        hold: 0.04,
        amp: 0.4,
        wave: Wave.triangle,
        env: _blip,
      );
    },
  ),
  Sfx.drop: (
    0.16,
    0.45,
    (t) {
      t.kick(0, amp: 0.5, from: 320, to: 110);
      t.noise(
        0,
        amp: 0.25,
        cutoff: 5000,
        env: const Env(attack: 0.001, decay: 0.012),
      );
      t.note(0.01, 1760, hold: 0.01, amp: 0.15, env: _blip);
    },
  ),
  Sfx.cancel: (
    0.14,
    0.26,
    (t) {
      t.note(
        0,
        760,
        toHz: 380,
        hold: 0.06,
        amp: 0.4,
        wave: Wave.triangle,
        env: _blip,
      );
    },
  ),
  Sfx.equip: (
    0.45,
    0.5,
    (t) {
      t.noise(
        0,
        amp: 0.35,
        cutoff: 6000,
        env: const Env(attack: 0.001, decay: 0.01),
      );
      t.kick(0, amp: 0.35, from: 260, to: 120);
      t.note(
        0.03,
        660,
        hold: 0.03,
        amp: 0.2,
        wave: Wave.square,
        cutoff: 3000,
        env: _blip,
      );
      t.bell(0.06, 1320, amp: 0.25, decay: 0.12, ratio: 2);
      t.bell(0.1, 1976, amp: 0.18, decay: 0.15, ratio: 2);
    },
  ),
  Sfx.unequip: (
    0.3,
    0.42,
    (t) {
      t.noise(
        0,
        amp: 0.3,
        cutoff: 5000,
        env: const Env(attack: 0.001, decay: 0.01),
      );
      t.note(
        0.02,
        990,
        toHz: 520,
        hold: 0.08,
        amp: 0.3,
        wave: Wave.triangle,
        env: _pluck,
      );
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
  Sfx.dive: (
    1.1,
    0.55,
    (t) {
      _whoosh(t, 0, 0.55, amp: 0.3, from: 300, to: 9000);
      t.note(
        0,
        220,
        toHz: 1760,
        hold: 0.5,
        amp: 0.15,
        wave: Wave.saw,
        cutoff: 800,
        cutoffEnd: 6000,
        env: const Env(attack: 0.35, decay: 1, sustain: 1, release: 0.05),
      );
      t.kick(0.55, amp: 0.7, from: 140, to: 35);
      t.bell(0.55, midiHz(72), amp: 0.15, decay: 0.4, ratio: 3.5);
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
  Sfx.bossAlert: (
    1.0,
    0.36,
    (t) {
      for (var i = 0; i < 2; i++) {
        final at = i * 0.45;
        t.note(
          at,
          587,
          hold: 0.18,
          amp: 0.25,
          wave: Wave.square,
          cutoff: 2200,
          env: const Env(attack: 0.01, decay: 1, sustain: 1, release: 0.04),
        );
        t.note(
          at + 0.2,
          440,
          hold: 0.18,
          amp: 0.25,
          wave: Wave.square,
          cutoff: 2200,
          env: const Env(attack: 0.01, decay: 1, sustain: 1, release: 0.04),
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
  Bgm.breach => _breach(),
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

/// Building screens: 100 BPM, D minor, a pulsing filtered bass and typing
/// clicks under a sparse bell motif.
Float32List _workshop() {
  const bpm = 100.0;
  const beat = 60 / bpm;
  const bars = 8;
  final t = Track(bars * 4 * beat, loop: true);
  const chords = [
    [50, 53, 57, 60, 64],
    [46, 53, 57, 58, 62],
    [43, 55, 58, 62, 65],
    [45, 52, 57, 61, 64],
  ];
  const roots = [38, 34, 43, 45];
  const motif = [
    [74, 72, 69],
    [74, 77, 74],
    [70, 69, 67],
    [69, 73, 76],
  ];
  final r = math.Random(100);
  for (var c = 0; c < 4; c++) {
    final at = c * 8 * beat;
    _pad(t, at, 8 * beat - 0.3, chords[c].sublist(1), amp: 0.032, cutoff: 1100);
    for (var e = 0; e < 16; e++) {
      final octave = e % 4 == 3 ? 12 : 0;
      t.note(
        at + e * beat / 2,
        midiHz(roots[c] + octave),
        hold: 0.12,
        amp: 0.16,
        wave: Wave.saw,
        cutoff: 900,
        cutoffEnd: 250,
        env: const Env(attack: 0.003, decay: 0.15, sustain: 0.2, release: 0.05),
        seed: e,
      );
    }
    for (var b = 0; b < 8; b += 2) {
      t.kick(at + b * beat, amp: 0.22, from: 120, to: 45);
    }
    // Typing clicks: a fixed rhythm with a few random extras.
    for (var s = 0; s < 32; s++) {
      final on = s % 4 == 2 || r.nextDouble() < 0.18;
      if (!on) continue;
      t.note(
        at + s * beat / 4,
        1800 + r.nextDouble() * 900,
        hold: 0.004,
        amp: 0.05,
        wave: Wave.square,
        cutoff: 6000,
        env: const Env(attack: 0.0005, decay: 0.01, release: 0.005),
      );
    }
    for (var e = 0; e < 8; e++) {
      _hat(t, at + (e + 0.5) * beat, amp: 0.03, decay: 0.03);
    }
    for (final (i, n) in motif[c].indexed) {
      t.bell(
        at + (1 + i * 1.5) * beat + 4 * beat * (c % 2),
        midiHz(n),
        amp: 0.07,
        decay: 0.45,
        ratio: 3.5,
        index: 1.6,
      );
    }
  }
  t.echo(beat * 0.5, feedback: 0.35, mix: 0.25, tone: 3200);
  t.reverb(mix: 0.2);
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
  for (final n in [28, 40, 47]) {
    final hz = (midiHz(n) * len).round() / len;
    t.note(
      0,
      hz,
      hold: len,
      amp: n == 28 ? 0.14 : 0.05,
      wave: n == 28 ? Wave.sine : Wave.saw,
      cutoff: n == 28 ? null : 500,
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
    t.kick(at, amp: 0.25, from: 90, to: 35);
    t.kick(at + beat * 0.5, amp: 0.12, from: 90, to: 35);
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
