import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../audio/sounds.dart' show bossBlasts;

/// The finale after the B1000 boss is destroyed, in seconds from the
/// killing blow: the boss fades out slowly while it blows up, the ship
/// flies up to the control core (中枢の制御核) the boss left behind,
/// draws it in, and the screen whites out into the ending.
const double finaleFadeSeconds = 4.2;
const double finaleMoveSeconds = 2.2;
const double finaleRecoverSeconds = 2.6;
const double finaleWhiteSeconds = 1.6;

/// A moment of plain white before the ending comes in.
const double finaleWhiteHoldSeconds = .4;

const double finaleMoveStart = finaleFadeSeconds;
const double finaleRecoverStart = finaleMoveStart + finaleMoveSeconds;
const double finaleWhiteStart = finaleRecoverStart + finaleRecoverSeconds;

/// The whole finale; the ending (or the result) comes after it.
const double finaleSeconds =
    finaleWhiteStart + finaleWhiteSeconds + finaleWhiteHoldSeconds;

/// The B1000 boss's blasts while it fades: the usual boss chain, timed to
/// [Sfx.bossDown], then two late ones as the last of it goes.
const List<double> finaleBlasts = [...bossBlasts, 2.3, 3.2];

/// How far a stage of the finale has got at [t]: 0 before [start], 1 once
/// [length] seconds have passed.
double finaleStage(double t, double start, double length) =>
    ((t - start) / length).clamp(0.0, 1.0);

/// The boss fading out: 0 just destroyed, 1 gone.
double finaleFade(double t) => finaleStage(t, 0, finaleFadeSeconds);

/// The ship flying up to the core: 0 in place, 1 beside the core.
double finaleMove(double t) =>
    finaleStage(t, finaleMoveStart, finaleMoveSeconds);

/// The core being drawn in: 0 still where the boss was, 1 in the ship.
double finaleRecover(double t) =>
    finaleStage(t, finaleRecoverStart, finaleRecoverSeconds);

/// The white over the whole screen: 0 none, 1 all white.
double finaleWhite(double t) => Curves.easeIn.transform(
  finaleStage(t, finaleWhiteStart, finaleWhiteSeconds),
);

const Color coreGold = Color(0xffffe3a0);
const Color coreLight = Color(0xff9ff6ff);

/// The control core: a glowing crystal that turns, with a ring around it.
/// [r] is the arena's unit size; [alpha] fades it, [scale] shrinks it as
/// the ship draws it in.
void paintControlCore(
  Canvas c,
  Offset at,
  double r,
  double time, {
  double alpha = 1,
  double scale = 1,
}) {
  if (alpha <= 0 || scale <= 0) return;
  final size = r * .62 * scale;
  final glow = size * (3.2 + .25 * math.sin(time * 4));
  c.drawCircle(
    at,
    glow,
    Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.white.withValues(alpha: .9 * alpha),
          coreGold.withValues(alpha: .45 * alpha),
          coreLight.withValues(alpha: 0),
        ],
        stops: const [0, .3, 1],
      ).createShader(Rect.fromCircle(center: at, radius: glow)),
  );
  final pen = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.6;
  // A tilted ring turning around it.
  c.save();
  c.translate(at.dx, at.dy);
  c.rotate(-.35);
  c.drawOval(
    Rect.fromCenter(center: Offset.zero, width: size * 3.4, height: size * 1.1),
    pen..color = coreLight.withValues(alpha: .8 * alpha),
  );
  final orbit = time * 2.2;
  c.drawCircle(
    Offset(math.cos(orbit) * size * 1.7, math.sin(orbit) * size * .55),
    size * .13,
    Paint()..color = Colors.white.withValues(alpha: alpha),
  );
  c.restore();
  // The crystal: a diamond whose sides catch the light as it turns.
  final turn = math.sin(time * 1.6);
  final half = size * (.55 + .2 * turn.abs());
  final top = at.translate(0, -size * 1.15);
  final bottom = at.translate(0, size * 1.15);
  final left = at.translate(-half, 0);
  final right = at.translate(half, 0);
  final front = at.translate(half * turn * .6, 0);
  Path face(List<Offset> pts) => Path()..addPolygon(pts, true);
  c.drawPath(
    face([top, left, bottom, front]),
    Paint()..color = coreLight.withValues(alpha: .85 * alpha),
  );
  c.drawPath(
    face([top, front, bottom, right]),
    Paint()..color = coreGold.withValues(alpha: .95 * alpha),
  );
  c.drawPath(
    face([top, left, bottom, right]),
    pen
      ..color = Colors.white.withValues(alpha: alpha)
      ..strokeWidth = 1.8,
  );
  c.drawLine(top, front, pen..strokeWidth = 1);
  c.drawLine(bottom, front, pen);
  c.drawCircle(
    at,
    size * .22,
    Paint()..color = Colors.white.withValues(alpha: alpha),
  );
}

/// The ship drawing the core in ([k] 0 → 1) from [from] to [nose]: a beam
/// of light between them, then the core flies in and shrinks, and the
/// ship lights up with rings as it takes it.
void paintRecovery(
  Canvas c,
  Offset from,
  Offset nose,
  double r,
  double time,
  double k,
) {
  final pull = Curves.easeInCubic.transform(((k - .3) / .5).clamp(0.0, 1.0));
  final core = Offset.lerp(from, nose, pull)!;
  // The beam: soft at first, brighter as the core comes in.
  if (k < .85) {
    final beam = (k / .2).clamp(0.0, 1.0) * (1 - ((k - .7) / .15).clamp(0, 1));
    final band = r * (.5 - .3 * pull);
    final dir = core - nose;
    final normal = dir.distance == 0
        ? Offset.zero
        : Offset(-dir.dy, dir.dx) / dir.distance * band;
    c.drawPath(
      Path()..addPolygon([nose, core + normal, core - normal], true),
      Paint()..color = coreLight.withValues(alpha: .28 * beam),
    );
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (var i = 0; i < 3; i++) {
      final along = (time * 1.4 + i / 3) % 1;
      final at = Offset.lerp(core, nose, along)!;
      c.drawCircle(
        at,
        r * .45 * (1 - along) + r * .08,
        pen..color = Colors.white.withValues(alpha: .6 * beam * (1 - along)),
      );
    }
  }
  if (k < .8) {
    paintControlCore(c, core, r, time, scale: 1 - .8 * pull);
  }
  // Taken in: the ship flashes and rings go out from it.
  if (k >= .8) {
    final take = (k - .8) / .2;
    final pen = Paint()..style = PaintingStyle.stroke;
    for (var ring = 0; ring < 2; ring++) {
      c.drawCircle(
        nose,
        r * (.4 + Curves.easeOut.transform(take) * 2.6) * (1 - ring * .35),
        pen
          ..color = (ring == 0 ? coreGold : Colors.white).withValues(
            alpha: 1 - take,
          )
          ..strokeWidth = 4 * (1 - take) + 1,
      );
    }
  }
  if (k >= .75) {
    final glow = r * 2.2;
    c.drawCircle(
      nose,
      glow,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: .7),
            coreGold.withValues(alpha: .25),
            coreGold.withValues(alpha: 0),
          ],
          stops: const [0, .35, 1],
        ).createShader(Rect.fromCircle(center: nose, radius: glow)),
    );
  }
}
