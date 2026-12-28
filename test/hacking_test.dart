import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/game/catalog.dart';
import 'package:programmable/ui/chip_card.dart';
import 'package:programmable/ui/hacking_screen.dart';
import 'package:programmable/ui/theme.dart';

void main() {
  test('rarer pulls run longer hacking code', () {
    var last = 0;
    for (final r in Rarity.values) {
      final lines = hackingScript(r, seed: 1);
      expect(lines.length, hackLinesByRarity[r]);
      expect(lines.length, greaterThan(last));
      expect(lines.last, contains('ACCESS GRANTED'));
      last = lines.length;
    }
  });

  test('the best rarity of a pull decides the length', () {
    final c = BlockType.values.firstWhere((t) => rarityOf(t) == Rarity.c);
    final sr = BlockType.values.firstWhere((t) => rarityOf(t) == Rarity.sr);
    expect(bestRarity([c, sr, c]), Rarity.sr);
    expect(bestRarity([c]), Rarity.c);
  });

  testWidgets('types the code, then shows the chips; a tap skips', (
    tester,
  ) async {
    final c = BlockType.values.firstWhere((t) => rarityOf(t) == Rarity.c);
    await tester.pumpWidget(
      MaterialApp(home: HackingScreen(pulled: [c], seed: 1)),
    );
    expect(find.byKey(const Key('hacking-results')), findsNothing);
    await tester.pump(hackLineDuration);
    expect(find.byKey(const Key('hacking-close')), findsNothing);
    await tester.tap(find.byKey(const Key('hacking')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('hacking-results')), findsOneWidget);
    expect(find.text(c.label), findsOneWidget);
    expect(find.textContaining('ACCESS GRANTED'), findsOneWidget);
  });

  test('the code climbs from C to the best rarity one step at a time', () {
    for (final best in Rarity.values) {
      final lines = hackingScript(best, seed: 1);
      final steps = [
        for (var i = 0; i < lines.length; i++) hackRarityAt(best, i),
      ];
      expect(steps.first, Rarity.c);
      expect(steps.toSet().toList(), Rarity.values.take(best.index + 1));
      for (var i = 1; i < steps.length; i++) {
        final up = steps[i].index - steps[i - 1].index;
        expect(up, anyOf(0, 1), reason: '${best.label} line $i');
        expect(
          lines[i].contains('${steps[i].label}-class signal'),
          up == 1,
          reason: '${best.label} line $i',
        );
      }
      // The closing lines are in the best rarity's colour.
      expect(steps[steps.length - 2], best);
      expect(lines[lines.length - 2], contains('decrypt'));
    }
  });

  testWidgets('the screen changes colour through every rarity', (tester) async {
    final xr = BlockType.values.firstWhere((t) => rarityOf(t) == Rarity.xr);
    await tester.pumpWidget(
      MaterialApp(home: HackingScreen(pulled: [xr], seed: 1)),
    );
    final pal = tester.element(find.byType(HackingScreen)).pal;
    final seen = <Color>[];
    while (find.byType(LinearProgressIndicator).evaluate().isNotEmpty) {
      final color = tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .color!;
      if (seen.isEmpty || seen.last != color) seen.add(color);
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(seen, [
      for (final r in Rarity.values.take(Rarity.xr.index + 1)) pal.rarity(r),
    ]);
    await tester.pumpAndSettle();
  });

  test('SR and SSR shake, LR and XR shake harder and zoom', () {
    double peak(Rarity r) =>
        [for (var i = 0; i <= 100; i++) hackShake(r, i / 100).abs()]
            .reduce(math.max);
    expect(peak(Rarity.r), 0);
    expect(peak(Rarity.sr), greaterThan(0));
    expect(peak(Rarity.xr), greaterThan(peak(Rarity.ssr)));
    expect(hackShake(Rarity.xr, 1), 0);
    expect(hackZoom(Rarity.ssr, 0.5), 1);
    expect(hackZoom(Rarity.lr, 0.5), greaterThan(1.4));
    expect(hackZoom(Rarity.lr, 1), 1);
  });

  testWidgets('the first card of a chip the player never had says "new"', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: HackingScreen(
          pulled: [
            BlockType.jab,
            BlockType.tweak,
            BlockType.jab,
            BlockType.megaton,
            BlockType.gigaBreak,
          ],
          fresh: {BlockType.jab, BlockType.megaton, BlockType.gigaBreak},
          seed: 1,
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('hacking')));
    await tester.pumpAndSettle();
    expect(find.text('図鑑に新規登録  +3種'), findsOneWidget);
    for (final (i, says) in [true, false, false, true, true].indexed) {
      expect(
        find.descendant(
          of: find.byKey(Key('hacking-chip-$i')),
          matching: find.text('new'),
        ),
        says ? findsOneWidget : findsNothing,
        reason: 'card $i',
      );
    }
  });

  testWidgets('results are chips; tapping one shows its effect', (
    tester,
  ) async {
    final c = BlockType.values.firstWhere((t) => rarityOf(t) == Rarity.c);
    final ssr = BlockType.values.firstWhere((t) => rarityOf(t) == Rarity.ssr);
    final xr = BlockType.values.firstWhere((t) => rarityOf(t) == Rarity.xr);
    await tester.pumpWidget(
      MaterialApp(home: HackingScreen(pulled: [c, ssr, xr], seed: 1)),
    );
    await tester.tap(find.byKey(const Key('hacking')));
    await tester.pump();
    // Mid-reveal: the XR chip is zoomed and the screen is shaking.
    await tester.pump(hackRevealDuration * 0.3);
    expect(find.byKey(Key('chip-glow-${ssr.name}')), findsOneWidget);
    expect(find.byKey(Key('chip-glow-${c.name}')), findsNothing);
    expect(find.byKey(Key('chip-backlight-${xr.name}')), findsOneWidget);
    expect(find.byKey(Key('chip-backlight-${ssr.name}')), findsNothing);
    await tester.pumpAndSettle();
    expect(find.byType(ChipCard), findsNWidgets(3));
    expect(
      tester
          .widget<Transform>(find.byKey(const Key('hacking-shake')))
          .transform
          .getTranslation()
          .x,
      0,
    );
    await tester.tap(find.byKey(const Key('hacking-chip-0')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('block-detail')), findsOneWidget);
    expect(find.text(blockDescription(c)), findsOneWidget);
  });
}
