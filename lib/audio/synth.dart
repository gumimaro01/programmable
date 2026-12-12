import 'dart:math' as math;
import 'dart:typed_data';

/// A tiny software synthesizer. Every sound in the game is made here from
/// sine, saw, square and noise waves, so the app ships no audio files and
/// needs no sound licences.
///
/// Everything is mono at [synthRate] Hz, written into a [Float32List] and
/// turned into a 16-bit WAV with [encodeWav].
const int synthRate = 32000;

/// Frequency of MIDI note [n] (69 = A4 = 440 Hz).
double midiHz(num n) => 440.0 * math.pow(2, (n - 69) / 12).toDouble();

enum Wave { sine, triangle, saw, square, noise }

/// Simple linear attack / exponential decay / sustain / release envelope.
class Env {
  const Env({
    this.attack = 0.005,
    this.decay = 0.2,
    this.sustain = 0.0,
    this.release = 0.05,
  });
  final double attack, decay, sustain, release;

  /// Level at [t] seconds into a note held for [hold] seconds.
  double at(double t, double hold) {
    double held(double t) {
      if (t < attack) return t / attack;
      final d = t - attack;
      return sustain + (1 - sustain) * math.exp(-d / math.max(decay, 1e-4));
    }

    if (t < hold) return held(t);
    final r = t - hold;
    if (r >= release) return 0;
    return held(hold) * (1 - r / release);
  }

  double length(double hold) => hold + release;
}

/// A buffer that sounds are mixed into. With [loop] set, anything written
/// past the end wraps round to the start, so a music loop has no seam:
/// note tails and echoes from the last bar ring on into the first.
class Track {
  Track(double seconds, {this.loop = false})
    : data = Float32List((seconds * synthRate).round());

  final Float32List data;
  final bool loop;

  int get length => data.length;
  double get seconds => length / synthRate;

  void add(int i, double v) {
    if (loop) {
      data[i % length] += v;
    } else if (i >= 0 && i < length) {
      data[i] += v;
    }
  }

  /// One note: [wave] at [hz] (gliding to [toHz]), shaped by [env], held for
  /// [hold] seconds, through a one-pole low-pass at [cutoff] Hz that can
  /// close over time ([cutoffEnd]). [detune] adds two more voices spread by
  /// that many cents (supersaw-style pads).
  void note(
    double start,
    double hz, {
    double hold = 0.1,
    double amp = 0.3,
    Wave wave = Wave.sine,
    Env env = const Env(),
    double? toHz,
    double? cutoff,
    double? cutoffEnd,
    double detune = 0,
    double vibrato = 0,
    int seed = 1,
  }) {
    final len = (env.length(hold) * synthRate).ceil();
    final s0 = (start * synthRate).round();
    final voices = detune > 0 ? [0.0, detune, -detune] : [0.0];
    final ratios = [for (final c in voices) math.pow(2, c / 1200).toDouble()];
    final phases = List<double>.generate(
      voices.length,
      (i) => i == 0 ? 0 : (i * 0.37) % 1,
    );
    final rnd = math.Random(seed);
    var lp = 0.0;
    var hp = 0.0;
    final glide = toHz != null;
    for (var i = 0; i < len; i++) {
      final t = i / synthRate;
      final e = env.at(t, hold);
      if (e <= 0 && t > hold) break;
      final k = len <= 1 ? 0.0 : i / len;
      var f = glide ? hz * math.pow(toHz / hz, k).toDouble() : hz;
      if (vibrato > 0) f *= 1 + vibrato * math.sin(2 * math.pi * 5.2 * t);
      var v = 0.0;
      for (var j = 0; j < voices.length; j++) {
        final fj = f * ratios[j];
        final dt = fj / synthRate;
        final ph = phases[j];
        v += switch (wave) {
          Wave.sine => math.sin(2 * math.pi * ph),
          Wave.triangle => 1 - 4 * (ph - 0.5).abs(),
          Wave.saw => 2 * ph - 1 - _blep(ph, dt),
          Wave.square =>
            (ph < 0.5 ? 1.0 : -1.0) + _blep(ph, dt) - _blep((ph + 0.5) % 1, dt),
          Wave.noise => rnd.nextDouble() * 2 - 1,
        };
        phases[j] = (ph + dt) % 1;
      }
      v /= voices.length;
      if (cutoff != null) {
        final c = cutoffEnd == null
            ? cutoff
            : cutoff * math.pow(cutoffEnd / cutoff, k).toDouble();
        final a = 1 - math.exp(-2 * math.pi * c / synthRate);
        lp += a * (v - lp);
        v = lp;
      }
      // Gentle DC block so stacked notes do not drift.
      hp = 0.995 * hp + v;
      v = v - 0.005 * hp;
      add(s0 + i, v * e * amp);
    }
  }

  /// Band-limited noise burst: hats ([cutoff] high, [highPass]), snares and
  /// whooshes.
  void noise(
    double start, {
    double hold = 0.02,
    double amp = 0.2,
    Env env = const Env(attack: 0.001, decay: 0.03),
    double cutoff = 9000,
    double? cutoffEnd,
    bool highPass = false,
    int seed = 7,
  }) {
    final len = (env.length(hold) * synthRate).ceil();
    final s0 = (start * synthRate).round();
    final rnd = math.Random(seed);
    var lp = 0.0;
    for (var i = 0; i < len; i++) {
      final t = i / synthRate;
      final k = i / len;
      final c = cutoffEnd == null
          ? cutoff
          : cutoff * math.pow(cutoffEnd / cutoff, k).toDouble();
      final a = 1 - math.exp(-2 * math.pi * c / synthRate);
      final n = rnd.nextDouble() * 2 - 1;
      lp += a * (n - lp);
      final v = highPass ? n - lp : lp;
      add(s0 + i, v * env.at(t, hold) * amp);
    }
  }

  /// Soft electronic kick: a sine that drops from [from] to [to] Hz.
  void kick(
    double start, {
    double amp = 0.6,
    double from = 150,
    double to = 45,
  }) {
    note(
      start,
      from,
      toHz: to,
      hold: 0.02,
      amp: amp,
      env: const Env(attack: 0.001, decay: 0.12, release: 0.1),
    );
  }

  /// FM bell: a sine whose pitch is wobbled by another sine at [ratio] times
  /// the note. Glassy, "digital" tone.
  void bell(
    double start,
    double hz, {
    double amp = 0.2,
    double ratio = 3.5,
    double index = 2.2,
    double decay = 0.6,
  }) {
    final env = Env(attack: 0.002, decay: decay, release: 0.2);
    final hold = decay * 2;
    final len = (env.length(hold) * synthRate).ceil();
    final s0 = (start * synthRate).round();
    for (var i = 0; i < len; i++) {
      final t = i / synthRate;
      final e = env.at(t, hold);
      final m = math.sin(2 * math.pi * hz * ratio * t) * index * e;
      add(s0 + i, math.sin(2 * math.pi * hz * t + m) * e * amp);
    }
  }

  /// Feedback echo of [time] seconds. On a loop the echo runs round the
  /// buffer twice so the first bar also hears the last bar's echoes.
  void echo(
    double time, {
    double feedback = 0.35,
    double mix = 0.3,
    double tone = 3500,
  }) {
    final d = (time * synthRate).round();
    final line = Float32List(d);
    final dry = Float32List.fromList(data);
    final wet = Float32List(length);
    final a = 1 - math.exp(-2 * math.pi * tone / synthRate);
    var lp = 0.0;
    var w = 0;
    final passes = loop ? 2 : 1;
    for (var pass = 0; pass < passes; pass++) {
      for (var i = 0; i < length; i++) {
        final out = line[w];
        lp += a * (out - lp);
        line[w] = dry[i] + lp * feedback;
        w = (w + 1) % d;
        if (pass == passes - 1) wet[i] = lp;
      }
    }
    for (var i = 0; i < length; i++) {
      data[i] = dry[i] + wet[i] * mix;
    }
  }

  /// Small Schroeder reverb (four combs, two all-passes) for space.
  void reverb({double mix = 0.25, double size = 0.8}) {
    const combs = [1116, 1188, 1277, 1356];
    const passes = [556, 441];
    final scale = synthRate / 44100;
    final dry = Float32List.fromList(data);
    final wet = Float32List(length);
    final runs = loop ? 2 : 1;
    for (final c in combs) {
      final n = (c * scale * size).round();
      final buf = Float32List(n);
      var w = 0;
      var lp = 0.0;
      for (var r = 0; r < runs; r++) {
        for (var i = 0; i < length; i++) {
          final out = buf[w];
          lp = out * 0.75 + lp * 0.25;
          buf[w] = dry[i] + lp * 0.8;
          w = (w + 1) % n;
          if (r == runs - 1) wet[i] += out / combs.length;
        }
      }
    }
    for (final a in passes) {
      final n = (a * scale).round();
      final buf = Float32List(n);
      var w = 0;
      final src = Float32List.fromList(wet);
      for (var r = 0; r < runs; r++) {
        for (var i = 0; i < length; i++) {
          final b = buf[w];
          final x = src[i];
          final y = -x + b;
          buf[w] = x + b * 0.5;
          w = (w + 1) % n;
          if (r == runs - 1) wet[i] = y;
        }
      }
    }
    for (var i = 0; i < length; i++) {
      data[i] = dry[i] + wet[i] * mix;
    }
  }

  /// Soft-clips, then scales so the loudest sample is at [peak].
  void master({double peak = 0.8, double drive = 1.2}) {
    var max = 0.0;
    for (var i = 0; i < length; i++) {
      final v = _tanh(data[i] * drive);
      data[i] = v;
      if (v.abs() > max) max = v.abs();
    }
    if (max == 0) return;
    final g = peak / max;
    for (var i = 0; i < length; i++) {
      data[i] *= g;
    }
  }

  /// Short fade-out at the end of a one-shot so it never clicks.
  void fadeTail([double seconds = 0.01]) {
    final n = math.min(length, (seconds * synthRate).round());
    for (var i = 0; i < n; i++) {
      data[length - 1 - i] *= i / n;
    }
  }
}

double _tanh(double x) {
  if (x > 8) return 1;
  if (x < -8) return -1;
  final e = math.exp(2 * x);
  return (e - 1) / (e + 1);
}

/// PolyBLEP: rounds off the jump in a saw or square so high notes do not
/// alias into harsh whistles.
double _blep(double t, double dt) {
  if (dt <= 0) return 0;
  if (t < dt) {
    final x = t / dt;
    return x + x - x * x - 1;
  }
  if (t > 1 - dt) {
    final x = (t - 1) / dt;
    return x * x + x + x + 1;
  }
  return 0;
}

/// 16-bit mono PCM WAV of [samples] (-1..1).
Uint8List encodeWav(Float32List samples, {int rate = synthRate}) {
  final bytes = ByteData(44 + samples.length * 2);
  void str(int o, String s) {
    for (var i = 0; i < s.length; i++) {
      bytes.setUint8(o + i, s.codeUnitAt(i));
    }
  }

  str(0, 'RIFF');
  bytes.setUint32(4, 36 + samples.length * 2, Endian.little);
  str(8, 'WAVE');
  str(12, 'fmt ');
  bytes.setUint32(16, 16, Endian.little);
  bytes.setUint16(20, 1, Endian.little); // PCM
  bytes.setUint16(22, 1, Endian.little); // mono
  bytes.setUint32(24, rate, Endian.little);
  bytes.setUint32(28, rate * 2, Endian.little);
  bytes.setUint16(32, 2, Endian.little);
  bytes.setUint16(34, 16, Endian.little);
  str(36, 'data');
  bytes.setUint32(40, samples.length * 2, Endian.little);
  for (var i = 0; i < samples.length; i++) {
    final v = (samples[i].clamp(-1.0, 1.0) * 32767).round();
    bytes.setInt16(44 + i * 2, v, Endian.little);
  }
  return bytes.buffer.asUint8List();
}
