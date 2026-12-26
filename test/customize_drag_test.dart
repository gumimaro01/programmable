import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/game/parts.dart';
import 'package:programmable/main.dart';
import 'package:programmable/ui/part_icons.dart';

Future<void> openCustomize(WidgetTester tester, GameState state) async {
  tester.view.physicalSize = const Size(1080, 4400);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProgrammableApp(state: state));
  await tester.tap(
    find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text('カスタマイズ'),
    ),
  );
  await tester.pumpAndSettle();
}

/// Long-presses [from] and drags it onto [to].
Future<void> dragTo(WidgetTester tester, Finder from, Finder to) async {
  final g = await tester.startGesture(tester.getCenter(from));
  await tester.pump(const Duration(milliseconds: 600));
  await g.moveTo(tester.getCenter(to));
  await tester.pump();
  await g.moveTo(tester.getCenter(to) + const Offset(1, 1));
  await tester.pump();
  await g.up();
  await tester.pumpAndSettle();
}

/// A state with a 200W power supply fitted, so a second RAM fits.
GameState bigPower() {
  final s = GameState(gold: 100000);
  s.buyPart(partCatalog['psu_200']!);
  final psu = s.rig.spare(PartKind.psu).single;
  expect(s.fitPart(psu, replacing: s.rig.fitted(PartKind.psu).single), isNull);
  return s;
}

void main() {
  test('swapping two fitted RAMs preserves the device program', () {
    final s = bigPower();
    s.buyPart(ram4);
    final extra = s.rig.spare(PartKind.ram).single;
    expect(s.fitPart(extra), isNull);
    final first = s.rig.fitted(PartKind.ram).first;
    final file = s.selectedProgram;
    expect(s.swapFitted(first, extra), isNull);
    expect(s.rig.fitted(PartKind.ram).first, extra);
    expect(s.selectedProgram, file);
    expect(s.swapFitted(first, s.rig.fitted(PartKind.cpu).first), isNotNull);
  });

  testWidgets('parts are drawn as pictures', (tester) async {
    // The last HARD level has a slot for every kind.
    final state = GameState(gold: 1 << 30)..reverseBestFloor = 1;
    while (state.upgradeBoard() == null) {}
    await openCustomize(tester, state);
    for (final k in PartKind.values) {
      expect(find.byKey(Key('part-icon-${k.name}')), findsWidgets);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('drag a spare CPU onto the fitted one to swap it in', (
    tester,
  ) async {
    final state = GameState(gold: 5000);
    state.buyPart(shopParts.firstWhere((s) => s.id == 'cpu_1_2'));
    await openCustomize(tester, state);
    final spare = state.rig.spare(PartKind.cpu).single;
    final fitted = state.rig.fitted(PartKind.cpu).single;
    expect(find.byKey(const Key('equipment-tray')), findsNothing);
    await tester.tap(find.byKey(Key('slot-cpu-${fitted.id}')));
    await tester.pumpAndSettle();
    final from = find.byKey(Key('spare-${spare.id}'));
    await tester.ensureVisible(from);
    await tester.pumpAndSettle();
    await dragTo(tester, from, find.byKey(Key('slot-cpu-${fitted.id}')));
    expect(state.hardware.cpuSpeed, 1.2);
    expect(state.rig.isFitted(fitted), isFalse);
  });

  testWidgets('drag a spare RAM into an empty slot, then off again', (
    tester,
  ) async {
    final state = bigPower();
    state.buyPart(ram4);
    await openCustomize(tester, state);
    final spare = state.rig.spare(PartKind.ram).single;
    await tester.tap(find.byKey(const Key('slot-ram-empty-1')));
    await tester.pumpAndSettle();
    final from = find.byKey(Key('spare-${spare.id}'));
    await tester.ensureVisible(from);
    await tester.pumpAndSettle();
    await dragTo(tester, from, find.byKey(const Key('slot-ram-empty-1')));
    expect(state.rig.isFitted(spare), isTrue);
    expect(state.hardware.ramCount, 2);
    final slot = find.byKey(Key('slot-ram-${spare.id}'));
    await tester.tap(slot);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('spare-drop')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(slot);
    await tester.pumpAndSettle();
    await dragTo(tester, slot, find.byKey(const Key('spare-drop')));
    expect(state.rig.isFitted(spare), isFalse);
    expect(state.hardware.ramCount, 1);
  });

  testWidgets('tapping a spare CPU swaps it in when the slot is full', (
    tester,
  ) async {
    final state = GameState(gold: 5000);
    state.buyPart(shopParts.firstWhere((s) => s.id == 'cpu_1_2'));
    await openCustomize(tester, state);
    final spare = state.rig.spare(PartKind.cpu).single;
    await tester.tap(find.text('CPU 0.8x'));
    await tester.pumpAndSettle();
    expect(find.textContaining('アイコンをドラッグ'), findsOneWidget);
    await tester.tap(find.byKey(Key('spare-${spare.id}')));
    await tester.pumpAndSettle();
    expect(state.rig.isFitted(spare), isTrue);
  });

  testWidgets(
    'phone drag can pause, cancel, retry and install without scrolling the socket away',
    (t) async {
      final state = bigPower()..buyPart(ram4);
      await openCustomize(t, state);
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 640);
      await t.pumpAndSettle();
      final slot = find.byKey(const Key('slot-ram-empty-1'));
      await t.ensureVisible(slot);
      await t.tap(slot);
      await t.pumpAndSettle();
      final part = state.rig.spare(PartKind.ram).single;
      final handle = find.byKey(Key('drag-handle-${part.id}'));
      final end = t.getCenter(slot);
      for (final cancel in [true, false]) {
        final start = t.getCenter(handle);
        final g = await t.startGesture(start);
        await g.moveBy(const Offset(0, -25));
        await t.pump(const Duration(milliseconds: 250));
        for (var i = 1; i <= 10; i++) {
          await g.moveTo(Offset.lerp(start, end, i / 10)!);
          await t.pump(const Duration(milliseconds: 20));
        }
        await t.pump(const Duration(seconds: 1));
        expect(t.getCenter(slot), end);
        if (cancel) {
          await g.cancel();
        } else {
          await g.up();
        }
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        expect(state.rig.isFitted(part), !cancel);
      }
      expect(state.maxRamGb, 8);
      await t.ensureVisible(find.byKey(const Key('program-slot-0')));
      expect(find.byKey(const Key('program-slot-1')), findsNothing);
      expect(find.text('RAM 3 / 8GB'), findsOneWidget);
    },
  );

  test('every part kind has a picture', () {
    for (final k in PartKind.values) {
      expect(PartIcon(k).kind, k);
    }
  });
}
