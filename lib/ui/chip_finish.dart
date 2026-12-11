import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../battle/blocks.dart';

int sparkleTier(Rarity rarity) => math.max(0, rarity.index - Rarity.r.index);

/// The foil only repaints during a pass. Rest between passes and stop
/// entirely when another screen is covering the collection.
class ChipFinish extends StatefulWidget {
  const ChipFinish({
    super.key,
    required this.rarity,
    required this.color,
    required this.seed,
    required this.child,
  });
  final Rarity rarity;
  final Color color;
  final int seed;
  final Widget child;
  @override
  State<ChipFinish> createState() => _ChipFinishState();
}

class _ChipFinishState extends State<ChipFinish>
    with SingleTickerProviderStateMixin {
  late final _pass = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1750),
  )..addStatusListener(_rest);
  Timer? _timer;
  bool _active = false;
  void _rest(AnimationStatus s) {
    if (s != AnimationStatus.completed || !_active) return;
    _timer = Timer(
      Duration(milliseconds: 3100 - 500 * sparkleTier(widget.rarity)),
      () => _pass.forward(from: 0),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final active =
        TickerMode.of(context) && !MediaQuery.disableAnimationsOf(context);
    if (active == _active) return;
    _active = active;
    _timer?.cancel();
    if (active) {
      _pass.forward(from: 0);
    } else {
      _pass.stop();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pass.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      foregroundPainter: _Foil(
        _pass,
        widget.color,
        sparkleTier(widget.rarity),
        widget.seed,
      ),
      child: widget.child,
    ),
  );
}

class _Foil extends CustomPainter {
  _Foil(this.pass, this.color, this.tier, this.seed) : super(repaint: pass);
  final Animation<double> pass;
  final Color color;
  final int tier, seed;
  @override
  void paint(Canvas c, Size s) {
    final t = pass.value;
    final rect = Offset.zero & s;
    final rim = RRect.fromRectAndRadius(
      rect.deflate(1.6),
      const Radius.circular(7),
    );
    if (tier >= 3) {
      final colors = tier == 4
          ? const [
              Color(0xFFFF8CDD),
              Color(0xFFAC98FF),
              Color(0xFF73EBFF),
              Color(0xFFAEFFBD),
              Color(0xFFFFE589),
              Color(0xFFFF8CDD),
            ]
          : [color, Colors.white, color, Colors.white, color];
      c.drawRRect(
        rim,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..shader = SweepGradient(
            colors: colors,
            transform: GradientRotation(t * 2 * math.pi),
          ).createShader(rect),
      );
    }
    if (tier >= 2 && t > 0 && t < 1) {
      c.save();
      c.clipRRect(rim);
      final x = (2 * t - .5) * s.width;
      c.translate(x, 0);
      c.skew(-.22, 0);
      final band = Rect.fromLTWH(-s.width * .2, 0, s.width * .4, s.height);
      c.drawRect(
        band,
        Paint()
          ..shader = LinearGradient(
            colors: [
              Colors.transparent,
              Colors.white.withValues(alpha: .045 * tier),
              Colors.transparent,
            ],
          ).createShader(band),
      );
      c.restore();
    }
    final p = Paint();
    for (int i = 0; i < 3 * tier; i++) {
      final f = (t + i * .382 + seed * .11) % 1;
      final pulse = math.pow(math.sin(math.pi * f), 6).toDouble();
      final r = (.9 + pulse * (3 + tier)) * math.min(1.0, s.width / 90);
      final side = (i + seed) % 4;
      final u = .09 + .82 * ((i * .618 + seed * .17) % 1);
      final a =
          s.width *
          (side == 0
              ? 0.065
              : side == 1
              ? 0.935
              : u);
      final b =
          s.height *
          (side == 2
              ? 0.05
              : side == 3
              ? 0.77
              : .12 + u * .56);
      c.drawCircle(
        Offset(a, b),
        r * 1.45,
        p..color = color.withValues(alpha: pulse * .34),
      );
      c.drawPath(
        Path()
          ..moveTo(a, b - r * 1.3)
          ..quadraticBezierTo(a + r * .1, b - r * .1, a + r, b)
          ..quadraticBezierTo(a + r * .1, b + r * .1, a, b + r * 1.3)
          ..quadraticBezierTo(a - r * .1, b + r * .1, a - r, b)
          ..quadraticBezierTo(a - r * .1, b - r * .1, a, b - r * 1.3),
        p..color = Color.lerp(color, Colors.white, .45 + .55 * pulse)!,
      );
    }
  }

  @override
  bool shouldRepaint(_Foil old) =>
      old.color != color ||
      old.tier != tier ||
      old.seed != seed ||
      old.pass != pass;
}
