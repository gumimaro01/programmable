import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// What lies behind the battle arena in one sector of 100 floors. The dive
/// leaves the data city and heads out into space: each sector is one step
/// further from the ground.
enum ArenaScene {
  /// Data towers on the horizon.
  city,

  /// Taller towers, the first stars above.
  highrise,

  /// A glowing horizon and thin clouds; the towers are gone.
  stratosphere,

  /// A planet's curve below, its atmosphere glowing.
  edgeOfSpace,

  /// The planet far below, a moon in the sky.
  orbit,

  /// A grey cratered ground, the planet small in the sky.
  moon,

  /// Rocks drifting past.
  asteroids,

  /// Coloured gas clouds.
  nebula,

  /// A spiral galaxy turning.
  galaxy,

  /// A black hole with a burning disk.
  blackHole,
}

/// Horizon height, as a share of the arena height (the floor grid starts
/// here).
const _horizon = .55;

/// A fixed pseudo random number in 0..1 for [i] and [salt].
double _rnd(int i, int salt) {
  var x = (i * 374761393 + salt * 668265263) & 0x7fffffff;
  x = ((x ^ (x >> 13)) * 1274126177) & 0x7fffffff;
  return (x ^ (x >> 16)) / 0x7fffffff;
}

/// Paints [scene] over the sky, [opacity] of the way in (for the cross fade
/// into a new sector). [time] in seconds drives the slow drift and twinkle.
void paintScenery(
  Canvas c,
  Size s,
  ArenaScene scene,
  double time, {
  double opacity = 1,
}) {
  if (opacity <= 0) return;
  final bounds = Offset.zero & s;
  final layered = opacity < 1;
  if (layered) {
    c.saveLayer(
      bounds,
      Paint()..color = Colors.white.withValues(alpha: opacity),
    );
  }
  switch (scene) {
    case ArenaScene.city:
      _city(c, s, time, tall: false);
    case ArenaScene.highrise:
      _stars(c, s, 28, time, bottom: .35);
      _city(c, s, time, tall: true);
    case ArenaScene.stratosphere:
      _stratosphere(c, s, time);
    case ArenaScene.edgeOfSpace:
      _stars(c, s, 80, time, bottom: .6);
      _planet(c, s, top: .6, radius: 1.3, glow: 1);
    case ArenaScene.orbit:
      _stars(c, s, 110, time);
      _moonDisk(c, Offset(s.width * .7, s.height * .2), s.height * .075);
      _planet(c, s, top: .8, radius: .75, glow: .7);
    case ArenaScene.moon:
      _stars(c, s, 120, time);
      _earth(c, Offset(s.width * .5, s.height * .2), s.height * .085);
      _moonGround(c, s);
    case ArenaScene.asteroids:
      _stars(c, s, 130, time);
      _asteroids(c, s, time);
    case ArenaScene.nebula:
      _nebula(c, s, time);
      _stars(c, s, 140, time);
    case ArenaScene.galaxy:
      _stars(c, s, 170, time);
      _galaxy(c, s, time);
    case ArenaScene.blackHole:
      _stars(c, s, 150, time);
      _blackHole(c, s, time);
  }
  if (layered) c.restore();
}

/// [count] twinkling stars between [top] and [bottom] (shares of height).
void _stars(
  Canvas c,
  Size s,
  int count,
  double time, {
  double top = 0,
  double bottom = 1,
}) {
  // Three brightness groups, each twinkling on its own beat.
  final groups = [<Offset>[], <Offset>[], <Offset>[]];
  for (var i = 0; i < count; i++) {
    groups[i % 3].add(
      Offset(
        _rnd(i, 1) * s.width,
        s.height * (top + (bottom - top) * _rnd(i, 2)),
      ),
    );
  }
  final pen = Paint()
    ..strokeCap = StrokeCap.round
    ..color = Colors.white;
  for (var g = 0; g < 3; g++) {
    final glint = .5 + .5 * math.sin(time * (1.3 + g * .7) + g * 2);
    pen
      ..strokeWidth = 1.0 + g * .6
      ..color = Color.lerp(
        Colors.white,
        const Color(0xffbfe4ff),
        g / 2,
      )!.withValues(alpha: .35 + .45 * glint);
    c.drawPoints(ui.PointMode.points, groups[g], pen);
  }
}

/// A row of data towers along the horizon, lit windows blinking.
void _city(Canvas c, Size s, double time, {required bool tall}) {
  final w = s.width, h = s.height, base = h * _horizon;
  // Glow behind the skyline.
  final band = Rect.fromLTRB(0, base - h * (tall ? .3 : .18), w, base);
  c.drawRect(
    band,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0xff36e0ff).withValues(alpha: 0),
          const Color(0xff36e0ff).withValues(alpha: tall ? .22 : .16),
        ],
      ).createShader(band),
  );
  const n = 16;
  final slot = w / n;
  final body = Paint()
    ..color = tall ? const Color(0xff0b1430) : const Color(0xff0a1a34);
  final edge = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1
    ..color = const Color(0x6654ffdf);
  final light = Paint()..color = const Color(0xaaffe28a);
  for (var i = 0; i < n; i++) {
    final tw = slot * (.55 + .35 * _rnd(i, 3));
    final th = h * (tall ? .1 + .22 * _rnd(i, 4) : .05 + .11 * _rnd(i, 4));
    final x = i * slot + (slot - tw) * _rnd(i, 5);
    final r = Rect.fromLTWH(x, base - th, tw, th);
    c.drawRect(r, body);
    c.drawLine(r.topLeft, r.topRight, edge);
    // Antenna on some of the tall ones.
    if (tall && _rnd(i, 6) > .6) {
      c.drawLine(r.topCenter, r.topCenter.translate(0, -h * .04), edge);
      final on = math.sin(time * 3 + i) > 0;
      if (on) {
        c.drawCircle(
          r.topCenter.translate(0, -h * .04),
          1.6,
          Paint()..color = const Color(0xffff5a7a),
        );
      }
    }
    // Windows.
    final rows = (th / (h * .025)).floor();
    for (var y = 0; y < rows; y++) {
      for (var xI = 0; xI < 2; xI++) {
        final k = i * 31 + y * 7 + xI;
        if (_rnd(k, 7) < .55) continue;
        // A few blink.
        if (_rnd(k, 8) > .9 && math.sin(time * 1.7 + k) < 0) continue;
        c.drawRect(
          Rect.fromLTWH(
            r.left + tw * (.2 + xI * .4),
            r.top + h * (.012 + y * .025),
            tw * .2,
            h * .008,
          ),
          light,
        );
      }
    }
  }
}

/// A bright horizon band, stars above, thin clouds drifting.
void _stratosphere(Canvas c, Size s, double time) {
  final w = s.width, h = s.height, base = h * _horizon;
  _stars(c, s, 55, time, bottom: .4);
  final band = Rect.fromLTRB(0, base - h * .35, w, base + h * .05);
  c.drawRect(
    band,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0x00ff9a5a), Color(0x40ff9a5a), Color(0x8070d8ff)],
        stops: [0, .7, 1],
      ).createShader(band),
  );
  final cloud = Paint()
    ..color = const Color(0x2ee8f4ff)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
  for (var i = 0; i < 7; i++) {
    final cw = w * (.18 + .2 * _rnd(i, 9));
    final x = (_rnd(i, 10) * (w + cw) - time * (4 + i % 3 * 3)) % (w + cw) - cw;
    final y = base - h * (.03 + .2 * _rnd(i, 11));
    c.drawOval(Rect.fromLTWH(x, y, cw, h * .018), cloud);
  }
}

/// A planet's curve whose top is at [top] (share of height); [radius] is a
/// share of the width; [glow] scales its atmosphere.
void _planet(
  Canvas c,
  Size s, {
  required double top,
  required double radius,
  required double glow,
}) {
  final w = s.width, h = s.height;
  final r = w * radius;
  final center = Offset(w * .5, h * top + r);
  final disk = Rect.fromCircle(center: center, radius: r);
  c.drawCircle(
    center,
    r + h * .02,
    Paint()
      ..color = const Color(0xff4ec8ff).withValues(alpha: .55 * glow)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, h * .04),
  );
  c.drawCircle(
    center,
    r,
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(0, -1),
        radius: .35,
        colors: const [Color(0xff2a7fc0), Color(0xff0c2a55), Color(0xff050d1e)],
        stops: const [0, .5, 1],
      ).createShader(disk),
  );
  // Light bands of cloud across the face.
  c.save();
  c.clipPath(Path()..addOval(disk));
  final cloud = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = h * .01
    ..color = const Color(0x22ffffff);
  for (var i = 0; i < 3; i++) {
    c.drawCircle(center, r - h * (.04 + i * .05), cloud);
  }
  c.restore();
  c.drawCircle(
    center,
    r,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = const Color(0xffa8ecff).withValues(alpha: .8 * glow),
  );
}

/// A small grey moon with craters, lit from the left.
void _moonDisk(Canvas c, Offset at, double r) {
  final disk = Rect.fromCircle(center: at, radius: r);
  c.drawCircle(
    at,
    r,
    Paint()
      ..shader = const RadialGradient(
        center: Alignment(-.4, -.4),
        colors: [Color(0xffe8e6dd), Color(0xff8a8a92), Color(0xff3a3a44)],
        stops: [0, .6, 1],
      ).createShader(disk),
  );
  final crater = Paint()..color = const Color(0x40303040);
  c.drawCircle(at.translate(-r * .3, -r * .1), r * .22, crater);
  c.drawCircle(at.translate(r * .25, r * .3), r * .16, crater);
  c.drawCircle(at.translate(r * .2, -r * .4), r * .1, crater);
}

/// The home planet seen from far away: blue, with a glowing rim.
void _earth(Canvas c, Offset at, double r) {
  final disk = Rect.fromCircle(center: at, radius: r);
  c.drawCircle(
    at,
    r * 1.25,
    Paint()
      ..color = const Color(0x664ec8ff)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .4),
  );
  c.drawCircle(
    at,
    r,
    Paint()
      ..shader = const RadialGradient(
        center: Alignment(-.35, -.35),
        colors: [Color(0xff7fd8ff), Color(0xff1f6fb8), Color(0xff071a36)],
        stops: [0, .55, 1],
      ).createShader(disk),
  );
  c.save();
  c.clipPath(Path()..addOval(disk));
  final land = Paint()..color = const Color(0x8848c08a);
  c.drawOval(
    Rect.fromCenter(
      center: at.translate(-r * .25, -r * .1),
      width: r * .8,
      height: r * .5,
    ),
    land,
  );
  c.drawOval(
    Rect.fromCenter(
      center: at.translate(r * .35, r * .35),
      width: r * .6,
      height: r * .35,
    ),
    land,
  );
  c.restore();
}

/// A grey cratered ground taking the place of the floor grid.
void _moonGround(Canvas c, Size s) {
  final w = s.width, h = s.height, base = h * (_horizon + .04);
  final ground = Path()..moveTo(0, base);
  for (var i = 0; i <= 8; i++) {
    ground.lineTo(w * i / 8, base + h * .02 * (_rnd(i, 12) - .5));
  }
  ground
    ..lineTo(w, h)
    ..lineTo(0, h)
    ..close();
  final area = Rect.fromLTRB(0, base - h * .02, w, h);
  c.drawPath(
    ground,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xff6a6c78), Color(0xff2c2d36), Color(0xff121218)],
        stops: [0, .35, 1],
      ).createShader(area),
  );
  // Craters, flatter near the horizon.
  final shade = Paint()..color = const Color(0x55101018);
  final rim = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1
    ..color = const Color(0x40c8c8d8);
  for (var i = 0; i < 9; i++) {
    final y = base + (h - base) * (.15 + .8 * _rnd(i, 13));
    final depth = (y - base) / (h - base);
    final cw = w * (.04 + .08 * _rnd(i, 14)) * (.5 + depth);
    final oval = Rect.fromCenter(
      center: Offset(w * _rnd(i, 15), y),
      width: cw,
      height: cw * (.18 + .2 * depth),
    );
    c.drawOval(oval, shade);
    c.drawArc(oval, math.pi, math.pi, false, rim);
  }
}

/// Lumpy rocks drifting slowly left, turning as they go.
void _asteroids(Canvas c, Size s, double time) {
  final w = s.width, h = s.height;
  final body = Paint()..color = const Color(0xff3e3742);
  final lit = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.2
    ..color = const Color(0x99d8c0a8);
  for (var i = 0; i < 14; i++) {
    final r = h * (.012 + .045 * math.pow(_rnd(i, 16), 2));
    final speed = 6 + 14 * _rnd(i, 17);
    final x = (_rnd(i, 18) * (w + 4 * r) - time * speed) % (w + 4 * r) - 2 * r;
    final y = h * (.05 + .9 * _rnd(i, 19));
    final spin = time * (_rnd(i, 20) - .5) * .8 + i;
    final rock = Path();
    const corners = 7;
    for (var k = 0; k < corners; k++) {
      final a = spin + k * 2 * math.pi / corners;
      final d = r * (.7 + .3 * _rnd(i * 10 + k, 21));
      final p = Offset(x + math.cos(a) * d, y + math.sin(a) * d);
      k == 0 ? rock.moveTo(p.dx, p.dy) : rock.lineTo(p.dx, p.dy);
    }
    rock.close();
    c.drawPath(rock, body);
    // Light from the upper left: only that side of the outline.
    c.save();
    c.clipRect(Rect.fromLTRB(x - r, y - r, x + r * .3, y + r * .3));
    c.drawPath(rock, lit);
    c.restore();
  }
}

/// Soft coloured clouds slowly breathing.
void _nebula(Canvas c, Size s, double time) {
  final w = s.width, h = s.height;
  const colors = [
    Color(0xffff3fa8),
    Color(0xff3fd8ff),
    Color(0xff9a4bff),
    Color(0xffff8a3f),
    Color(0xff5a6bff),
  ];
  for (var i = 0; i < colors.length; i++) {
    final at = Offset(
      w * (.1 + .8 * _rnd(i, 22)) + math.sin(time * .2 + i) * w * .02,
      h * (.1 + .6 * _rnd(i, 23)),
    );
    final r = h * (.35 + .25 * _rnd(i, 24));
    final breathe = .8 + .2 * math.sin(time * .5 + i * 1.7);
    c.drawCircle(
      at,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            colors[i].withValues(alpha: .38 * breathe),
            colors[i].withValues(alpha: .12 * breathe),
            colors[i].withValues(alpha: 0),
          ],
          stops: const [0, .5, 1],
        ).createShader(Rect.fromCircle(center: at, radius: r)),
    );
  }
}

/// A tilted spiral galaxy turning slowly behind the fight.
void _galaxy(Canvas c, Size s, double time) {
  final w = s.width, h = s.height;
  final at = Offset(w * .5, h * .3);
  final size = math.min(w * .32, h * .5);
  c.drawOval(
    Rect.fromCenter(center: at, width: size * 2.2, height: size * .9),
    Paint()
      ..shader = RadialGradient(
        colors: const [Color(0x66b49cff), Color(0x00b49cff)],
      ).createShader(Rect.fromCircle(center: at, radius: size * 1.1)),
  );
  // Two arms of dots along a log spiral, squashed for the tilt.
  final turn = time * .06;
  final dots = [<Offset>[], <Offset>[]];
  for (var arm = 0; arm < 2; arm++) {
    for (var i = 0; i < 70; i++) {
      final t = i / 70;
      final a = turn + arm * math.pi + t * 3.4 * math.pi;
      final d =
          size * (.08 + .92 * t) + size * .08 * (_rnd(i + arm * 99, 25) - .5);
      final p = Offset(math.cos(a) * d, math.sin(a) * d);
      dots[i % 2].add(at + Offset(p.dx * 1.05, p.dy * .42 - p.dx * .08));
    }
  }
  c.drawPoints(
    ui.PointMode.points,
    dots[0],
    Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.2
      ..color = const Color(0xaad0c4ff),
  );
  c.drawPoints(
    ui.PointMode.points,
    dots[1],
    Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.4
      ..color = const Color(0xccfff0d8),
  );
  c.drawOval(
    Rect.fromCenter(center: at, width: size * .45, height: size * .22),
    Paint()
      ..color = const Color(0xfffff2d0)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, size * .08),
  );
}

/// A black hole: a burning disk around a dark centre, its light bent over
/// the top.
void _blackHole(Canvas c, Size s, double time) {
  final w = s.width, h = s.height;
  final at = Offset(w * .5, h * .3);
  final r = math.min(w * .07, h * .12);
  // Outer glow.
  c.drawCircle(
    at,
    r * 4,
    Paint()
      ..shader = RadialGradient(
        colors: const [Color(0x66ff5a1e), Color(0x22a01040), Color(0x00a01040)],
        stops: const [0, .45, 1],
      ).createShader(Rect.fromCircle(center: at, radius: r * 4)),
  );
  final disk = Rect.fromCenter(center: at, width: r * 6, height: r * 1.3);
  final burn = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = r * .3
    ..shader = SweepGradient(
      transform: GradientRotation(time * .8),
      colors: const [
        Color(0xffffe0a0),
        Color(0xffff6a20),
        Color(0xffa01030),
        Color(0xffff6a20),
        Color(0xffffe0a0),
      ],
    ).createShader(disk);
  // Back half of the disk, then the light bent over the top.
  c.drawArc(disk, math.pi, math.pi, false, burn);
  c.drawArc(
    Rect.fromCircle(center: at, radius: r * 1.35),
    math.pi * 1.05,
    math.pi * .9,
    false,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * .25
      ..color = const Color(0xccffa050)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .12),
  );
  // The dark centre and its thin bright ring.
  c.drawCircle(at, r, Paint()..color = Colors.black);
  c.drawCircle(
    at,
    r * 1.04,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = const Color(0xffffe8c0),
  );
  // Front half of the disk over the centre.
  c.drawArc(disk, 0, math.pi, false, burn);
}
