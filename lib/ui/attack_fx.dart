import 'dart:math' as math;
import 'dart:ui';

import '../battle/attack_cue.dart';
import '../battle/blocks.dart';

/// Position and dimensions below are in ship radii along the firing axis.
class AttackFx {
  const AttackFx(this.cue, this.started);
  final AttackCue cue;
  final double started;

  double progress(double now) =>
      ((now - started) / cue.seconds).clamp(0.0, 1.0);

  void paint(
    Canvas canvas,
    Offset muzzle,
    Offset target,
    double radius,
    double now,
  ) {
    final t = progress(now);
    if (t >= 1 || radius <= 0) return;
    final delta = target - muzzle;
    canvas.save();
    canvas.translate(muzzle.dx, muzzle.dy);
    canvas.rotate(delta.direction);
    canvas.scale(radius);
    _Stroke(canvas, cue, delta.distance / radius, t).draw();
    canvas.restore();
  }
}

const _white = Color(0xffffffff);
const _black = Color(0xff030419);
const _gold = Color(0xffffdc68);
const _tau = math.pi * 2;

class _Stroke {
  _Stroke(this.c, this.cue, this.d, this.t)
    : ink = Color(cue.argb),
      end = Offset(d, 0);
  final Canvas c;
  final AttackCue cue;
  final double d, t;
  final Color ink;
  final Offset end;
  final pen = Paint()
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final fill = Paint();
  int get tier => cue.tier;
  double get fade => ((1 - t) * 2.3).clamp(0, 1);
  double get flight => (t / .46).clamp(0, 1);
  double get impact => ((t - .36) / .64).clamp(0, 1);
  Offset get head => end * flight;

  Paint brush(Color color, double width, double alpha) => pen
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..color = color.withValues(alpha: fade * alpha);
  void line(
    Offset a,
    Offset b,
    double width, {
    Color? color,
    double alpha = 1,
  }) => c.drawLine(a, b, brush(color ?? ink, width, alpha));
  void beam(Offset a, Offset b, double width, {Color? color}) {
    line(a, b, width * 2.3, color: color, alpha: .19);
    line(a, b, width, color: color);
    line(a, b, width * .32, color: _white);
  }

  void dot(Offset p, double r, {Color? color, double alpha = 1}) =>
      c.drawCircle(
        p,
        r,
        fill..color = (color ?? ink).withValues(alpha: fade * alpha),
      );
  void ring(
    Offset p,
    double r, {
    double width = .05,
    Color? color,
    double alpha = 1,
  }) => c.drawCircle(p, r, brush(color ?? ink, width, alpha));
  void box(Offset p, double w, double h, {Color? color, bool solid = false}) {
    final rect = Rect.fromCenter(center: p, width: w, height: h);
    c.drawRect(
      rect,
      solid
          ? (fill..color = (color ?? ink).withValues(alpha: fade))
          : brush(color ?? ink, .05, 1),
    );
  }

  void rays(
    Offset p,
    int count,
    double radius,
    double length, {
    double spin = 0,
    Color? color,
    double width = .05,
  }) {
    for (int i = 0; i < count; i++) {
      final v = Offset.fromDirection(spin + _tau * i / count);
      line(p + v * radius, p + v * (radius + length), width, color: color);
    }
  }

  void target(double size, int marks, {double spin = 0}) {
    ring(end, size);
    rays(end, marks, size * .68, size * .58, spin: spin, color: _white);
    dot(end, .09);
  }

  void cut(double angle, double reach, {Offset? at, double width = .11}) {
    final p = at ?? end;
    final v = Offset.fromDirection(angle, reach);
    beam(p - v, p + v * (flight * 2 - 1), width);
  }

  void shot(
    double k,
    double y, {
    double width = .11,
    double tail = .7,
    double spread = 0,
  }) {
    final p = Offset(d * k, y + spread * k);
    beam(p.translate(-math.min(tail, d * k), 0), p, width);
    dot(p, width * .82, color: _white);
  }

  void volley(int count, double spread, {double width = .1, bool fan = false}) {
    for (int i = 0; i < count; i++) {
      final k = ((t - .46 * i / count) / .43).clamp(0.0, 1.0);
      if (k <= 0 || k >= 1) continue;
      final y = (i - (count - 1) / 2) * spread;
      shot(k, fan ? 0 : y, width: width, spread: fan ? y : -y * .68);
    }
  }

  void wave(int count, double cycles, double height, {bool pixels = false}) {
    for (int j = 0; j < count; j++) {
      Offset prev = Offset.zero;
      for (int i = 1; i <= 22; i++) {
        final k = i * flight / 22;
        final y =
            math.sin((cycles * k - t + j / count) * _tau) *
            height *
            math.sin(k * math.pi);
        final p = Offset(k * d, y);
        if (pixels) {
          box(p, .12, .12, solid: true, color: i % 4 == 0 ? _white : ink);
        } else {
          line(prev, p, .065, color: j.isEven ? ink : _white);
        }
        prev = p;
      }
    }
  }

  void shock(double size) {
    dot(end, size * .57, alpha: .18);
    ring(end, size, width: .1);
    ring(end, size * .72, width: .04, color: _white);
  }

  void shards(int count, {bool inward = false}) {
    for (int i = 0; i < count; i++) {
      final p =
          end +
          Offset.fromDirection(
            i * 2.4,
            (.28 + (inward ? 1 - t : t) * 1.17) * (1 + i % 3 * .15),
          );
      box(
        p,
        .09 + i % 4 * .09,
        .07,
        solid: true,
        color: i % 4 == 0 ? _white : ink,
      );
    }
  }

  void draw() {
    final n = cue.beats;
    final apex = math.sin(flight * math.pi);
    final size = .24 + 1.24 * flight;
    final width = .08 + tier * .026;
    switch (cue) {
      case AttackCue.normalAttack:
        shot(flight, 0);
      case AttackCue.jab:
        shot(math.sqrt(flight), 0, tail: .32, width: .18);
        rays(head, 4, .12, .15, spin: math.pi / 4);
      case AttackCue.rapidShot:
        volley(n, .16);
      case AttackCue.debugHit:
        for (final y in [-.21, .21]) {
          box(head.translate(0, y), .32, .32);
          box(head.translate(0, y), .1, .1, solid: true, color: _white);
        }
      case AttackCue.straight:
        shot(flight, 0, tail: 1.65, width: .16);
        rays(head, 2, 0, .4, spin: math.pi / 2);
      case AttackCue.doubleTap:
        volley(n, .45, width: .15);
        ring(end, .25 + t * .52);
      case AttackCue.mobSweep:
        for (int i = -1; i <= 1; i++) {
          beam(Offset.zero, head.translate(0, i * flight * .85), .06);
        }
      case AttackCue.finisher:
        cut(-.72, 1.28);
        dot(end, .24 * (1 - t), color: _white);
      case AttackCue.ambush:
        final rear = end.translate(1.45 * (1 - flight), -.8 * apex);
        beam(rear.translate(.48, -.25), rear, .14);
        ring(end.translate(1.25, 0), .32 * (1 - t));
      case AttackCue.link:
        for (int i = 0; i < 7; i++) {
          final p = head * (i / 6);
          c.drawOval(
            Rect.fromCenter(
              center: p,
              width: d * .23,
              height: i.isEven ? .32 : .16,
            ),
            brush(ink, .05, 1),
          );
        }
      case AttackCue.heavyAttack:
        dot(head, .34);
        dot(head, .19, color: _white);
        ring(head, .42);
      case AttackCue.sniper:
        target(1.24 - .82 * flight, 4);
        beam(Offset.zero, head, .055);
      case AttackCue.execute:
        cut(.81, 1.2);
        cut(-.81, 1.2);
      case AttackCue.firstStrike:
        shot(math.sqrt(flight), -.15, tail: 1.4);
        shot(flight, .15, tail: .72);
      case AttackCue.triple:
        for (int i = -1; i <= 1; i++) {
          shot(flight, .48 * i, spread: -.35 * i, width: .12);
        }
      case AttackCue.bossAim:
        target(1.42 - .51 * flight, 8, spin: t * 2);
        ring(end, .66);
        beam(Offset.zero, head, .09);
      case AttackCue.sweepAll:
        beam(Offset.zero, end.translate(0, 2.4 * flight - 1.2), .15);
        c.drawArc(
          Rect.fromCircle(center: Offset.zero, radius: d),
          -.32,
          .64 * flight,
          false,
          brush(ink, .12, .7),
        );
      case AttackCue.breaker:
        box(end, 1.56, 1.56);
        cut(-.94, 1.4);
        shards(9);
      case AttackCue.lastSpurt:
        for (int i = 0; i < n; i++) {
          final p = head.translate(-i * .33, 0);
          for (final y in [-.31, .31]) {
            line(p.translate(-.3, y), p, .09);
          }
        }
      case AttackCue.deepStrike:
        beam(Offset.zero, head.translate(0, apex), .1);
        beam(head.translate(0, apex), end, .13);
        rays(end, 5, .38, .3, spin: t);
      case AttackCue.accumulate:
        rays(head, 9, .18, .72 * (1 - flight), spin: t * 4);
        dot(head, .12 + flight * .35);
        dot(head, .1 + flight * .19, color: _white);
      case AttackCue.pierce:
        beam(Offset.zero, Offset((d + 1.7) * flight, 0), .12);
        for (int i = 0; i < 3; i++) {
          c.drawOval(
            Rect.fromCenter(
              center: end.translate(.35 * i, 0),
              width: .28,
              height: .74 + i * .28,
            ),
            brush(ink, .04, 1),
          );
        }
      case AttackCue.hardHit:
        box(head, .65, .65, solid: true);
        box(head, .45, .45, color: _white);
        shock(size * .63);
      case AttackCue.combo:
      case AttackCue.hyperCombo:
        for (int i = 0; i < n; i++) {
          final k = ((t - .46 * i / n) * 3).clamp(0.0, 1.0);
          if (k == 0 || k == 1) continue;
          final p = end + Offset.fromDirection(i * 2.4, .53);
          rays(p, 6, k * .56, .24, spin: i * .8);
          dot(p, .23 * (1 - k), color: _white);
        }
        if (cue == AttackCue.hyperCombo) wave(2, 1, .6);
      case AttackCue.crusher:
        for (final sign in [-1, 1]) {
          final p = end.translate(0, sign * (1.53 - flight * 1.34));
          box(p, 1.8, .32, solid: true);
          line(p.translate(-.8, 0), p.translate(.8, 0), .07, color: _white);
        }
        shards(12);
      case AttackCue.machineGun:
        volley(n, .115, width: .085);
        rays(
          Offset.zero,
          8,
          .07,
          .12 + .18 * (t * n % 1),
          spin: t * 5,
          color: _gold,
        );
      case AttackCue.megaton:
        dot(end, size, alpha: .32);
        dot(end, size * .56, color: _gold);
        shock(size * 1.22);
        rays(end, 14, size * .82, .48, spin: t);
      case AttackCue.bossKiller:
        target(1.6 - flight * .69, 3, spin: t * 4);
        for (int i = 0; i < 3; i++) {
          final v = Offset.fromDirection(i * _tau / 3 + t * 4);
          beam(end + v * 1.6, end + v * (1 - flight), .12);
        }
      case AttackCue.blitz:
        for (final sign in [-1, 1]) {
          Offset p = Offset.zero;
          for (int i = 1; i <= 14; i++) {
            final q = Offset(
              i * d / 14,
              i == 14 ? 0 : math.sin(i * 2.68 + (t * 20).floor()) * .35 * sign,
            );
            beam(
              p,
              q,
              sign == 1 ? .095 : .042,
              color: sign == 1 ? ink : const Color(0xff5599ff),
            );
            p = q;
          }
        }
      case AttackCue.fullPower:
        ring(Offset.zero, .85 - .66 * flight);
        beam(Offset.zero, head, .1 + .36 * flight);
      case AttackCue.lastStand:
        rays(Offset.zero, 9, .38, .55 * (1 - t), spin: t);
        for (final sign in [-1, 1]) {
          beam(Offset(0, sign * .72), head, .13);
        }
      case AttackCue.parallelHit:
        for (final y in [-.36, .36]) {
          beam(Offset(0, y), head.translate(0, y), .1);
        }
      case AttackCue.solo:
        for (int i = -2; i <= 2; i++) {
          line(Offset(0, i * .4), head, .04);
        }
        dot(head, .16, color: _white);
        ring(end, 1.32 - 1.19 * flight);
      case AttackCue.rush:
        for (int i = 0; i < n; i++) {
          shot(
            ((t - i * .06) * 2.6).clamp(0.0, 1.0),
            (i - 2) * .34,
            tail: 1.6,
            spread: -(i - 2) * .31,
          );
        }
      case AttackCue.judgement:
        beam(end.translate(0, -2.6), end.translate(0, 1.6), .34);
        cut(0, 1.2, at: end.translate(0, -.42));
        ring(end, 1.21);
        rays(end, 12, 1.24, .22, spin: t);
      case AttackCue.gigaBreak:
        for (int i = 0; i < 7; i++) {
          final v = Offset.fromDirection(i * _tau / 7);
          final joint = end + v * size * .66 + Offset.fromDirection(i * 3, .22);
          beam(end, joint, .15);
          beam(joint, end + v * size * 1.46, .08);
        }
        shards(21);
      case AttackCue.hunter:
        for (int i = -1; i <= 1; i++) {
          final p = head.translate(0, i * apex * 1.28);
          beam(p.translate(-.48, i * .27), p, .1);
        }
        target(.74, 3, spin: -t * 4);
      case AttackCue.meteor:
        for (int i = 0; i < n; i++) {
          final k = ((t - i * .105) * 2.45).clamp(0.0, 1.0);
          final p = end.translate((i - 1.5) * .44, 0);
          final rock = p + const Offset(-1.6, -2.6) * (1 - k);
          beam(rock + const Offset(-.67, -1.1), rock, .29);
          dot(rock, .24, color: _gold);
          if (k == 1) ring(p, (t - i * .105 - .4) * 1.5);
        }
      case AttackCue.worm:
        wave(1, 2, .56, pixels: true);
        dot(head, .16);
      case AttackCue.doubleStrike:
      case AttackCue.tripleStrike:
        for (int i = 0; i < n; i++) {
          if (t >= .46 * i / n) cut((i - 1) * 1.08 + .45, 1.46, width: width);
        }
      case AttackCue.virus:
        ring(end, .56);
        for (int i = 0; i < 9; i++) {
          final v = Offset.fromDirection(i * _tau / 9 + t * 3);
          line(end + v * .56, end + v * .92, .09);
          dot(end + v * .92, .13);
        }
        shards(11);
      case AttackCue.trojan:
        box(head, 1, 1);
        for (final sign in [-1, 1]) {
          box(head.translate(sign * (.25 + impact), 0), .44, .94, solid: true);
        }
        if (impact > 0) shards(14);
      case AttackCue.logicBomb:
        dot(head, .48, color: _black);
        ring(head, .48);
        c.drawArc(
          Rect.fromCircle(center: head, radius: .66),
          -math.pi / 2,
          _tau * (1 - flight),
          false,
          brush(_gold, .11, 1),
        );
        if (impact > 0) shock(impact * 1.68);
      case AttackCue.bufferOverrun:
        for (int i = 0; i < 10; i++) {
          final p = Offset((d + 1) * i / 10, 0);
          box(p, d * .087, .49, solid: i < flight * 10);
        }
        if (impact > 0) shards(10);
      case AttackCue.guillotine:
        for (final x in [-.92, .92]) {
          line(end.translate(x, -2), end.translate(x, 1), .065);
        }
        cut(-.3, 1.06, at: end.translate(0, flight * 2.56 - 2), width: .32);
      case AttackCue.wipeOut:
        final x = flight * (d + 1.38);
        beam(Offset(x, -1.52), Offset(x, 1.52), .18);
        for (int i = -4; i <= 4; i++) {
          line(Offset(x - 1.4, i * .31), Offset(x, i * .31), .05, alpha: .6);
        }
      case AttackCue.ddos:
        for (int i = 0; i < 20; i++) {
          final k = (t * 1.74 + i * .173) % 1;
          final p = Offset(k * d, math.sin(i * 7.4) * 1.65 * (1 - k));
          box(p, .24, .14, solid: true, color: i.isEven ? ink : _white);
        }
      case AttackCue.stackOverflow:
        for (int i = 0; i < 9; i++) {
          if (i > flight * 9) break;
          box(end.translate(0, 1.1 - i * .31), 1.52, .2, solid: i.isOdd);
        }
        if (impact > 0) shards(12);
      case AttackCue.deepDive:
        for (int i = 0; i < 5; i++) {
          final k = (t + i * .2) % 1;
          c.drawOval(
            Rect.fromCenter(
              center: end * k,
              width: .85 * (1 - k),
              height: 3.3 * (1 - k),
            ),
            brush(ink, .08, 1),
          );
        }
        beam(Offset.zero, head, .14);
      case AttackCue.overflow:
        for (int i = -2; i <= 2; i++) {
          final p = head.translate(0, i * flight * .42);
          c.drawArc(
            Rect.fromCircle(center: p, radius: .58),
            -1.3,
            2.6,
            false,
            brush(i == 0 ? _white : ink, .14, 1),
          );
        }
      case AttackCue.finale:
      case AttackCue.grandFinale:
        for (int i = 0; i < n; i++) {
          final k = ((t - i * cue.beatGap / cue.seconds) * 2).clamp(0.0, 1.0);
          if (k <= 0 || k >= 1) continue;
          final p = end + Offset.fromDirection(i * 2.4, .88);
          rays(
            p,
            9,
            .74 * k,
            .45 * (1 - k),
            color: i.isEven ? ink : const Color(0xffff6acb),
            spin: i * .3,
          );
        }
        if (cue == AttackCue.grandFinale) {
          rays(end, 16, size * .64, .8, spin: t, color: _white);
          shock(size);
        }
      case AttackCue.ransomware:
        ring(end.translate(0, -.37), .54, width: .15);
        box(end.translate(0, .29), 1.45, 1.04, solid: true);
        dot(end.translate(0, .2), .21, color: _black);
        line(end.translate(0, .2), end.translate(0, .6), .16, color: _black);
        shards(12, inward: true);
      case AttackCue.bossBuster:
        for (final y in [-.72, 0.0, .72]) {
          beam(Offset(0, y), head, .21);
        }
        target(1.41, 6, spin: t);
        shock(size * .63);
      case AttackCue.fullBurst:
        volley(n, .49, width: .21, fan: true);
        rays(Offset.zero, 12, .34, .61, spin: t);
      case AttackCue.kernelPanic:
        for (int i = 0; i < 15; i++) {
          final x = math.sin(i * 7 + (t * 24).floor()) * .61;
          box(
            end.translate(x, (i - 7) * .18),
            1.6 + x,
            .12,
            solid: true,
            color: i % 4 == 0 ? _white : ink,
          );
        }
        cut(.8, 1.64, width: .25);
        cut(-.8, 1.64, width: .25);
      case AttackCue.multiThread:
        wave(n, 1.4, .87);
      case AttackCue.zeroDay:
        ring(end, 1.2, width: .14);
        cut(-1, 1.54, width: .18);
        shards(15, inward: true);
      case AttackCue.eclipse:
        for (int i = 0; i < 2; i++) {
          final p =
              end +
              Offset.fromDirection(t * _tau + i * math.pi, 1.08 - .83 * impact);
          dot(p, .63, color: _black);
          ring(p, .65, width: .11, color: i == 0 ? ink : _gold);
          ring(p, .76, color: _white);
        }
        rays(end, 4, 1.14, .6, spin: t * _tau);
      case AttackCue.singularity:
        final r = 1.1 * (1 - flight) + .25;
        for (int i = 0; i < 5; i++) {
          c.drawArc(
            Rect.fromCircle(center: end, radius: r + i * .19),
            i * 1.34 - t * 8,
            2.95,
            false,
            brush(ink, .12, 1),
          );
        }
        dot(end, r, color: _black);
        ring(end, r, color: _white, width: .08);
        shards(23, inward: true);
        if (impact > 0)
          beam(
            end.translate(-impact * 3, 0),
            end.translate(impact * 2, 0),
            .23,
          );
    }
    // Rarity adds layers rather than screening the entire arena in white.
    if (impact <= 0) return;
    final radius = .15 + impact * (.88 + tier * .12);
    rays(
      end,
      4 + tier * 2,
      radius,
      .34 * (1 - impact),
      spin: .28,
      color: _white,
      width: .036,
    );
    if (tier >= Rarity.sr.index) ring(end, radius, width: .04, alpha: .78);
    if (tier >= Rarity.ssr.index)
      rays(end, 7, radius * .81, .53, spin: t, color: _gold);
    if (tier >= Rarity.lr.index)
      ring(end, radius * 1.23, color: _white, alpha: .46);
    if (tier >= Rarity.xr.index) {
      for (int i = 0; i < 6; i++) {
        final p = end + Offset.fromDirection(i * _tau / 6 + t, radius * 1.2);
        rays(p, 4, 0, .16, color: _gold);
      }
    }
    if (tier == Rarity.zr.index)
      ring(end, radius * 1.52, width: .13, color: _white, alpha: .58);
  }
}
