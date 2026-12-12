import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/balance.dart';
import 'package:programmable/ui/enemy_painter.dart';
import 'package:programmable/ui/theme.dart';

void main() {
  test('armour introduced at each boss persists until the next sector', () {
    expect(enemyStage(1), 0);
    for (int floor = 2; floor <= maxFloor; floor++) {
      final change = enemyStage(floor) - enemyStage(floor - 1);
      expect(
        change,
        rankForFloor(floor) == EnemyRank.boss ? 1 : 0,
        reason: '${floor}F',
      );
    }
    expect(enemyStage(maxFloor), 10);
  });

  test('all ranks and forms restore the arena canvas after a hit', () {
    for (final design in DesignTheme.values) {
      final palette = AppPalette.of(design, AccentChoice.standard);
      for (final floor in [
        1,
        10,
        for (int i = 100; i <= maxFloor; i += 100) i,
      ]) {
        final recorder = PictureRecorder();
        final canvas = Canvas(recorder);
        final painter = EnemyPainter(
          floor: floor,
          rank: rankForFloor(floor),
          hitFlash: .8,
          palette: palette,
          time: 1,
        );
        painter.paint(canvas, const Size.square(96));
        expect(canvas.getSaveCount(), 1);
        recorder.endRecording().dispose();
      }
    }
  });
}
