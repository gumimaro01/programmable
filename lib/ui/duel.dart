import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../battle/balance.dart';
import '../battle/blocks.dart';
import 'chip_card.dart';
import 'cyber_space.dart';
import 'enemy_painter.dart';
import 'theme.dart';

/// Transient effects use real time so fast-forward does not skip the hit.
class Duel extends StatelessWidget {
  const Duel({
    super.key,
    required this.floor,
    required this.rank,
    required this.time,
    required this.hit,
    required this.damage,
    required this.chip,
    required this.pulse,
    required this.counter,
  });
  final int floor, damage;
  final EnemyRank rank;
  final BlockType? chip;
  final double time, hit, pulse, counter;
  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final color = chip == null ? aqua : chipBodyColors[chip!.category]!;
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            key: const Key('duel'),
            painter: _Arena(
              context.pal,
              floor,
              rank,
              still ? 0 : time,
              still ? 0 : hit,
              still ? 0 : pulse,
              still ? 0 : counter,
              chip,
            ),
          ),
          const Positioned(
            top: 6,
            left: 10,
            child: Text(
              'PLAYER',
              style: TextStyle(fontSize: 10, letterSpacing: 2, color: aqua),
            ),
          ),
          Positioned(
            top: 6,
            right: 10,
            child: Text(
              'NODE ${floor.toString().padLeft(4, "0")}',
              style: const TextStyle(
                fontSize: 10,
                letterSpacing: 1,
                color: Color(0xffff899f),
              ),
            ),
          ),
          if (hit > 0)
            Align(
              alignment: Alignment(.68, still ? -.54 : -.4 - (1 - hit) * .39),
              child: Opacity(
                opacity: math.min(1, hit * 3),
                child: Text(
                  '−$damage',
                  key: const Key('hit-value'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    shadows: [Shadow(color: Colors.black, blurRadius: 5)],
                  ),
                ),
              ),
            ),
          if (chip != null && pulse > 0)
            Align(
              alignment: const Alignment(-.64, .7),
              child: Icon(
                chipGlyph(chip!),
                size: 21,
                color: Colors.white,
                shadows: [Shadow(color: color, blurRadius: 8)],
              ),
            ),
        ],
      ),
    );
  }
}

class _Arena extends CustomPainter {
  const _Arena(
    this.palette,
    this.floor,
    this.rank,
    this.time,
    this.hit,
    this.pulse,
    this.counter,
    this.chip,
  );
  final AppPalette palette;
  final int floor;
  final EnemyRank rank;
  final double time, hit, pulse, counter;
  final BlockType? chip;
  @override
  void paint(Canvas c, Size s) {
    if (s.isEmpty) return;
    final w = s.width, h = s.height, mid = h * .52;
    final bounds = Offset.zero & s;
    c.drawRect(
      bounds,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xff092c40), Color(0xff070d1f), Color(0xff301632)],
        ).createShader(bounds),
    );
    final pen = Paint()..style = PaintingStyle.stroke;
    for (int i = -12; i <= 12; i++) {
      c.drawLine(
        Offset(w / 2 + i * w / 22, h * .55),
        Offset(w / 2 + i * w / 6, h),
        pen
          ..color = const Color(0x3348beff)
          ..strokeWidth = 1,
      );
    }
    for (int i = 0; i < 9; i++) {
      final y = h * (.55 + .45 * math.pow((i + time * .85) % 9 / 9, 2));
      c.drawLine(Offset(0, y), Offset(w, y), pen);
    }
    for (int i = 0; i < 46; i++) {
      final v = Offset((i * 71 + time * (8 + i % 4 * 7)) % w, (i * 43.0) % h);
      c.drawLine(
        v,
        v.translate(2 + i % 6 * 1.0, 0),
        pen..color = Colors.white24,
      );
    }
    final r = math.min(w * .109, h * .22);
    final a = Offset(w * .2, mid + math.sin(time * 3) * r * .09);
    final b = Offset(w * .8, mid + math.cos(time * 2) * r * .09);
    void halo(Offset center, Color color, double angle) {
      c.drawCircle(
        center,
        r * 1.72,
        Paint()
          ..shader = RadialGradient(
            colors: [color.withValues(alpha: .42), color.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: center, radius: r * 1.72)),
      );
      for (int j = 0; j < 4; j++) {
        c.drawArc(
          Rect.fromCircle(center: center, radius: r * 1.25),
          angle + j * math.pi / 2,
          1.06,
          false,
          pen
            ..color = color.withValues(alpha: .55)
            ..strokeWidth = 1.4,
        );
      }
    }

    halo(a, aqua, time);
    halo(b, const Color(0xffff4777), -time);
    c.save();
    c.translate(a.dx - hit * r * .15, a.dy);
    c.scale(r / 40);
    void plate(List<Offset> pts, Color fill) {
      final path = Path()..addPolygon(pts, true);
      c.drawPath(path, Paint()..color = fill);
      c.drawPath(
        path,
        pen
          ..color = aqua
          ..strokeWidth = 1.5,
      );
    }

    for (final sign in [-1.0, 1.0]) {
      c.save();
      c.scale(1, sign);
      plate(const [
        Offset(-36, 37),
        Offset(-16, 5),
        Offset(24, 6),
        Offset(-8, 24),
      ], const Color(0xff136988));
      plate(const [
        Offset(-28, 5),
        Offset(-15, 19),
        Offset(39, 0),
        Offset(-9, 0),
      ], const Color(0xff102b50));
      c.drawLine(
        const Offset(-28, 11),
        Offset(-43 - pulse * 16, 11),
        pen
          ..color = sky
          ..strokeWidth = 3,
      );
      c.restore();
    }
    plate(const [
      Offset(-15, 0),
      Offset(0, -10),
      Offset(23, 0),
      Offset(0, 10),
    ], aqua);
    c.drawCircle(Offset.zero, 5, Paint()..color = Colors.white);
    c.restore();
    final side = r * 2.85;
    c.save();
    c.translate(b.dx - side / 2, b.dy - side / 2);
    EnemyPainter(
      floor: floor,
      rank: rank,
      hitFlash: hit,
      palette: palette,
    ).paint(c, Size.square(side));
    c.restore();
    if (pulse > 0) {
      final tint = chip?.isAction == true ? sky : aqua;
      c.drawCircle(
        a,
        r * (2 - pulse),
        pen
          ..color = tint.withValues(alpha: pulse)
          ..strokeWidth = 2,
      );
    }
    if (counter > 0) {
      final p = Offset.lerp(b, a, 1 - counter)!;
      final color = Color.lerp(Colors.white, const Color(0xffff4e80), counter)!;
      for (int i = 0; i < 3; i++) {
        final x = p.translate(i * 9, 0);
        c.drawPath(
          Path()
            ..moveTo(x.dx + 6, x.dy - r * .5)
            ..lineTo(x.dx, x.dy)
            ..lineTo(x.dx + 6, x.dy + r * .5),
          pen
            ..color = color
            ..strokeWidth = 2,
        );
      }
    }
    if (hit <= 0) return;
    final start = a.translate(r * .8, 0), end = b.translate(-r * .64, 0);
    final beam = chip?.category == BlockCategory.special ? aqua : sky;
    final path = Path()..moveTo(start.dx, start.dy);
    for (int i = 1; i <= 14; i++) {
      final v = Offset.lerp(start, end, i / 14)!;
      path.lineTo(
        v.dx,
        v.dy + (i == 14 ? 0 : math.sin(i * 24 + time * 58) * r * .13),
      );
    }
    for (final width in [11.0, 5.0, 1.8]) {
      c.drawPath(
        path,
        pen
          ..color = (width < 2 ? Colors.white : beam).withValues(
            alpha: hit * (width > 8 ? 0.29 : 1),
          )
          ..strokeWidth = width * hit,
      );
    }
    for (int j = 0; j < 16; j++) {
      final v = Offset.fromDirection(math.pi * j / 8, r * (1 + j % 4 * .23));
      c.drawLine(
        end + v * (1 - hit),
        end + v * (1 - hit * .55),
        pen
          ..strokeWidth = 1.6
          ..color = Colors.amberAccent.withValues(alpha: hit),
      );
    }
    c.drawCircle(end, r * hit * .23, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_Arena old) =>
      old.time != time ||
      old.floor != floor ||
      old.hit != hit ||
      old.pulse != pulse ||
      old.counter != counter ||
      old.palette != palette;
}

class FloorFlash extends StatelessWidget {
  const FloorFlash(this.floor, this.life, {super.key});
  final int floor;
  final double life;
  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final t = 1 - life;
    final slide = still
        ? 0.0
        : t < .16
        ? (t / .16 - 1) * .35
        : t > .72
        ? (t - .72) * .9
        : 0.0;
    return IgnorePointer(
      child: Center(
        child: FractionalTranslation(
          translation: Offset(slide, 0),
          child: Opacity(
            opacity: still ? 1 : math.min(1, life * 4),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 5),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.transparent,
                    Color(0xf2051227),
                    Color(0xff042741),
                    Color(0xf2051227),
                    Colors.transparent,
                  ],
                ),
                border: Border.symmetric(horizontal: BorderSide(color: aqua)),
              ),
              child: Text(
                '${floor}F',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 50,
                  fontStyle: FontStyle.italic,
                  fontWeight: FontWeight.w900,
                  height: 1.2,
                  color: Colors.white,
                  shadows: [Shadow(color: aqua, blurRadius: 16)],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
