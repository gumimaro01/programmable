import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/audio/sound.dart';
import 'package:programmable/game/appearance.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/main.dart';

class _FakeBackend implements SoundBackend {
  final effects = <Sfx>[];
  final tracks = <Bgm?>[];

  @override
  Future<void> start() async {}

  @override
  void play(Sfx s, {Duration delay = Duration.zero}) => effects.add(s);

  @override
  void music(Bgm? track) => tracks.add(track);

  @override
  void suspend(bool paused) {}

  @override
  void volumes({required double bgm, required double se}) {}
}

void main() {
  late _FakeBackend backend;
  setUp(() {
    backend = _FakeBackend();
    Sound.instance = Sound(backend: backend);
  });
  tearDown(() => Sound.instance = Sound());

  testWidgets('the opening screen waits for a tap, then goes home', (
    tester,
  ) async {
    await tester.pumpWidget(ProgrammableApp(opening: true));
    expect(find.byKey(const Key('opening')), findsOneWidget);
    expect(find.text('ダイブ開始（1Fから）'), findsNothing);
    // The title types in, then the prompt shows.
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('プログラマブル'), findsOneWidget);
    expect(find.text('TAP TO START'), findsOneWidget);
    // The ホーム music is asked for, but nothing plays before a touch.
    expect(Sound.instance.wanted, Bgm.lobby);
    expect(backend.tracks, isEmpty);

    await tester.tap(find.byKey(const Key('opening')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const Key('opening')), findsNothing);
    expect(find.text('ダイブ開始（1Fから）'), findsOneWidget);
    // The tap starts the sound: one click and the ホーム music.
    expect(backend.effects, contains(Sfx.open));
    expect(backend.tracks.last, Bgm.lobby);
  });

  testWidgets('the tutorial comes after the opening on a first start', (
    tester,
  ) async {
    final state = GameState()..needsTutorial = true;
    await tester.pumpWidget(ProgrammableApp(state: state, opening: true));
    await tester.pump(const Duration(seconds: 2));
    await tester.tap(find.byKey(const Key('opening')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const Key('opening')), findsNothing);
  });

  for (final design in DesignTheme.values) {
    testWidgets('the opening screen draws in the ${design.name} design', (
      tester,
    ) async {
      final state = GameState()..setDesign(design);
      await tester.pumpWidget(ProgrammableApp(state: state, opening: true));
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
      expect(find.text('TAP TO START'), findsOneWidget);
    });
  }

  testWidgets('tests and the default app skip the opening', (tester) async {
    await tester.pumpWidget(ProgrammableApp());
    expect(find.byKey(const Key('opening')), findsNothing);
    expect(find.text('ダイブ開始（1Fから）'), findsOneWidget);
  });
}
