import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/game/catalog.dart';
import 'package:programmable/ui/hacking_screen.dart';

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

  testWidgets('types the code, then lists the blocks; a tap skips', (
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
}
