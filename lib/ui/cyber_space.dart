import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../battle/balance.dart';
import 'theme.dart';
import '../l10n/l10n.dart';

const aqua = Color(0xff54ffdf);
const sky = Color(0xff42adff);

/// The look of each side of cyberspace. 裏 is mirrored: its blue shafts turn
/// to embers. 無限 glows violet. The dark stays dark on both.
class TowerTint extends StatelessWidget {
  const TowerTint(this.tower, {super.key, required this.child});
  final Tower tower;
  final Widget child;

  /// Blue and red trade places.
  static const _reverse = ColorFilter.matrix([
    0, 0, 1, 0, 0, //
    0, 1, 0, 0, 0, //
    1, 0, 0, 0, 0, //
    0, 0, 0, 1, 0, //
  ]);

  /// Blue turns violet and red turns green. White stays white.
  static const _endless = ColorFilter.matrix([
    .25, 0, .75, 0, 0, //
    .7, .3, 0, 0, 0, //
    0, 0, 1, 0, 0, //
    0, 0, 0, 1, 0, //
  ]);

  @override
  Widget build(BuildContext context) => switch (tower) {
    Tower.front => child,
    Tower.reverse => ColorFiltered(colorFilter: _reverse, child: child),
    Tower.endless => ColorFiltered(colorFilter: _endless, child: child),
  };
}

/// A flight down a shaft of nested gates. Project each point using its depth.
class DiveGate extends StatelessWidget {
  const DiveGate({
    super.key,
    required this.floor,
    required this.best,
    required this.height,
    this.tower = Tower.front,
  });
  final Tower tower;
  final int floor, best;
  final double height;
  @override
  Widget build(BuildContext context) => TowerTint(
    tower,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: TweenAnimationBuilder<double>(
        key: ValueKey((tower, floor)),
        duration: Duration(
          milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 920,
        ),
        tween: Tween(begin: 0, end: 1),
        curve: Curves.easeOutCubic,
        builder: (_, t, child) =>
            CustomPaint(painter: _Tunnel(t), child: child),
        child: SizedBox(
          height: height,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                top: 12,
                child: Text(
                  tower.lastFloor == null
                      ? 'D I V E    /    ∞'
                      : 'D I V E    /    1 0 0 0',
                  style: TextStyle(
                    color: aqua,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 2,
                  ),
                ),
              ),
              // 無限 has no longest label, so it shrinks to fit the ring.
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: height * .38),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    floorLabel(floor, tower),
                    style: TextStyle(
                      color: Colors.white,
                      fontSize:
                          height *
                          (floor >= 100 ? .14 : .19) *
                          (tower == Tower.front ? 1 : .72),
                      fontWeight: FontWeight.w900,
                      letterSpacing: -1,
                      shadows: const [Shadow(color: sky, blurRadius: 20)],
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 12,
                child: Text(
                  [
                    '${tr('最高到達', 'Deepest')} ${floorLabel(best, tower)}',
                    if (tower.lastFloor case final last?)
                      floorLabel(last, tower),
                  ].join(' / '),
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

/// How long the dive into cyberspace takes before the battle shows.
const diveDuration = Duration(milliseconds: 1250);

/// The screen into battle: the device connects, drops down a shaft of
/// gates into cyberspace and breaks through in a flash onto [floor].
/// The battle's clock waits until this has finished.
Route<void> diveRoute(
  BuildContext context, {
  required int floor,
  Tower tower = Tower.front,
  required WidgetBuilder builder,
}) {
  final still = MediaQuery.disableAnimationsOf(context);
  return PageRouteBuilder<void>(
    transitionDuration: still ? Duration.zero : diveDuration,
    reverseTransitionDuration: const Duration(milliseconds: 250),
    pageBuilder: (context, _, _) => builder(context),
    transitionsBuilder: (_, a, _, child) => AnimatedBuilder(
      animation: a,
      child: child,
      builder: (_, child) {
        final t = a.value;
        if (a.status == AnimationStatus.reverse) {
          return Opacity(opacity: t, child: child);
        }
        if (t >= 1) return child!;
        return Stack(
          fit: StackFit.expand,
          children: [
            Opacity(opacity: t < _breakThrough ? 0 : 1, child: child),
            IgnorePointer(
              child: TowerTint(
                tower,
                child: CustomPaint(
                  painter: _DiveWarp(t),
                  child: _DiveLabel(t: t, floor: floor, tower: tower),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

/// Where in the dive (0..1) the shaft ends and the flash reveals the battle.
const _breakThrough = .8;

double _span(double t, double from, double to) =>
    ((t - from) / (to - from)).clamp(0.0, 1.0);

class _DiveLabel extends StatelessWidget {
  const _DiveLabel({required this.t, required this.floor, required this.tower});
  final Tower tower;
  final double t;
  final int floor;
  @override
  Widget build(BuildContext context) {
    final show = _span(t, .08, .2) * (1 - _span(t, .68, _breakThrough));
    if (show == 0) return const SizedBox.expand();
    // The status line types itself out.
    const line = 'CONNECTING  >>>  CYBER SPACE';
    final typed = line.substring(0, (line.length * _span(t, .1, .5)).round());
    return Opacity(
      opacity: show,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'D I V E',
              style: TextStyle(
                color: Colors.white,
                fontSize: 40 + 14 * _span(t, .2, .78),
                fontWeight: FontWeight.w900,
                letterSpacing: 6,
                decoration: TextDecoration.none,
                fontFamily: appFont,
                shadows: const [
                  Shadow(color: sky, blurRadius: 18),
                  Shadow(color: aqua, blurRadius: 4),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              typed,
              style: const TextStyle(
                color: aqua,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.5,
                decoration: TextDecoration.none,
                fontFamily: appFont,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'TARGET  ${floorLabel(floor, tower)}',
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 2,
                decoration: TextDecoration.none,
                fontFamily: appFont,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The dive itself, drawn over the whole screen. [t] runs 0..1:
/// a scan line wipes the screen into the dark, gates and data streaks rush
/// past faster and faster, and a cyan-white flash breaks through.
class _DiveWarp extends CustomPainter {
  const _DiveWarp(this.t);
  final double t;

  @override
  void paint(Canvas c, Size s) {
    final rect = Offset.zero & s;
    final dark = _span(t, 0, .14) * (1 - _span(t, _breakThrough, 1));
    // The scan line comes down and leaves the dark behind it.
    final scan = _span(t, 0, .14);
    final scanY = s.height * scan;
    if (dark > 0) {
      c.save();
      if (t < .14) c.clipRect(Rect.fromLTWH(0, 0, s.width, scanY));
      c.drawRect(
        rect,
        Paint()
          ..color = const Color(0xff020916)
              .withValues(alpha: t < .14 ? 1 : dark),
      );
      c.restore();
    }
    if (t < .16) {
      c.drawRect(
        Rect.fromLTWH(0, scanY - 2, s.width, 4),
        Paint()
          ..color = aqua
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
      c.drawRect(
        Rect.fromLTWH(0, scanY - 1, s.width, 2),
        Paint()..color = Colors.white,
      );
    }
    if (t < _breakThrough) _shaft(c, s);
    // Fine scan lines over everything, like a display.
    if (dark > .3) {
      final lines = Paint()..color = Colors.black.withValues(alpha: .18 * dark);
      for (double y = 0; y < s.height; y += 4) {
        c.drawRect(Rect.fromLTWH(0, y, s.width, 1.5), lines);
      }
    }
    _glitch(c, s);
    // Break through: a flash that fades to show the battle.
    final flash =
        _span(t, .7, _breakThrough) * (1 - _span(t, _breakThrough, 1));
    if (flash > 0) {
      c.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Colors.white.withValues(alpha: flash),
              aqua.withValues(alpha: flash * .85),
              sky.withValues(alpha: flash * .6),
            ],
            stops: const [.0, .45, 1],
          ).createShader(rect),
      );
    }
  }

  /// Gates and data streaks rushing out of the centre.
  void _shaft(Canvas c, Size s) {
    final enter = _span(t, .08, .22);
    if (enter == 0) return;
    // Falling ever faster: the distance covered grows with the square.
    final run = _span(t, .1, _breakThrough);
    final travel = run * run * 9;
    final speed = .4 + run * 2.2;
    c.save();
    c.translate(s.width / 2, s.height / 2);
    final unit = s.longestSide * .62;
    // A slow roll as the device falls.
    c.rotate(run * .6);
    final line = Paint()..style = PaintingStyle.stroke;
    for (int i = 0; i < 9; i++) {
      final z = (i + 1 - travel % 1) / 9;
      final r = .09 / (z + .02);
      if (r > 3) continue;
      final color = Color.lerp(aqua, sky, i / 9)!;
      final alpha = enter * (1 - z) * .9;
      final gate = Path()
        ..addPolygon([
          for (int j = 0; j < 8; j++)
            Offset.fromDirection(j * math.pi / 4 + math.pi / 8, r * unit),
        ], true);
      c.drawPath(
        gate,
        line
          ..color = color.withValues(alpha: alpha)
          ..strokeWidth = 1 + 2.5 * (1 - z),
      );
    }
    // Data streaks: their trails stretch as the fall speeds up.
    final random = math.Random(7);
    for (int i = 0; i < 160; i++) {
      final a = random.nextDouble() * math.pi * 2;
      final r0 = random.nextDouble();
      final r = (r0 + travel * (.25 + random.nextDouble() * .3)) % 1;
      final near = r * r * 1.4 + .03;
      final tail = near * (1 - .12 * speed).clamp(.35, 1);
      final color =
          (i % 3 == 0
                  ? Colors.white
                  : i.isEven
                  ? aqua
                  : sky)
              .withValues(alpha: enter * (.25 + .75 * r));
      c.drawLine(
        Offset.fromDirection(a, tail * unit),
        Offset.fromDirection(a, near * unit),
        line
          ..color = color
          ..strokeWidth = i % 9 == 0 ? 2.2 : .9,
      );
      // Bits of data: little squares riding some of the streaks.
      if (i % 5 == 0) {
        c.drawRect(
          Rect.fromCircle(
            center: Offset.fromDirection(a, near * unit),
            radius: 1.5 + 2 * r,
          ),
          Paint()..color = color,
        );
      }
    }
    // The core ahead glows brighter as it gets close.
    c.drawCircle(
      Offset.zero,
      unit * (.04 + .1 * run),
      Paint()
        ..color = aqua.withValues(alpha: enter * (.35 + .5 * run))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
    );
    c.restore();
  }

  /// Short bands of the picture slip sideways for a moment, twice.
  void _glitch(Canvas c, Size s) {
    final hit = math.max(1 - (t - .16).abs() / .035, 1 - (t - .55).abs() / .03);
    if (hit <= 0) return;
    final random = math.Random((t * 40).floor());
    for (int i = 0; i < 6; i++) {
      final y = random.nextDouble() * s.height;
      final h = 3 + random.nextDouble() * 18;
      final dx = (random.nextDouble() - .5) * s.width * .3 * hit;
      c.drawRect(
        Rect.fromLTWH(dx, y, s.width, h),
        Paint()
          ..color = (i.isEven ? aqua : const Color(0xffff3df2)).withValues(
            alpha: .35 * hit,
          ),
      );
    }
  }

  @override
  bool shouldRepaint(_DiveWarp old) => old.t != t;
}
