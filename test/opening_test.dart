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

  Future<void> tapScreen(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('opening')));
    await tester.pump();
  }

  testWidgets('the title comes first; a tap plays the story', (tester) async {
    await tester.pumpWidget(ProgrammableApp(opening: true));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('プログラマブル'), findsOneWidget);
    expect(find.text('TAP TO START'), findsOneWidget);
    expect(find.byKey(const Key('story-panel-0-0')), findsNothing);
    // The music is asked for from the start.
    expect(Sound.instance.wanted, Bgm.lobby);
    await Sound.instance.unlock();
    expect(backend.tracks.last, Bgm.lobby);

    await tapScreen(tester);
    expect(backend.effects, [Sfx.open]);
    expect(find.byKey(const Key('story-panel-0-0')), findsOneWidget);
    expect(find.textContaining('グリッド'), findsOneWidget);
    expect(find.text('ダイブ開始（1Fから）'), findsNothing);
  });

  testWidgets('panels 1-3 come on their own, then each needs a tap', (
    tester,
  ) async {
    await tester.pumpWidget(ProgrammableApp(opening: true));
    await Sound.instance.unlock();
    await tapScreen(tester);
    await tester.pump(const Duration(seconds: 5));
    expect(find.byKey(const Key('story-panel-0-1')), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    expect(find.byKey(const Key('story-panel-0-2')), findsOneWidget);
    // The third panel stays until a tap.
    await tester.pump(const Duration(seconds: 20));
    expect(find.byKey(const Key('story-panel-0-2')), findsOneWidget);
    expect(find.byKey(const Key('story-panel-1-0')), findsNothing);
    backend.effects.clear();
    await tapScreen(tester);
    expect(find.byKey(const Key('story-panel-1-0')), findsOneWidget);
    expect(backend.effects, [Sfx.tap]);
    await tester.pump(const Duration(seconds: 20));
    expect(find.byKey(const Key('story-panel-1-1')), findsNothing);
    await tapScreen(tester);
    expect(find.byKey(const Key('story-panel-1-1')), findsOneWidget);
    await tapScreen(tester);
    expect(find.byKey(const Key('story-panel-1-2')), findsOneWidget);
    // A tap after the last panel goes home.
    await tapScreen(tester);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const Key('opening')), findsNothing);
    expect(find.text('ダイブ開始（1Fから）'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('SKIP in the story goes home', (tester) async {
    await tester.pumpWidget(ProgrammableApp(opening: true));
    await tapScreen(tester);
    await tester.tap(find.byKey(const Key('opening-skip')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const Key('opening')), findsNothing);
    expect(find.text('ダイブ開始（1Fから）'), findsOneWidget);
  });

  testWidgets('the tutorial comes after the opening on a first start', (
    tester,
  ) async {
    final state = GameState()..needsTutorial = true;
    await tester.pumpWidget(ProgrammableApp(state: state, opening: true));
    await tapScreen(tester);
    await tester.tap(find.byKey(const Key('opening-skip')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const Key('opening')), findsNothing);
  });

  for (final design in DesignTheme.values) {
    testWidgets('the title and every panel draw in the ${design.name} design', (
      tester,
    ) async {
      final state = GameState()..setDesign(design);
      await tester.pumpWidget(ProgrammableApp(state: state, opening: true));
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('TAP TO START'), findsOneWidget);
      for (var i = 0; i < 6; i++) {
        await tapScreen(tester);
        await tester.pump(const Duration(milliseconds: 700));
        expect(tester.takeException(), isNull, reason: '${design.name} $i');
      }
    });
  }

  testWidgets('tests and the default app skip the opening', (tester) async {
    await tester.pumpWidget(ProgrammableApp());
    expect(find.byKey(const Key('opening')), findsNothing);
    expect(find.text('ダイブ開始（1Fから）'), findsOneWidget);
  });
}
