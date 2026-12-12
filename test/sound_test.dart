import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/audio/sound.dart';
import 'package:programmable/audio/sounds.dart';
import 'package:programmable/audio/synth.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/main.dart';

class _FakeBackend implements SoundBackend {
  final effects = <Sfx>[];
  final tracks = <Bgm?>[];
  bool started = false;

  @override
  Future<void> start() async => started = true;

  @override
  void play(Sfx s, {Duration delay = Duration.zero}) => effects.add(s);

  @override
  void music(Bgm? track) => tracks.add(track);

  @override
  void suspend(bool paused) {}
}

double _rms(Float32List d) =>
    math.sqrt(d.fold<double>(0, (s, v) => s + v * v) / d.length);

void main() {
  group('synthesized sounds', () {
    test('every effect is short, finite and below full scale', () {
      for (final s in Sfx.values) {
        final d = sfxSamples(s);
        expect(d.length, greaterThan(0), reason: '$s');
        expect(d.length / synthRate, lessThanOrEqualTo(3.5), reason: '$s');
        final peak = d.fold<double>(0, (m, v) => math.max(m, v.abs()));
        expect(peak, inInclusiveRange(0.05, 0.9), reason: '$s');
        expect(d.every((v) => v.isFinite), isTrue, reason: '$s');
        // Ends in silence: no click when it stops.
        expect(d.last.abs(), lessThan(0.01), reason: '$s');
      }
    });

    test('rarer gacha reveals last longer', () {
      final order = [
        Rarity.c,
        Rarity.r,
        Rarity.sr,
        Rarity.ssr,
        Rarity.lr,
        Rarity.xr,
      ].map((r) => sfxSamples(revealFor(r)).length).toList();
      for (var i = 1; i < order.length; i++) {
        expect(order[i], greaterThan(order[i - 1]));
      }
      expect(revealFor(Rarity.uc), Sfx.revealC);
      expect(revealFor(Rarity.zr), Sfx.revealXR);
    });

    test('music loops are seamless and equally loud', () {
      final levels = <double>[];
      for (final b in Bgm.values) {
        final d = bgmSamples(b);
        final seconds = d.length / synthRate;
        expect(seconds, inInclusiveRange(15, 35), reason: '$b');
        // The last sample runs straight into the first.
        expect((d.last - d.first).abs(), lessThan(0.05), reason: '$b');
        expect(d.every((v) => v.isFinite && v.abs() <= 1), isTrue);
        levels.add(20 * math.log(_rms(d)) / math.ln10);
      }
      final spread = levels.reduce(math.max) - levels.reduce(math.min);
      expect(spread, lessThan(3), reason: 'loudness in dB: $levels');
    });

    test('WAV header matches the samples', () {
      final wav = renderSfx(Sfx.tap);
      final b = ByteData.sublistView(wav);
      expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
      expect(String.fromCharCodes(wav.sublist(8, 12)), 'WAVE');
      expect(b.getUint32(24, Endian.little), synthRate);
      expect(b.getUint32(40, Endian.little), wav.length - 44);
    });
  });

  group('Sound', () {
    late _FakeBackend backend;
    late DateTime now;
    late Sound sound;

    setUp(() {
      backend = _FakeBackend();
      now = DateTime(2026);
      sound = Sound(backend: backend, clock: () => now);
    });

    test('nothing reaches the engine before the first touch', () async {
      sound.enterZone(#home, Bgm.lobby);
      sound.play(Sfx.tap);
      expect(backend.effects, isEmpty);
      expect(backend.tracks, isEmpty);
      await sound.unlock();
      expect(backend.started, isTrue);
      expect(backend.tracks, [Bgm.lobby]);
      now = now.add(const Duration(seconds: 1));
      sound.play(Sfx.tap);
      expect(backend.effects, [Sfx.tap]);
    });

    test('the newest screen picks the music; closing it brings back the '
        'one below', () async {
      await sound.unlock();
      sound.enterZone(#home, Bgm.lobby);
      sound.enterZone(#battle, Bgm.breach);
      expect(sound.playing, Bgm.breach);
      sound.updateZone(#home, Bgm.workshop);
      expect(sound.playing, Bgm.breach);
      sound.leaveZone(#battle);
      expect(sound.playing, Bgm.workshop);
      expect(backend.tracks, [Bgm.lobby, Bgm.breach, Bgm.workshop]);
    });

    test('BGM and 効果音 switches', () async {
      await sound.unlock();
      sound.enterZone(#home, Bgm.lobby);
      sound.bgmOn = false;
      expect(backend.tracks.last, isNull);
      sound.bgmOn = true;
      expect(backend.tracks.last, Bgm.lobby);
      sound.seOn = false;
      sound.play(Sfx.buy);
      expect(backend.effects, isEmpty);
    });

    test(
      'rapid effects are thinned out and blips yield to bigger sounds',
      () async {
        await sound.unlock();
        for (var i = 0; i < 10; i++) {
          sound.play(Sfx.hit);
          now = now.add(const Duration(milliseconds: 16));
        }
        expect(backend.effects.where((s) => s == Sfx.hit).length, 2);
        now = now.add(const Duration(seconds: 1));
        backend.effects.clear();
        sound.play(Sfx.gachaStart);
        sound.play(Sfx.open);
        expect(backend.effects, [Sfx.gachaStart]);
      },
    );
  });

  group('settings', () {
    test('sound switches are saved, and old saves have both on', () {
      final g = GameState()
        ..setBgmOn(false)
        ..setSeOn(false);
      final copy = GameState()..restore(g.toJson());
      expect(copy.bgmOn, isFalse);
      expect(copy.seOn, isFalse);
      final old = g.toJson()..remove('settings');
      final fromOld = GameState()..restore(old);
      expect(fromOld.bgmOn, isTrue);
      expect(fromOld.seOn, isTrue);
    });

    testWidgets('設定 has BGM and 効果音 switches; tabs change the music', (
      tester,
    ) async {
      final sound = Sound();
      Sound.instance = sound;
      addTearDown(() => Sound.instance = Sound());
      final state = GameState();
      await tester.pumpWidget(ProgrammableApp(state: state));
      await tester.pumpAndSettle();
      expect(sound.wanted, Bgm.lobby);

      await tester.tap(find.byKey(const Key('tab-program')));
      await tester.pumpAndSettle();
      expect(sound.wanted, Bgm.workshop);
      expect(sound.played, contains(Sfx.tab));

      await tester.tap(find.byKey(const Key('tab-home')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('設定'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('bgmSwitch')));
      await tester.pumpAndSettle();
      expect(state.bgmOn, isFalse);
      expect(sound.bgmOn, isFalse);
      expect(sound.playing, isNull);
      await tester.tap(find.byKey(const Key('seSwitch')));
      await tester.pumpAndSettle();
      expect(state.seOn, isFalse);
      expect(sound.seOn, isFalse);
    });
  });
}
