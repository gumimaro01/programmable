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
    // Test time does not move the real clock: each look at the clock is a
    // second later, so quick taps are not merged.
    var tick = 0;
    Sound.instance = Sound(
      backend: backend,
      clock: () => DateTime(2026).add(Duration(seconds: tick++)),
    );
  });
  tearDown(() => Sound.instance = Sound());

  /// Skips the story to the title.
  Future<void> skipStory(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('opening-skip')));
    await tester.pump();
  }

  testWidgets('the story is told panel by panel, with a click per tap', (
    tester,
  ) async {
    await tester.pumpWidget(ProgrammableApp(opening: true));
    expect(find.byKey(const Key('story-panel-0-0')), findsOneWidget);
    expect(find.byKey(const Key('story-panel-0-1')), findsNothing);
    expect(find.textContaining('グリッド'), findsOneWidget);
    // The music is asked for from the start.
    expect(Sound.instance.wanted, Bgm.lobby);
    await Sound.instance.unlock();
    expect(backend.tracks.last, Bgm.lobby);

    // Each tap shows one more panel and clicks.
    await tester.tap(find.byKey(const Key('opening')));
    await tester.pump();
    expect(find.byKey(const Key('story-panel-0-1')), findsOneWidget);
    expect(backend.effects, [Sfx.tap]);
    await tester.tap(find.byKey(const Key('opening')));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byKey(const Key('opening')));
    await tester.pump();
    // Page 2.
    expect(find.byKey(const Key('story-panel-1-0')), findsOneWidget);
    expect(find.byKey(const Key('story-panel-0-0')), findsNothing);
    // Panels also come on their own.
    await tester.pump(const Duration(seconds: 5));
    expect(find.byKey(const Key('story-panel-1-1')), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 5));
    // After the last panel, the title.
    expect(find.byKey(const Key('opening-title')), findsOneWidget);
    expect(find.byKey(const Key('opening-skip')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('every story panel draws in every design', (tester) async {
    for (final design in DesignTheme.values) {
      final state = GameState()..setDesign(design);
      await tester.pumpWidget(ProgrammableApp(state: state, opening: true));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 700));
        expect(tester.takeException(), isNull, reason: '${design.name} $i');
        await tester.tap(find.byKey(const Key('opening')));
        await tester.pump();
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the opening screen waits for a tap, then goes home', (
    tester,
  ) async {
    await tester.pumpWidget(ProgrammableApp(opening: true));
    expect(find.byKey(const Key('opening')), findsOneWidget);
    expect(find.text('ダイブ開始（1Fから）'), findsNothing);
    await skipStory(tester);
    // The title types in, then the prompt shows.
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('プログラマブル'), findsOneWidget);
    expect(find.text('TAP TO START'), findsOneWidget);
    // The ホーム music is asked for, but nothing plays before a touch.
    expect(Sound.instance.wanted, Bgm.lobby);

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
    await skipStory(tester);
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
      await skipStory(tester);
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
