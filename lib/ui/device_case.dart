import 'package:flutter/material.dart';

/// Front panel and open chassis share the same machined rails and fasteners.
class DeviceCase extends StatelessWidget {
  const DeviceCase({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 6),
    padding: const EdgeInsets.symmetric(horizontal: 9),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(14),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xff526374),
          Color(0xff253446),
          Color(0xff101822),
          Color(0xff42505e),
        ],
      ),
      border: Border.all(
        color: const Color(0xff0b131e),
        strokeAlign: BorderSide.strokeAlignInside,
        width: 0,
      ),
      boxShadow: const [
        BoxShadow(color: Colors.black38, offset: Offset(0, 2), blurRadius: 3),
      ],
    ),
    foregroundDecoration: BoxDecoration(
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: Colors.white30),
    ),
    child: CustomPaint(foregroundPainter: const _Studs(), child: child),
  );
}

class _Studs extends CustomPainter {
  const _Studs();
  @override
  void paint(Canvas c, Size s) {
    final p = Paint();
    for (final x in [-3.5, s.width + 3.5]) {
      for (final y in [13.0, s.height - 13]) {
        final a = Offset(x, y);
        c.drawCircle(a, 3, p..color = const Color(0xff080d17));
        c.drawCircle(a, 2.2, p..color = const Color(0xff95a5b5));
        c.drawLine(
          a - const Offset(1, 1),
          a + const Offset(1, 1),
          p
            ..color = Colors.black87
            ..strokeWidth = 1,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Studs old) => false;
}

class CircuitBoard extends CustomPainter {
  const CircuitBoard();
  @override
  void paint(Canvas c, Size s) {
    final rect = Offset.zero & s;
    final p = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xff16534e), Color(0xff072d32), Color(0xff0c4238)],
      ).createShader(rect);
    c.save();
    c.clipRRect(RRect.fromRectAndRadius(rect, const Radius.circular(7)));
    c.drawRect(rect, p);
    p
      ..shader = null
      ..strokeWidth = 1.2;
    for (int i = 0; i < s.height / 7; i++) {
      final y = 6.0 + i * 7;
      final x = s.width * (.47 + .015 * (i % 5));
      final end = Offset(x + 14, y + 14);
      c.drawPath(
        Path()
          ..moveTo(0, y)
          ..lineTo(x, y)
          ..lineTo(end.dx, end.dy)
          ..lineTo(s.width, end.dy),
        p
          ..color = const Color(0xff226355)
          ..style = PaintingStyle.stroke,
      );
      c.drawCircle(
        i.isEven ? Offset(x, y) : end,
        1.6,
        p
          ..style = PaintingStyle.fill
          ..color = const Color(0xffd4b777),
      );
    }
    for (int i = 0; i < 3; i++) {
      c.drawLine(
        Offset(s.width / 2 - 4 + i * 4, 0),
        Offset(s.width / 2 - 4 + i * 4, s.height),
        p..color = const Color(0xff5da99a),
      );
    }
    c.restore();
  }

  @override
  bool shouldRepaint(CircuitBoard old) => false;
}
