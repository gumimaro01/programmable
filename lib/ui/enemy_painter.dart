import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../battle/balance.dart';
import 'theme.dart';

/// Every hundredth floor introduces the armour of the next sector.
int enemyStage(int floor) => floor.clamp(1, maxFloor) ~/ 100;

class EnemyPainter extends CustomPainter {
  EnemyPainter({
    required this.floor,
    required this.rank,
    required this.hitFlash,
    required this.palette,
    this.time = 0,
  });

  final int floor;
  final EnemyRank rank;
  final double hitFlash, time;
  final AppPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final stage = enemyStage(floor);
    final finalForm = floor == maxFloor;
    final boss = rank == EnemyRank.boss;
    final scale = switch (rank) {
      EnemyRank.normal => .78,
      EnemyRank.midBoss => .88,
      EnemyRank.boss => 1.0,
    };
    final unit =
        size.shortestSide / 200 * scale * (.84 + .16 * floor / maxFloor);
    final center = size.center(Offset.zero);
    canvas.save();
    canvas.translate(
      center.dx + unit * hitFlash * 7 * math.sin(hitFlash * 40),
      center.dy,
    );
    canvas.scale(unit);

    const shadow = Color(0xff100d22);
    const steel = Color(0xff443453);
    const bevel = Color(0xff9989ae);
    const gold = Color(0xffffce68);
    final energy = Color.lerp(
      palette.glow ? palette.enemy : const Color(0xffff4869),
      const Color(0xffff6af6),
      stage / 12,
    )!;
    final guard = rank == EnemyRank.midBoss;
    final variant = (floor ~/ 10 + floor) % 3;
    final edge = finalForm
        ? gold
        : guard
        ? const Color(0xff56e8ff)
        : energy;
    final bright = Color.lerp(edge, Colors.white, .65)!;
    final shell = Color.lerp(const Color(0xffbd214b), steel, stage / 10)!;
    final paint = Paint();
    Color flash(Color c) =>
        hitFlash == 0 ? c : Color.lerp(c, Colors.white, hitFlash * .72)!;

    // Coordinates are in a 200-unit square, with the reactor at the origin.
    final path = Path();
    void plate(Color color, List<double> points, [Color? rim]) {
      path
        ..reset()
        ..moveTo(points[0], points[1]);
      for (int i = 2; i < points.length; i += 2) {
        path.lineTo(points[i], points[i + 1]);
      }
      path.close();
      canvas.drawPath(
        path,
        paint
          ..style = PaintingStyle.fill
          ..color = flash(color),
      );
      if (rim != null) {
        canvas.drawPath(
          path,
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6
            ..strokeJoin = StrokeJoin.round
            ..color = flash(rim),
        );
      }
    }

    void mirrored(void Function() draw) {
      canvas.save();
      draw();
      canvas.scale(-1, 1);
      draw();
      canvas.restore();
    }

    if (stage >= 7) {
      canvas.save();
      canvas.rotate(time * .38);
      for (int i = 0; i < 12; i++) {
        canvas.rotate(math.pi / 6);
        canvas.drawArc(
          const Rect.fromLTRB(-83, -83, 83, 83),
          0,
          .37,
          false,
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = finalForm ? 4 : 2
            ..color = edge,
        );
        if (finalForm) plate(gold, const [0, -106, 5, -90, 0, -85, -5, -90]);
      }
      canvas.restore();
    }

    mirrored(() {
      if (boss) {
        // Stacked flight feathers and a separate central crown.
        for (var i = 0; i < 3; i++) {
          canvas.save();
          canvas.rotate(i * .38 + .035 * math.sin(time * 2 + i));
          plate(shadow, const [
            22,
            -21,
            60,
            -60,
            85,
            -86,
            84,
            -39,
            49,
            9,
          ], gold);
          plate(edge, const [43, -24, 78, -69, 72, -39, 56, -18]);
          plate(bright, const [52, -30, 78, -69, 62, -31]);
          canvas.restore();
        }
        plate(steel, const [3, -40, 36, -86, 28, -35], gold);
        plate(gold, const [0, 90, 21, 30, 0, 40]);
      } else if (guard) {
        // Pincers open and close around the two shoulder pivots.
        canvas.save();
        canvas.translate(50, -14);
        canvas.rotate(.11 * math.sin(time * 3 + variant));
        plate(shadow, const [
          -18,
          -7,
          18,
          -41,
          48,
          -13,
          55,
          46,
          12,
          93,
          30,
          37,
        ], edge);
        plate(steel, const [18, -34, 42, -12, 46, 35, 24, 63, 34, 26]);
        plate(bright, const [30, -19, 45, -10, 49, 31]);
        plate(edge, const [6, 1, 24, 15, 18, 48, -3, 24]);
        if (variant != 0) plate(edge, const [0, -23, 21, -72, 25, -33]);
        if (variant == 2) plate(bright, const [25, -20, 49, -55, 41, -8]);
        canvas.restore();
      } else if (variant == 1) {
        plate(steel, const [21, -11, 72, -39, 57, 5, 29, 18], edge);
        plate(bright, const [38, -10, 64, -28, 54, -8]);
      } else if (variant == 2) {
        plate(shadow, const [15, 10, 56, 20, 66, 65, 28, 37], edge);
        plate(edge, const [31, 20, 50, 27, 56, 49]);
      }
      // Split fins, outer claws and shoulder armour.
      if (stage >= 4 && !guard) {
        plate(shadow, const [31, -12, 94, -69, 81, -9, 52, 26], edge);
        plate(bevel, const [39, -10, 94, -69, 69, -22]);
        plate(shell, const [59, 0, 85, -38, 78, -11]);
        if (stage >= 6) {
          plate(steel, const [51, 5, 78, -6, 96, 36, 61, 71, 73, 35], edge);
          plate(edge, const [78, 7, 90, 33, 70, 55, 81, 32]);
        }
        if (stage >= 8) {
          plate(shadow, const [34, 24, 65, 39, 41, 90, 44, 59, 19, 41], bright);
          plate(edge, const [34, 32, 57, 42, 47, 65, 48, 47]);
        }
      }
      if (stage >= 1) {
        plate(shadow, const [33, -23, 59, -33, 69, 6, 44, 41, 31, 26], edge);
        plate(shell, const [44, -19, 58, -29, 62, -8, 42, 13]);
        plate(bright, const [46, 10, 63, -5, 61, 5, 46, 20]);
      }
      if (stage >= 3) {
        final horn = stage >= 9 ? 97.0 : 72.0;
        plate(steel, [9, -32, 32, -52, 53, -horn, 47, -30, 30, -14], edge);
        plate(bright, [18, -34, 35, -52, 53, -horn, 40, -46]);
      }
    });

    plate(shadow, const [
      0,
      -49,
      43,
      -28,
      46,
      10,
      27,
      38,
      0,
      53,
      -27,
      38,
      -46,
      10,
      -43,
      -28,
    ], edge);
    mirrored(() {
      plate(shell, const [0, -47, 42, -27, 39, -7, 0, -17]);
      plate(bright, const [0, -47, 42, -27, 16, -31]);
      plate(steel, const [0, 51, 0, 28, 40, 8, 26, 37]);
      plate(shell, const [0, 51, 26, 37, 39, 12, 21, 30]);
      if (stage >= 2 || boss) {
        plate(steel, const [0, -16, 46, -36, 36, -11, 0, 2], edge);
        plate(bright, const [0, -16, 46, -36, 33, -23]);
        plate(energy, const [4, 4, 35, -8, 27, 5, 9, 10]);
        plate(Colors.white, const [7, 5, 29, -3, 21, 4]);
      }
      if (stage >= 5) {
        plate(shadow, const [7, 27, 41, 10, 29, 47, 10, 66], edge);
        plate(bevel, const [16, 29, 38, 14, 16, 48]);
      }
      if (stage >= 9) {
        plate(edge, const [0, -42, 24, -87, 21, -48, 0, -24]);
        plate(shadow, const [0, -35, 18, -68, 15, -48]);
      }
    });

    if (guard) {
      plate(steel, const [-39, -28, 0, -62, 39, -28, 0, -19], edge);
      plate(edge, const [-22, -32, 0, -50, 22, -32, 0, -39]);
      if (stage >= 4) {
        mirrored(() {
          plate(steel, const [7, 31, 32, 19, 19, 76], bright);
          plate(edge, const [13, 38, 25, 27, 19, 56]);
        });
      }
    }
    if (boss || stage >= 5) {
      plate(shadow, const [0, -61, 16, -35, 0, -14, -16, -35], edge);
      plate(bright, const [0, -52, 8, -35, 0, -23, -8, -35]);
    }
    if (finalForm) {
      plate(gold, const [0, -105, 9, -73, 0, -56, -9, -73]);
      plate(Colors.white, const [0, -95, 4, -73, 0, -62, -4, -73]);
    }

    final core = Offset(0, stage < 2 && !boss ? 4 : 24);
    final radius = (stage < 2 && !boss ? 20.0 : 10.0) + (finalForm ? 5 : 0);
    final pulse = 1 + .09 * math.sin(time * 5);
    canvas.drawCircle(
      core,
      radius + 4,
      paint
        ..style = PaintingStyle.fill
        ..color = shadow,
    );
    canvas.drawCircle(core, radius * pulse, paint..color = flash(edge));
    canvas.drawCircle(core, radius * .66, paint..color = Colors.white);
    if (stage < 2 && !boss) {
      canvas.drawOval(
        Rect.fromCenter(center: core, width: 10, height: 24),
        paint..color = shadow,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(EnemyPainter old) =>
      old.floor != floor ||
      old.rank != rank ||
      old.time != time ||
      old.hitFlash != hitFlash ||
      old.palette != palette;
}
