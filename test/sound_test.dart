import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/audio/sound.dart';
import 'package:programmable/audio/sounds.dart';
import 'package:programmable/audio/synth.dart';
import 'package:programmable/battle/balance.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/battle/hardware.dart';
import 'package:programmable/battle/program.dart';
import 'package:programmable/ui/battle_screen.dart';
import 'package:programmable/ui/hacking_screen.dart';
import 'package:programmable/ui/widgets.dart';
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

  final volumeLog = <(double, double)>[];

  @override
  void volumes({required double bgm, required double se}) =>
      volumeLog.add((bgm, se));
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

    test('boss blasts are longer; the battle waits until the boss is gone', () {
      double secs(Sfx s) => sfxSamples(s).length / synthRate;
      expect(secs(Sfx.midBossDown), greaterThan(secs(Sfx.enemyDown)));
      expect(secs(Sfx.bossDown), greaterThan(secs(Sfx.midBossDown)));
      for (final rank in EnemyRank.values) {
        final hold = defeatHold(rank).inMilliseconds / 1000;
        if (rank == EnemyRank.normal) {
          expect(hold, 0);
        } else {
          // The last blast, the boss fades away, and the ship moves on.
          final blasts = blastsFor(rank);
          expect(
            hold,
            closeTo(blasts.last + vanishSeconds, 0.01),
            reason: '$rank',
          );
          expect(hold, lessThan(secs(downFor(rank))), reason: '$rank');
          expect(blasts.length, greaterThanOrEqualTo(4), reason: '$rank');
          expect(blasts.last, lessThan(secs(downFor(rank))));
        }
      }
    });

    test('each boss has its own music and alarm', () {
      final music = EnemyRank.values.map(battleMusic).toSet();
      expect(music, hasLength(EnemyRank.values.length));
      expect(alertFor(EnemyRank.normal), isNull);
      expect(alertFor(EnemyRank.midBoss), Sfx.midBossAlert);
      expect(alertFor(EnemyRank.boss), Sfx.bossAlert);
      for (final rank in [EnemyRank.midBoss, EnemyRank.boss]) {
        final alarm = sfxSamples(alertFor(rank)!).length / synthRate;
        expect(alarm, closeTo(alertSeconds(rank), 0.01), reason: '$rank');
      }
    });

    test('chip clicks are short and snappy', () {
      for (final s in [
        Sfx.dragStart,
        Sfx.drop,
        Sfx.cancel,
        Sfx.equip,
        Sfx.unequip,
      ]) {
        expect(sfxSamples(s).length / synthRate, lessThanOrEqualTo(0.2));
      }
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

  group('gacha music', () {
    testWidgets('a pull plays its own loop, then the gacha loop comes back', (
      tester,
    ) async {
      final sound = Sound();
      Sound.instance = sound;
      addTearDown(() => Sound.instance = Sound());
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      const HackingScreen(pulled: [BlockType.normalAttack]),
                ),
              ),
              child: const Text('pull'),
            ),
          ),
        ),
      );
      sound.enterZone(#mining, Bgm.deepScan);
      await tester.tap(find.text('pull'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(sound.wanted, Bgm.decrypt);
      await tester.pumpAndSettle();
      // Still looping once the chips are shown.
      expect(sound.wanted, Bgm.decrypt);
      Navigator.of(tester.element(find.byType(HackingScreen))).pop();
      await tester.pumpAndSettle();
      expect(sound.wanted, Bgm.deepScan);
    });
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

  group('boss floors', () {
    late Sound sound;
    setUp(() {
      sound = Sound();
      Sound.instance = sound;
    });
    tearDown(() => Sound.instance = Sound());

    Future<void> start(
      WidgetTester tester,
      int floor, {
      Hardware hardware = const Hardware(ramGb: [24], ssdBlocks: 10),
    }) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: BattleScreen(
            hardware: hardware,
            files: const [
              ProgramFile('t.prg', [BlockType.jab]),
            ],
            startFloor: floor,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }

    testWidgets('a mid-boss sounds the WARNING alarm with its own music', (
      tester,
    ) async {
      await start(tester, 10);
      expect(sound.played, contains(Sfx.midBossAlert));
      expect(sound.wanted, Bgm.guardian);
      expect(find.byKey(const Key('emergency-midBoss')), findsOneWidget);
      expect(find.text('WARNING'), findsOneWidget);
      // The banner goes after the alarm; the red glow stays.
      for (var i = 0; i < 25; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byKey(const Key('emergency-banner')), findsNothing);
      expect(find.byKey(const Key('emergency-midBoss')), findsOneWidget);
    });

    testWidgets('the big boss sounds EMERGENCY with its own music', (
      tester,
    ) async {
      await start(tester, 100);
      expect(sound.played, contains(Sfx.bossAlert));
      expect(sound.wanted, Bgm.overlord);
      expect(find.text('EMERGENCY'), findsOneWidget);
    });

    testWidgets('B1000 alone uses the final core theme', (tester) async {
      await start(tester, 1000);
      expect(sound.wanted, Bgm.finalCore);
    });

    testWidgets('normal floors have no alarm', (tester) async {
      await start(tester, 11);
      expect(sound.wanted, Bgm.breach);
      expect(find.byKey(const Key('emergency-normal')), findsNothing);
      expect(find.byKey(const Key('emergency-banner')), findsNothing);
    });

    testWidgets('a mid-boss beaten as it arrives does not show 11F early', (
      tester,
    ) async {
      // 黒蝕連星 clears 8F and 9F at once; the ship moves to 10F and the
      // mid-boss falls while its floor number is still flashing.
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: BattleScreen(
            hardware: const Hardware(cpuSpeed: 4, ramGb: [24], ssdBlocks: 10),
            files: const [
              ProgramFile('t.prg', [BlockType.eclipse]),
            ],
            startFloor: 8,
          ),
        ),
      );
      var frames = 0;
      while (!sound.played.contains(Sfx.midBossDown) && frames++ < 400) {
        await tester.pump(const Duration(milliseconds: 50));
        // Moving on, nothing names the next floor before arrival.
        if (find.textContaining('FLOOR B8 /').evaluate().isNotEmpty) {
          expect(find.text('NODE 0008'), findsOneWidget);
          expect(find.textContaining('次:'), findsNothing);
        }
      }
      expect(sound.played, contains(Sfx.midBossDown));
      final hold = defeatHold(EnemyRank.midBoss).inMilliseconds;
      final travel = (travelSeconds * 1000).round();
      for (var ms = 0; ms < hold + travel - 100; ms += 50) {
        expect(find.text('B11'), findsNothing);
        expect(find.textContaining('FLOOR B10 /'), findsOneWidget);
        expect(find.text('NODE 0010'), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 50));
      }
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      // Arrived: 11F shows now.
      expect(find.textContaining(RegExp(r'FLOOR B1[1-9] /')), findsOneWidget);
    });

    testWidgets('a destroyed mid-boss plays its blast before 11F starts', (
      tester,
    ) async {
      // A very fast CPU, so the mid-boss falls within a few frames.
      await start(
        tester,
        10,
        hardware: const Hardware(cpuSpeed: 40, ramGb: [24], ssdBlocks: 10),
      );
      var frames = 0;
      while (!sound.played.contains(Sfx.midBossDown) && frames++ < 200) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(sound.played, contains(Sfx.midBossDown));
      // The alarm stops at once; the music keeps playing through the
      // blasts, and the next floor waits.
      expect(find.byKey(const Key('emergency-midBoss')), findsNothing);
      expect(sound.wanted, Bgm.guardian);
      // Until the blasts are over the screen stays on the beaten 10F boss:
      // no 11F enemy, no hits on it.
      String hp() =>
          tester.widget<Meter>(find.byKey(const Key('battle-hp'))).valueText;
      final hold = defeatHold(EnemyRank.midBoss).inMilliseconds;
      for (var ms = 0; ms < hold - 150; ms += 50) {
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.textContaining('FLOOR B10 /'), findsOneWidget);
        expect(hp(), startsWith('0 /'));
        expect(find.byKey(const Key('floor-flash')), findsNothing);
        expect(sound.wanted, Bgm.guardian);
      }
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      // The blasts are over: the normal music comes in and the ship moves on,
      // still showing 10F until it arrives.
      expect(sound.wanted, Bgm.breach, reason: '${sound.played}');
      expect(find.textContaining('FLOOR B10 /'), findsOneWidget);
      final travel = (travelSeconds * 1000).round();
      for (var ms = 0; ms < travel + 100; ms += 50) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.textContaining(RegExp(r'FLOOR B1[1-9] /')), findsOneWidget);
      expect(find.byKey(const Key('floor-flash')), findsOneWidget);
    });
  });

  group('volume and opening', () {
    test('volumes are saved, and old saves are at full volume', () {
      final g = GameState()
        ..setBgmVolume(0.3)
        ..setSeVolume(0.55);
      final copy = GameState()..restore(g.toJson());
      expect(copy.bgmVolume, closeTo(0.3, 1e-9));
      expect(copy.seVolume, closeTo(0.55, 1e-9));
      final old = g.toJson();
      (old['settings'] as Map)
        ..remove('bgmVolume')
        ..remove('seVolume');
      final fromOld = GameState()..restore(old);
      expect(fromOld.bgmVolume, 1);
      expect(fromOld.seVolume, 1);
    });

    test('the engine gets the volumes once sound starts', () async {
      final backend = _FakeBackend();
      final sound = Sound(backend: backend)..setVolumes(bgm: 0.4, se: 0.8);
      expect(backend.volumeLog, isEmpty);
      await sound.unlock();
      expect(backend.volumeLog.last, (0.4, 0.8));
      sound.setVolumes(bgm: 0.2, se: 0.8);
      expect(backend.volumeLog.last, (0.2, 0.8));
    });

    testWidgets('設定 has a volume slider for BGM and 効果音', (tester) async {
      final sound = Sound();
      Sound.instance = sound;
      addTearDown(() => Sound.instance = Sound());
      final state = GameState();
      await tester.pumpWidget(ProgrammableApp(state: state));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('設定'));
      await tester.pumpAndSettle();
      final bgm = find.byKey(const Key('bgmVolume'));
      final se = find.byKey(const Key('seVolume'));
      expect(bgm, findsOneWidget);
      expect(se, findsOneWidget);
      // Drag the BGM thumb from the right end towards the left.
      final slider = find.descendant(of: bgm, matching: find.byType(Slider));
      await tester.drag(slider, const Offset(-120, 0));
      await tester.pumpAndSettle();
      expect(state.bgmVolume, lessThan(1));
      expect(sound.bgmVolume, state.bgmVolume);
    });
  });
}
