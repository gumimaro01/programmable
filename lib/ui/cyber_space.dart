import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../battle/balance.dart';

const aqua = Color(0xff54ffdf);
const sky = Color(0xff42adff);

/// A flight down a shaft of nested gates. Project each point using its depth.
class DiveGate extends StatelessWidget {
  const DiveGate({
    super.key,
    required this.floor,
    required this.best,
    required this.height,
  });
  final int floor, best;
  final double height;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(16),
    child: TweenAnimationBuilder<double>(
      key: ValueKey(floor),
      duration: Duration(
        milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 920,
      ),
      tween: Tween(begin: 0, end: 1),
      curve: Curves.easeOutCubic,
      builder: (_, t, child) => CustomPaint(painter: _Tunnel(t), child: child),
      child: SizedBox(
        height: height,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned(
              top: 12,
              child: Text(
                'D I V E    /    1 0 0 0',
                style: TextStyle(
                  color: aqua,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2,
                ),
              ),
            ),
            Text(
              floorLabel(floor),
              style: TextStyle(
                color: Colors.white,
                fontSize: height * (floor >= 100 ? .14 : .19),
                fontWeight: FontWeight.w900,
                letterSpacing: -1,
                shadows: const [Shadow(color: sky, blurRadius: 20)],
              ),
            ),
            Positioned(
              bottom: 12,
              child: Text(
                '最高到達 ${floorLabel(best)} / ${floorLabel(maxFloor)}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  shadows: [Shadow(color: Colors.black, blurRadius: 5)],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Tunnel extends CustomPainter {
  const _Tunnel(this.phase);
  final double phase;
  @override
  void paint(Canvas c, Size s) {
    final rect = Offset.zero & s;
    c.drawRect(
      rect,
      Paint()
        ..shader = const RadialGradient(
          radius: .78,
          colors: [
            Color(0xff020916),
            Color(0xff053852),
            Color(0xff071833),
            Color(0xff020918),
          ],
          stops: [.16, .38, .59, 1],
        ).createShader(rect),
    );
    c.translate(s.width / 2, s.height / 2);
    final unit = s.shortestSide;
    Offset point(double a, double r) =>
        Offset.fromDirection(a + math.pi / 8, r * unit);
    final line = Paint()..style = PaintingStyle.stroke;
    for (int i = 0; i < 10; i++) {
      final z = (i + 1 - phase) / 10;
      final r = .19 / (z + .11);
      final color = Color.lerp(sky, aqua, i / 10)!;
      final gate = Path()
        ..addPolygon([
          for (int j = 0; j < 8; j++) point(j * math.pi / 4, r),
        ], true);
      c.drawPath(
        gate,
        line
          ..color = color.withValues(alpha: .12 + .36 * z)
          ..strokeWidth = 1,
      );
      for (int j = 0; j < 8; j++) {
        final a = point(j * math.pi / 4, r),
            b = point((j + 1) * math.pi / 4, r);
        c.drawLine(
          a,
          Offset.lerp(a, b, .14)!,
          line
            ..strokeWidth = i % 3 == 0 ? 3 : 1.4
            ..color = color,
        );
        if (i % 2 == 0) {
          c.drawLine(
            Offset.lerp(a, b, .35)!,
            Offset.lerp(a, b, .65)!,
            line
              ..strokeWidth = 2
              ..color = Colors.white60,
          );
        }
      }
    }
    final random = math.Random(42);
    for (int i = 0; i < 230; i++) {
      final a = random.nextDouble() * math.pi * 2;
      final r = .19 + random.nextDouble() * .85 + phase * .08;
      final color = (i % 3 == 0 ? aqua : sky).withValues(
        alpha: random.nextDouble() * .7 + .18,
      );
      final v = point(a, r);
      c.drawLine(
        v,
        point(a, r + r * r * random.nextDouble() * .6),
        line
          ..color = color
          ..strokeWidth = i % 11 == 0 ? 2 : .65,
      );
      if (i % 4 == 0) c.drawCircle(v, 1.25, Paint()..color = color);
    }
    final ring = Rect.fromCircle(center: Offset.zero, radius: unit * .178);
    c.drawCircle(
      Offset.zero,
      unit * .175,
      Paint()..color = const Color(0xff031022),
    );
    for (int i = 0; i < 64; i++) {
      c.drawArc(
        ring,
        i * math.pi / 32 - phase,
        .06,
        false,
        line
          ..color = i % 4 == 0 ? aqua : Colors.white38
          ..strokeWidth = i % 4 == 0 ? 4 : 1,
      );
    }
    for (final sign in [-1, 1]) {
      final x = sign * s.width * .44;
      for (int i = 0; i < 17; i++) {
        final y = (i - 8) * 5.0;
        c.drawLine(
          Offset(x, y),
          Offset(x - sign * (i % 4 == 0 ? 10 : 4), y),
          line
            ..color = Colors.white60
            ..strokeWidth = 1,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Tunnel old) => old.phase != phase;
}
