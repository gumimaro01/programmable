import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/painting.dart' show HSVColor;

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
    _Stroke(canvas, cue, cue.onShip ? 0 : delta.distance / radius, t).draw();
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

  void arc(
    Offset p,
    double r,
    double from,
    double sweep,
    double width, {
    Color? color,
  }) => c.drawArc(
    Rect.fromCircle(center: p, radius: r),
    from,
    sweep,
    false,
    brush(color ?? ink, width, 1),
  );
  void poly(
    Offset p,
    int sides,
    double r, {
    double spin = 0,
    double width = .08,
    Color? color,
  }) {
    for (int i = 0; i < sides; i++) {
      line(
        p + Offset.fromDirection(spin + _tau * i / sides, r),
        p + Offset.fromDirection(spin + _tau * (i + 1) / sides, r),
        width,
        color: color,
      );
    }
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
      // ---- 追加チップ ----
      case AttackCue.railgun:
        for (final y in [-.26, .26]) {
          line(Offset(0, y), Offset(d * .34, y), .13);
        }
        beam(Offset.zero, Offset((d + 1.2) * flight, 0), .16);
        for (int i = 1; i <= 4; i++) {
          ring(end * (i / 5), .16 + t * .5, width: .04);
        }
      case AttackCue.gatling:
        volley(n, .07, width: .1, fan: true);
        for (int i = 0; i < 6; i++) {
          dot(Offset.fromDirection(i * _tau / 6 + t * 16, .3), .1);
        }
      case AttackCue.chainsaw:
        ring(end, .82, width: .1);
        rays(end, 14, .82, .27, spin: t * 26, width: .1);
        rays(end, 14, .3, .3, spin: -t * 26, color: _white);
        line(Offset.zero, end, .05, alpha: .4);
      case AttackCue.sonicEdge:
        for (int i = 0; i < 4; i++) {
          arc(head.translate(-i * .34, 0), .92 - i * .16, -.9, 1.8, .13);
        }
      case AttackCue.counterShell:
        poly(Offset.zero, 6, .95 * (1 - t * .4), spin: t);
        shot(flight, 0, width: .24, tail: .5);
        poly(end, 6, .3 + impact * .9, spin: -t);
      case AttackCue.botnet:
        for (int i = 0; i < 6; i++) {
          final p = end + Offset.fromDirection(i * _tau / 6 + t, 1.15);
          line(p, end, .05, alpha: .7);
          box(p, .34, .34, solid: i / 6 < flight);
        }
        box(end, .46, .46, color: _white);
      case AttackCue.packetStorm:
        for (int i = 0; i < 24; i++) {
          final k = (t * 1.5 + i * .137) % 1;
          final p =
              end * k +
              Offset.fromDirection(
                i * 2.4 + k * 7,
                .95 * math.sin(k * math.pi),
              );
          box(p, .16, .16, color: i % 3 == 0 ? _white : ink);
        }
      case AttackCue.thermalRunaway:
        for (int i = 0; i < 7; i++) {
          final p = head.translate(
            -i * .2,
            math.sin(t * 30 + i * 1.7) * (.12 + i * .05),
          );
          dot(p, .42 - i * .045, color: i < 2 ? _gold : ink, alpha: .8);
        }
        if (impact > 0) shock(.5 + impact * 1.1);
      case AttackCue.darkWeb:
        for (int i = 1; i <= 3; i++) {
          poly(end, 8, i * .48 * flight, spin: .2, width: .06);
        }
        rays(end, 8, .1, 1.35 * flight, spin: .2 + math.pi / 8);
        dot(end, .28, color: _black);
      case AttackCue.orbitalLaser:
        ring(end.translate(0, -2.9), .4);
        beam(
          end.translate(0, -2.8),
          end.translate(0, -2.8 + 2.8 * flight),
          .34,
        );
        c.drawOval(
          Rect.fromCenter(center: end, width: 2.8 * impact, height: impact),
          brush(ink, .12, 1),
        );
      case AttackCue.missilePod:
        for (int i = 0; i < n; i++) {
          final k = ((t - i * .035) * 2.1).clamp(0.0, 1.0);
          if (k <= 0 || k >= 1) continue;
          final side = (i.isEven ? 1 : -1) * (.5 + i * .16);
          final p = Offset(d * k, math.sin(k * math.pi) * side);
          beam(p.translate(-.34, 0), p, .11);
          dot(p.translate(-.46, 0), .13, color: _gold, alpha: .7);
        }
      case AttackCue.assassinCode:
        final hidden = (flight * 2 - 1).clamp(0.0, 1.0);
        dot(end.translate(.9 * (1 - hidden), -.5), .34 * (1 - impact));
        if (hidden > 0) {
          cut(.4, 1.3 * hidden, width: .07);
          cut(2.0, 1.3 * hidden, width: .07);
        }
      case AttackCue.dragonFang:
        for (final sign in [-1, 1]) {
          for (int i = 0; i < 4; i++) {
            final x = (i - 1.5) * .42;
            final open = 1.5 * (1 - flight) + .1;
            line(
              end.translate(x - .14, sign * (open + .75)),
              end.translate(x, sign * open),
              .15,
              color: i.isEven ? _white : ink,
            );
          }
          arc(end, 1.25, sign * .4, sign * 2.3, .12);
        }
      case AttackCue.timeBomb:
        dot(end, .55, color: _black);
        ring(end, .6, width: .1);
        line(
          end,
          end + Offset.fromDirection(t * _tau - math.pi / 2, .46),
          .08,
          color: _white,
        );
        rays(end, 12, .7, .12, color: _gold);
      case AttackCue.rayTracing:
        for (int i = 0; i < 5; i++) {
          final y = (i - 2) * .62;
          final bounce = Offset(d * .5, y * 1.7);
          final a = (flight * 2).clamp(0.0, 1.0);
          final b = (flight * 2 - 1).clamp(0.0, 1.0);
          final hue = HSVColor.fromAHSV(1, i * 62, .55, 1).toColor();
          line(Offset.zero, bounce * a, .07, color: hue);
          if (b > 0)
            line(bounce, Offset.lerp(bounce, end, b)!, .09, color: hue);
        }
      case AttackCue.mirrorSite:
        line(Offset(d * .5, -1.5), Offset(d * .5, 1.5), .06, color: _white);
        for (final sign in [-1, 1]) {
          shot(flight, sign * .75, spread: -sign * .75, width: .13);
          poly(end.translate(0, sign * .55), 3, .4, spin: sign * t * 3);
        }
      case AttackCue.cascade:
        for (int i = 0; i < 6; i++) {
          if (i > flight * 6) break;
          final p = end.translate((i - 2.5) * .4, (i - 2.5) * .36);
          line(p, p.translate(.4, 0), .13);
          line(p.translate(.4, 0), p.translate(.4, .36), .13);
          dot(p, .1, color: _white);
        }
      case AttackCue.blackout:
        dot(end, 1.7 * flight, color: _black, alpha: .92);
        ring(end, 1.7 * flight, width: .08);
        line(end.translate(0, -.75), end.translate(0, -.1), .15, color: _white);
        arc(end, .62, -math.pi / 2 + .6, _tau - 1.2, .15);
      case AttackCue.plasmaLance:
        final tip = Offset((d + 1.4) * flight, 0);
        beam(Offset.zero, tip, .2);
        for (final sign in [-1, 1]) {
          line(tip, tip.translate(-.8, sign * .46), .14);
          wave(1, 3 * sign.toDouble(), .34);
        }
      case AttackCue.hundredFists:
        for (int i = 0; i < 16; i++) {
          final k = (t * 2.4 - i * .09) % 1;
          if (t * 2.4 < i * .09) continue;
          final p =
              end + Offset.fromDirection(i * 2.4, .25 + (i * 7 % 10) * .1);
          dot(p, .3 * (1 - k), alpha: .9);
          ring(p, .16 + k * .42, width: .05, color: _white);
        }
      case AttackCue.titanKiller:
        final swing = -2.2 + 2.2 * flight;
        final grip = end.translate(-1.5, 1.2);
        final top = grip + Offset.fromDirection(swing + .2, 1.9);
        line(grip, top, .14, color: _white);
        dot(top, .52);
        box(top, .62, .62, color: _gold);
        if (impact > 0) shards(16);
      case AttackCue.blueScreen:
        box(end, 2.5, 1.7, solid: true);
        for (int i = 0; i < 5; i++) {
          line(
            end.translate(-1, -.55 + i * .27),
            end.translate(
              -1 + 1.9 * ((flight * 5 - i).clamp(0, 1)),
              -.55 + i * .27,
            ),
            .07,
            color: _white,
          );
        }
        if (impact > 0) cut(.55, 1.6, width: .08);
      case AttackCue.rootkit:
        for (int i = 0; i < 7; i++) {
          final a = math.pi / 2 + (i - 3) * .38;
          Offset p = end.translate(0, -.9);
          for (int j = 1; j <= 4; j++) {
            if (j > flight * 4.6) break;
            final q =
                p + Offset.fromDirection(a + math.sin(i * 3 + j * 2) * .5, .5);
            line(p, q, .13 - j * .02);
            p = q;
          }
          dot(p, .08, color: _white);
        }
      case AttackCue.shieldBash:
        final p = end * math.sqrt(flight);
        poly(p, 6, .85, spin: math.pi / 6, width: .16);
        poly(p, 6, .52, spin: math.pi / 6, color: _white);
        line(p.translate(-1.4, -.4), p.translate(-.9, -.4), .08);
        line(p.translate(-1.4, .4), p.translate(-.9, .4), .08);
        if (impact > 0) shock(.4 + impact);
      case AttackCue.teraflop:
        for (int x = 0; x < 5; x++) {
          for (int y = 0; y < 5; y++) {
            final on = (x * 5 + y * 3 + (t * 22).floor()) % 4 == 0;
            box(
              end.translate((x - 2) * .42, (y - 2) * .42),
              .32,
              .32,
              solid: on,
              color: on ? _white : ink,
            );
          }
        }
        wave(2, 2.5, .3, pixels: true);
      case AttackCue.skyfall:
        final p = end + const Offset(0, -4.4) * (1 - flight);
        dot(p, .95);
        dot(p, .6, color: _white);
        for (int i = -2; i <= 2; i++) {
          line(p.translate(i * .36, -.7), p.translate(i * .3, -2.9), .13);
        }
        if (impact > 0) {
          shock(.8 + impact * 1.8);
          rays(end, 18, 1 + impact, .8, spin: .1);
        }
      case AttackCue.thousandBlades:
        for (int i = 0; i < 18; i++) {
          final k = ((t - i * .018) * 2.7).clamp(0.0, 1.0);
          final v = Offset.fromDirection(i * _tau / 18 + .1);
          final p = end + v * (2.5 * (1 - k) + .15);
          line(p, p + v * .8, .1, color: i.isEven ? _white : ink);
        }
        ring(end, 1.5, width: .04, alpha: .6);
      case AttackCue.severance:
        line(Offset.zero, Offset(d + 1.5, 0), .05, alpha: .5);
        final gap = impact * .8;
        for (final sign in [-1, 1]) {
          arc(
            end.translate(0, sign * gap),
            1.05,
            sign == 1 ? 0 : math.pi,
            math.pi,
            .16,
          );
        }
        cut(0, 2.2, width: .2);
      case AttackCue.hadesGate:
        for (final sign in [-1, 1]) {
          final x = sign * (.38 + .55 * flight);
          box(end.translate(x, 0), .6, 2.7, solid: true);
          line(
            end.translate(x, -1.1),
            end.translate(x, 1.1),
            .06,
            color: _gold,
          );
        }
        dot(end, .6 * flight, color: _black);
        for (int i = 0; i < 7; i++) {
          final k = (t * 1.6 + i / 7) % 1;
          dot(end.translate(math.sin(i * 5 + t * 6) * .5, -k * 1.7), .13);
        }
      case AttackCue.stormEmperor:
        for (int j = 0; j < 5; j++) {
          Offset p = end.translate((j - 2) * .62, -3);
          for (int i = 1; i <= 6; i++) {
            if (i > flight * 7) break;
            final q = end.translate(
              (j - 2) * .5 * (1 - i / 6) +
                  math.sin(i * 3.1 + j * 2 + (t * 26).floor()) * .34,
              -3 + i * .52,
            );
            beam(p, q, .08);
            p = q;
          }
        }
        ring(end, .5 + impact, width: .1, color: _gold);
      case AttackCue.frostDomain:
        for (int i = 0; i < 6; i++) {
          final v = Offset.fromDirection(i * _tau / 6 + .26);
          final reach = 1.6 * flight;
          line(end, end + v * reach, .12);
          for (final k in [.45, .75]) {
            for (final turn in [-.7, .7]) {
              final a = end + v * reach * k;
              line(
                a,
                a + Offset.fromDirection(v.direction + turn, reach * .28),
                .07,
                color: _white,
              );
            }
          }
        }
      case AttackCue.omegaCode:
        dot(end, 2.1 * flight, color: _black, alpha: .85);
        for (int i = 0; i < 3; i++) {
          arc(
            end,
            .7 + i * .5,
            t * (6 - i * 9) + i,
            4.2,
            .17 - i * .03,
            color: i == 1 ? _gold : ink,
          );
        }
        for (final sign in [-1, 1]) {
          beam(Offset(0, sign * .9), end * flight, .22);
          line(
            end.translate(sign * .3, .55),
            end.translate(sign * .85, .55),
            .16,
            color: _white,
          );
        }
        arc(end, .62, math.pi * .72, math.pi * 1.56, .17, color: _white);
        if (impact > 0) shards(26);
      case AttackCue.bigBang:
        dot(end, .14 + 2.5 * impact, alpha: .45);
        dot(end, .1 + 1.4 * impact, color: _white, alpha: .8);
        for (int i = 0; i < 30; i++) {
          final v = Offset.fromDirection(i * 2.4, (.3 + i % 5 * .22));
          final hue = HSVColor.fromAHSV(1, i * 41 % 360, .5, 1).toColor();
          dot(end + v * (1 - flight + impact * 3), .1, color: hue);
        }
        for (int i = 0; i < 3; i++) {
          ring(end, (impact - i * .16).clamp(0.0, 1.0) * 3.2, width: .12);
        }
      case AttackCue.genesisEngine:
        for (final (i, teeth) in const [12, 9, 7].indexed) {
          final r = 1.5 - i * .46;
          final spin = (i.isEven ? 1 : -1) * t * (3 + i * 2);
          ring(end, r * flight, width: .1, color: i == 1 ? _gold : ink);
          rays(end, teeth, r * flight, .2, spin: spin, width: .13);
        }
        for (int i = 0; i < n; i++) {
          beam(Offset(0, (i - 3) * .4), head, .06);
        }
      case AttackCue.uppercut:
        final fist = end.translate(-.45 + flight * .45, 1.3 - flight * 1.9);
        line(fist.translate(-.2, .85), fist, .3, alpha: .35);
        box(fist, .5, .5, solid: true);
        box(fist, .32, .32, color: _white);
        arc(end, 1.1, math.pi * .75, -math.pi * .9 * flight, .11);
      case AttackCue.windSickle:
        for (int i = 0; i < n; i++) {
          final k = ((t - i * .09) * 2.4).clamp(0.0, 1.0);
          if (k <= 0 || k >= 1) continue;
          final p = Offset(d * k, (i - 1.5) * .55 * (1 - k));
          arc(p, .55, -1.25 + i * .2, 2.5, .14);
          arc(p.translate(-.17, 0), .55, -1 + i * .2, 2, .06, color: _white);
        }
      case AttackCue.comboBreak:
        for (final sign in [-1, 1]) {
          for (int i = 0; i < 3; i++) {
            c.drawOval(
              Rect.fromCenter(
                center: end.translate(
                  sign * (.28 + i * .42 + impact * .75),
                  sign * impact * (i + 1) * .32,
                ),
                width: .52,
                height: i.isEven ? .36 : .16,
              ),
              brush(i == 0 ? _white : ink, .1, 1),
            );
          }
        }
        cut(-1.2, 1.3, width: .1);
        if (impact > 0) shards(10);
      case AttackCue.syncAttack:
        for (final sign in [-1, 1]) {
          final p = Offset(d * flight, sign * apex * 1.2);
          beam(Offset(d * flight * .6, sign * apex * 1.1), p, .12);
          ring(p, .3, color: _white);
        }
        for (int i = 0; i < 3; i++) {
          arc(
            end,
            .5 + i * .32,
            t * 8 * (i.isEven ? 1 : -1),
            _tau * .8 * flight,
            .08,
            color: i == 1 ? _white : ink,
          );
        }
      case AttackCue.stardust:
        for (int i = 0; i < 14; i++) {
          final k = ((t - i * .045) * 2.3).clamp(0.0, 1.0);
          if (k <= 0 || k >= 1) continue;
          final p =
              end +
              Offset(math.sin(i * 2.4) * 1.1, math.cos(i * 1.7) * .5) +
              const Offset(-1.9, -2.3) * (1 - k);
          line(p + const Offset(-.6, -.73) * (1 - k), p, .06, alpha: .6);
          rays(p, 4, 0, .24, spin: i + t * 3, color: i % 3 == 0 ? _gold : ink);
          dot(p, .07, color: _white);
        }
      case AttackCue.comboBurst:
        for (int i = 0; i < 12; i++) {
          final v = Offset.fromDirection(i * 2.4, 2.4 * (1 - flight) + .2);
          beam(end + v * 1.25, end + v, .09, color: i.isEven ? ink : _gold);
        }
        if (impact > 0) {
          dot(end, .4 + impact * 1.8, alpha: .4);
          dot(end, .2 + impact, color: _white, alpha: .7);
          shock(1 + impact * 1.6);
          shards(24);
        }
      case AttackCue.rhythmHack:
        for (int i = 0; i < 12; i++) {
          if (i > flight * 12) break;
          final x = d * (i + .5) / 12;
          final h = .15 + math.sin(i * 1.9 + t * 22).abs() * .55;
          line(
            Offset(x, -h),
            Offset(x, h),
            .14,
            color: i % 4 == 0 ? _white : ink,
          );
        }
        box(end, 1.3 * flight, 1.3 * flight);
      case AttackCue.feedback:
        for (int i = 0; i < 6; i++) {
          final k = (t * 1.8 + i / 6) % 1;
          arc(
            Offset(d * k * .8, 0),
            .35 + k * .9,
            -.9,
            1.8,
            .1,
            color: i.isOdd ? _white : ink,
          );
        }
        ring(end, .5 + math.sin(t * 40).abs() * .3, width: .1);
      case AttackCue.beatCrash:
        for (int i = 0; i < 4; i++) {
          ring(end, (1.7 - i * .36) * flight, width: i == 0 ? .15 : .06);
        }
        dot(end, .36 * flight, color: _white);
        dot(end, .13, color: _black);
        for (int i = 0; i < n; i++) {
          final k = ((t - i * .05) * 2.4).clamp(0.0, 1.0);
          if (k <= 0 || k >= 1) continue;
          box(
            end * k,
            .16,
            .4 + 1.5 * (1 - k),
            solid: true,
            color: i.isEven ? ink : _gold,
          );
        }
        if (impact > 0) {
          shock(1 + impact * 1.4);
          shards(20);
        }
      // 補助: these gather on the own ship, so [end] is the ship itself.
      case AttackCue.followUp:
        for (int i = 0; i < 2; i++) {
          final x = -.9 + t * 1.8 + i * .5;
          line(Offset(x - .3, -.45), Offset(x, 0), .13);
          line(Offset(x, 0), Offset(x - .3, .45), .13);
        }
      case AttackCue.shader:
        for (int i = 0; i < 6; i++) {
          final hue = HSVColor.fromAHSV(1, 180 + i * 28, .6, 1).toColor();
          final y = (i - 2.5) * .3;
          line(Offset(-.8, y), Offset(-.8 + 1.6 * flight, y), .2, color: hue);
        }
      case AttackCue.macro:
        for (int i = 0; i < 4; i++) {
          final a = i * _tau / 4 + math.pi / 4;
          ring(Offset.fromDirection(a, .78), .3 * flight, width: .1);
        }
        box(end, .62, .62);
      case AttackCue.barrierCode:
        for (int i = 0; i < 6; i++) {
          final p = Offset.fromDirection(i * _tau / 6, 1.05);
          poly(p, 6, .46 * flight, spin: math.pi / 6);
        }
      case AttackCue.interleave:
        for (int i = -7; i <= 7; i++) {
          final x = i * .15;
          final y = math.sin(i * .9 + t * 12) * .55;
          dot(Offset(x, y), .1);
          dot(Offset(x, -y), .1, color: _white);
        }
      case AttackCue.flashMemory:
        box(end, 1.3, .7, solid: true);
        for (int i = 0; i < 4; i++) {
          line(
            Offset(-.4 + i * .27, .35),
            Offset(-.4 + i * .27, .7),
            .1,
            color: _gold,
          );
        }
        if (flight < 1) ring(end, 1.5 * flight, color: _white);
      case AttackCue.trigger:
        ring(end, .75);
        rays(end, 4, .6, .5 * (1 - flight) + .1, width: .11);
        dot(end, .32 * flight, color: _white);
      case AttackCue.fortress:
        for (int i = 0; i < 5; i++) {
          final x = (i - 2) * .48;
          box(
            Offset(x, .5 - flight * .5),
            .4,
            .4 + (i.isEven ? .5 : 0),
            solid: true,
          );
        }
        arc(end, 1.3, math.pi, math.pi, .13, color: _white);
      case AttackCue.qubit:
        for (int i = 0; i < 3; i++) {
          c.save();
          c.rotate(i * math.pi / 3 + t * 2);
          c.drawOval(
            Rect.fromCenter(center: Offset.zero, width: 2.4, height: .8),
            brush(ink, .07, 1),
          );
          dot(
            Offset(1.2 * math.cos(t * 11 + i), .4 * math.sin(t * 11 + i)),
            .13,
            color: _white,
          );
          c.restore();
        }
      case AttackCue.neuralNet:
        for (int i = 0; i < 9; i++) {
          final a = Offset.fromDirection(i * 2.4, .4 + i * .1);
          for (int j = i + 1; j < 9; j += 2) {
            final b = Offset.fromDirection(j * 2.4, .4 + j * .1);
            line(a, Offset.lerp(a, b, flight)!, .035, alpha: .8);
          }
          dot(a, .11, color: i % 3 == 0 ? _white : ink);
        }
      case AttackCue.parallelWorld:
        for (int i = 0; i < 4; i++) {
          box(
            Offset((i - 1.5) * .42 * flight, (i - 1.5) * -.3 * flight),
            1,
            1,
            color: i == 0 ? _white : ink,
          );
        }
      case AttackCue.timeLeap:
        ring(end, 1.1, width: .09);
        rays(end, 12, .92, .14, color: _white);
        line(end, Offset.fromDirection(-t * 14, .8), .09);
        line(end, Offset.fromDirection(-t * 5, .5), .13, color: _white);
      case AttackCue.zeroLatency:
        for (int i = -3; i <= 3; i++) {
          final x = -1.6 + 3.2 * flight - (i.abs() * .2);
          line(Offset(x - 1.1, i * .24), Offset(x, i * .24), .06);
        }
      case AttackCue.spacetimePress:
        for (final sign in [-1, 1]) {
          for (int i = 0; i < 3; i++) {
            final y = sign * (1.5 - flight * 1.2 + i * .22);
            line(Offset(-1.2 + i * .25, y), Offset(1.2 - i * .25, y), .12);
          }
        }
        for (int i = 0; i < 3; i++) {
          ring(Offset((i - 1) * .7 * flight, 0), .24, color: _white);
        }
      case AttackCue.godspeed:
        for (int i = 0; i < 12; i++) {
          final a = i * _tau / 12;
          final k = (t * 3 + i * .31) % 1;
          beam(
            Offset.fromDirection(a, .3 + k),
            Offset.fromDirection(a + .22, .7 + k),
            .07,
          );
        }
        poly(end, 4, .36, spin: t * 9, color: _gold);
      case AttackCue.coreOfAll:
        for (int i = 0; i < 8; i++) {
          final hue = HSVColor.fromAHSV(1, i * 45, .5, 1).toColor();
          final p = Offset.fromDirection(
            i * _tau / 8 + t * 5,
            1.7 * (1 - flight) + .5,
          );
          dot(p, .19, color: hue);
          line(p, end, .05, color: hue, alpha: .7);
        }
        dot(end, .2 + .45 * flight, color: _white);
        ring(end, 1 + impact * 1.6, width: .13);
        ring(end, .8 + impact, width: .06, color: _gold);
      case AttackCue.countUp:
        final y = .5 - flight;
        line(Offset(-.42, y), Offset(.42, y), .2);
        line(Offset(0, y - .42), Offset(0, y + .42), .2);
      case AttackCue.tempoUp:
        for (final sign in [-1, 1]) {
          line(Offset(sign * .62, .8), Offset(sign * .2, -.9), .1);
        }
        line(const Offset(-.62, .8), const Offset(.62, .8), .1);
        final arm = Offset(math.sin(t * 16) * .9, -.8);
        line(const Offset(0, .7), arm, .11, color: _white);
        dot(Offset.lerp(const Offset(0, .7), arm, .62)!, .15);
      case AttackCue.comboKeep:
        for (final sign in [-1, 1]) {
          final x = sign * (1.6 - flight * .65);
          line(Offset(x, -.8), Offset(x, .8), .13);
          for (final y in [-.8, .8]) {
            line(Offset(x, y), Offset(x - sign * .36, y), .13);
          }
        }
        dot(end, .22, color: _white);
      case AttackCue.comboDrive:
        poly(end, 8, .8, spin: t * 8, width: .13);
        rays(end, 8, .8, .24, spin: t * 8, width: .16);
        poly(end, 3, .42, spin: -t * 8, color: _white);
      case AttackCue.comboCharge:
        box(end, 1.9, .95);
        box(const Offset(1.05, 0), .2, .42, solid: true);
        for (int i = 0; i < 5; i++) {
          if (i > flight * 5) break;
          box(
            Offset(-.7 + i * .35, 0),
            .25,
            .65,
            solid: true,
            color: i == 4 ? _white : ink,
          );
        }
      case AttackCue.fever:
        for (int i = 0; i < 10; i++) {
          final hue = (i * 36 + t * 360) % 360;
          final v = Offset.fromDirection(i * _tau / 10 + t * 3);
          line(
            v * .6,
            v * (1 + flight * .9),
            .13,
            color: HSVColor.fromAHSV(1, hue, .6, 1).toColor(),
          );
        }
        dot(end, .52, color: _white, alpha: .85);
        for (int i = -1; i <= 1; i++) {
          line(Offset(-.45, i * .24), Offset(.45, i * .24), .05);
          line(Offset(i * .24, -.45), Offset(i * .24, .45), .05);
        }
      case AttackCue.comboInject:
        final x = -2.2 + flight * 1.3;
        final push = .55 * (1 - flight);
        box(Offset(x, 0), 1.2, .55);
        box(Offset(x + .25, 0), .6, .4, solid: true);
        line(Offset(x + .6, 0), Offset(x + 1.2, 0), .08, color: _white);
        line(Offset(x - .6 - push, 0), Offset(x - .6, 0), .1);
        line(Offset(x - .6 - push, -.27), Offset(x - .6 - push, .27), .11);
        for (int i = 0; i < 3; i++) {
          ring(
            end,
            (impact - i * .18).clamp(0.0, 1.0) * 1.9,
            width: .1,
            color: i.isOdd ? _white : ink,
          );
        }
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
    if (tier >= Rarity.zr.index)
      ring(end, radius * 1.52, width: .13, color: _white, alpha: .58);
    if (tier >= Rarity.ur.index) {
      for (int i = 0; i < 9; i++) {
        final hue = HSVColor.fromAHSV(1, i * 40, .55, 1).toColor();
        final v = Offset.fromDirection(i * _tau / 9 - t * 2);
        line(end + v * radius * 1.6, end + v * radius * 1.95, .1, color: hue);
      }
    }
  }
}
