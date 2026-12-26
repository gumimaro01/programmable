import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/parts.dart';

/// A picture of a hardware part, so CPU, RAM, SSD and 電源 can be told
/// apart at a glance: a CPU with pins on every side, a RAM stick with
/// memory chips and gold contacts, an M.2-style SSD, a power supply box with
/// a fan and a lightning bolt, and a GPU card with up to three fans.
class PartIcon extends StatelessWidget {
  const PartIcon(this.kind, {super.key, this.size = 40, this.spec});
  final PartKind kind;
  final double size;
  final PartSpec? spec;

  @override
  Widget build(BuildContext context) => SizedBox(
    key: Key('part-icon-${kind.name}'),
    width: size,
    height: size,
    child: spec == null || kind == PartKind.gpu
        ? CustomPaint(painter: PartPainter(kind, spec?.generation ?? 1))
        : Center(child: _PartSprite(spec!, size)),
  );
}

// Rows have different silhouettes. Clip to the actual artwork bounds so
// adjacent components never show behind the narrow memory and SSD cards.
class _PartSprite extends StatelessWidget {
  const _PartSprite(this.spec, this.size);
  final PartSpec spec;
  final double size;
  @override
  Widget build(BuildContext context) {
    final (top, height) = switch (spec.kind) {
      PartKind.cpu => (13, 106),
      PartKind.ram => (124, 84),
      PartKind.ssd => (222, 88),
      PartKind.psu => (322, 110),
      PartKind.gpu => throw StateError('GPUs are drawn by PartPainter'),
    };
    final scale = size / 110;
    final picture = SizedBox(
      width: size,
      height: height * scale,
      child: Stack(
        children: [
          Positioned(
            top: -top * scale,
            left: -spec.grade * size,
            width: size * 4,
            height: size * 4,
            child: Image.asset(
              'assets/shop/parts.webp',
              filterQuality: FilterQuality.medium,
              excludeFromSemantics: true,
            ),
          ),
        ],
      ),
    );
    if (!spec.expansion) return picture;
    // The models of the new stock are the top-tier art in other colours.
    return ColorFiltered(
      colorFilter: ColorFilter.matrix(_hueTurn((spec.generation - 10) * 1.05)),
      child: picture,
    );
  }

  /// A colour matrix that turns every hue by [angle] radians.
  static List<double> _hueTurn(double angle) {
    final c = math.cos(angle), s = math.sin(angle);
    const r = .213, g = .715, b = .072;
    return [
      r + c * (1 - r) - s * r,
      g - c * g - s * g,
      b - c * b + s * (1 - b),
      0,
      0, //
      r - c * r + s * .143,
      g + c * (1 - g) + s * .14,
      b - c * b - s * .283,
      0,
      0,
      r - c * r - s * (1 - r), g - c * g + s * g, b + c * (1 - b) + s * b, 0, 0,
      0, 0, 0, 1, 0,
    ];
  }
}

class PartPainter extends CustomPainter {
  const PartPainter(this.kind, [this.generation = 1]);
  final PartKind kind;

  /// Model number of a GPU: later ones have more fans and another colour.
  final int generation;

  static const Color _gold = Color(0xFFD9B45A);
  static const Color _pcb = Color(0xFF1F7A4D);
  static const Color _pcbDark = Color(0xFF145236);
  static const Color _chip = Color(0xFF1B1F24);
  static const Color _metal = Color(0xFFC7CED6);
  static const Color _metalDark = Color(0xFF7D8894);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    canvas.save();
    canvas.translate((size.width - s) / 2, (size.height - s) / 2);
    switch (kind) {
      case PartKind.cpu:
        _cpu(canvas, s);
      case PartKind.ram:
        _ram(canvas, s);
      case PartKind.ssd:
        _ssd(canvas, s);
      case PartKind.psu:
        _psu(canvas, s);
      case PartKind.gpu:
        _gpu(canvas, s);
    }
    canvas.restore();
  }

  static RRect _rr(double l, double t, double r, double b, double rad) =>
      RRect.fromLTRBR(l, t, r, b, Radius.circular(rad));

  void _cpu(Canvas c, double s) {
    final pin = Paint()
      ..color = _gold
      ..strokeWidth = s * 0.045
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 5; i++) {
      final d = s * (0.26 + i * 0.12);
      c
        ..drawLine(Offset(d, s * 0.04), Offset(d, s * 0.16), pin)
        ..drawLine(Offset(d, s * 0.84), Offset(d, s * 0.96), pin)
        ..drawLine(Offset(s * 0.04, d), Offset(s * 0.16, d), pin)
        ..drawLine(Offset(s * 0.84, d), Offset(s * 0.96, d), pin);
    }
    c.drawRRect(
      _rr(s * 0.14, s * 0.14, s * 0.86, s * 0.86, s * 0.06),
      Paint()..color = _pcb,
    );
    // Heat spreader with a sheen.
    c.drawRRect(
      _rr(s * 0.25, s * 0.25, s * 0.75, s * 0.75, s * 0.05),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFEFF3F6), _metal, _metalDark],
        ).createShader(Rect.fromLTWH(0, 0, s, s)),
    );
    final tp = TextPainter(
      text: TextSpan(
        text: 'CPU',
        style: TextStyle(
          fontSize: s * 0.17,
          fontWeight: FontWeight.w900,
          color: const Color(0xFF39434E),
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, Offset((s - tp.width) / 2, (s - tp.height) / 2));
  }

  void _ram(Canvas c, double s) {
    // A stick seen from the front.
    final body = _rr(s * 0.04, s * 0.26, s * 0.96, s * 0.74, s * 0.04);
    c.drawRRect(body, Paint()..color = _pcb);
    // Memory chips.
    for (var i = 0; i < 4; i++) {
      c.drawRRect(
        _rr(
          s * (0.1 + i * 0.215),
          s * 0.33,
          s * (0.1 + i * 0.215 + 0.17),
          s * 0.55,
          s * 0.015,
        ),
        Paint()..color = _chip,
      );
    }
    final contact = Paint()..color = _gold;
    for (var i = 0; i < 14; i++) {
      final x = s * (0.08 + i * 0.062);
      if (i == 9) continue; // key notch
      c.drawRect(Rect.fromLTWH(x, s * 0.62, s * 0.038, s * 0.1), contact);
    }
    c.drawRRect(
      body,
      Paint()
        ..color = _pcbDark
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.025,
    );
  }

  void _ssd(Canvas c, double s) {
    // An M.2 drive: a long board, a controller and flash chips, a sticker.
    final body = _rr(s * 0.04, s * 0.3, s * 0.96, s * 0.7, s * 0.04);
    c.drawRRect(body, Paint()..color = const Color(0xFF243B55));
    // Gold edge on the left, screw half-circle on the right.
    for (var i = 0; i < 4; i++) {
      c.drawRect(
        Rect.fromLTWH(s * 0.06, s * (0.35 + i * 0.08), s * 0.07, s * 0.05),
        Paint()..color = _gold,
      );
    }
    c.drawCircle(
      Offset(s * 0.96, s * 0.5),
      s * 0.06,
      Paint()..color = const Color(0xFF0B1016),
    );
    c.drawRRect(
      _rr(s * 0.18, s * 0.36, s * 0.38, s * 0.64, s * 0.02),
      Paint()..color = _chip,
    );
    c.drawRRect(
      _rr(s * 0.42, s * 0.36, s * 0.86, s * 0.64, s * 0.02),
      Paint()..color = const Color(0xFFE9EEF3),
    );
    final tp = TextPainter(
      text: TextSpan(
        text: 'SSD',
        style: TextStyle(
          fontSize: s * 0.15,
          fontWeight: FontWeight.w900,
          color: const Color(0xFF243B55),
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, Offset(s * 0.64 - tp.width / 2, s * 0.5 - tp.height / 2));
  }

  void _psu(Canvas c, double s) {
    final box = _rr(s * 0.06, s * 0.16, s * 0.94, s * 0.84, s * 0.06);
    c.drawRRect(
      box,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF4A5563), Color(0xFF2A313A)],
        ).createShader(Rect.fromLTWH(0, 0, s, s)),
    );
    // Fan grill.
    final center = Offset(s * 0.4, s * 0.5);
    final r = s * 0.25;
    c.drawCircle(center, r, Paint()..color = const Color(0xFF15191E));
    final blade = Paint()
      ..color = _metal
      ..strokeWidth = s * 0.03
      ..style = PaintingStyle.stroke;
    c
      ..drawCircle(center, r * 0.92, blade)
      ..drawCircle(center, r * 0.55, blade)
      ..drawLine(center.translate(-r, 0), center.translate(r, 0), blade)
      ..drawLine(center.translate(0, -r), center.translate(0, r), blade);
    // Lightning bolt.
    final bolt = Path()
      ..moveTo(s * 0.8, s * 0.24)
      ..lineTo(s * 0.68, s * 0.52)
      ..lineTo(s * 0.77, s * 0.52)
      ..lineTo(s * 0.7, s * 0.78)
      ..lineTo(s * 0.88, s * 0.44)
      ..lineTo(s * 0.79, s * 0.44)
      ..close();
    c.drawPath(bolt, Paint()..color = const Color(0xFFFFC928));
  }

  void _gpu(Canvas c, double s) {
    final glow = const [
      Color(0xFF4AECC6),
      Color(0xFF5CB8FF),
      Color(0xFFC491FF),
      Color(0xFFFF6FA8),
      Color(0xFFFFC94A),
    ][(generation - 1).clamp(0, 4)];
    final fans = generation < 3 ? generation : 3;
    // Bracket, slot contacts and the shroud with a lit edge.
    c.drawRRect(
      _rr(s * .02, s * .2, s * .08, s * .84, s * .015),
      Paint()..color = _metal,
    );
    for (var i = 0; i < 9; i++) {
      c.drawRect(
        Rect.fromLTWH(s * (.2 + i * .055), s * .72, s * .035, s * .09),
        Paint()..color = _gold,
      );
    }
    final body = _rr(s * .08, s * .26, s * .98, s * .74, s * .06);
    c.drawRRect(
      body.inflate(s * .02),
      Paint()
        ..color = glow.withValues(alpha: .55)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .04),
    );
    c.drawRRect(
      body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF55606E), Color(0xFF1D232B)],
        ).createShader(Rect.fromLTWH(0, 0, s, s)),
    );
    final edge = Paint()
      ..color = glow
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * .025;
    c.drawRRect(body, edge);
    final r = s * (fans == 3 ? .135 : .17);
    for (var i = 0; i < fans; i++) {
      final center = Offset(s * (.08 + .9 * (i + .5) / fans), s * .5);
      c.drawCircle(center, r, Paint()..color = const Color(0xFF0D1117));
      c.drawCircle(center, r, edge);
      for (var blade = 0; blade < 7; blade++) {
        final a = blade * math.pi * 2 / 7;
        c.drawLine(
          center + Offset.fromDirection(a, r * .28),
          center + Offset.fromDirection(a + .5, r * .82),
          Paint()
            ..color = _metalDark
            ..strokeWidth = s * .03
            ..strokeCap = StrokeCap.round,
        );
      }
      c.drawCircle(center, r * .28, Paint()..color = glow);
    }
  }

  @override
  bool shouldRepaint(PartPainter oldDelegate) =>
      oldDelegate.kind != kind || oldDelegate.generation != generation;
}
