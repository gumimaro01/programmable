import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../battle/balance.dart';

/// How grand a boss's disruption attack (妨害スキル) looks. Normal enemies
/// never attack; mid-bosses fire a volley, big bosses add a charged beam
/// and homing shots, and the B1000 boss adds a gold rune circle, a helix
/// beam and a screen-wide blast.
enum EnemyAttackTier {
  /// 中ボス.
  enemy,

  /// 大ボス.
  boss,

  /// The B1000 boss.
  finale,
}

EnemyAttackTier enemyAttackTierFor(int floor) {
  if (floor >= maxFloor) return EnemyAttackTier.finale;
  return rankForFloor(floor) == EnemyRank.boss
      ? EnemyAttackTier.boss
      : EnemyAttackTier.enemy;
}

/// Real-time seconds one attack takes to play out; grander tiers take
/// longer. All of them end well before the boss's next skill.
double enemyAttackSeconds(EnemyAttackTier tier) => switch (tier) {
  EnemyAttackTier.enemy => .75,
  EnemyAttackTier.boss => 1.05,
  EnemyAttackTier.finale => 1.5,
};

/// Main colour of an attack: icy for フリーズ, violet for クロックダウン,
/// amber for ロールバック and red for データ破損.
Color enemyAttackColor(DisruptSkill? skill) => switch (skill) {
  DisruptSkill.freeze => const Color(0xff8ff3ff),
  DisruptSkill.clockDown => const Color(0xffc490ff),
  DisruptSkill.rollback => const Color(0xffffb347),
  DisruptSkill.corrupt || null => const Color(0xffff4e80),
};

const _gold = Color(0xffffce68);
const _white = Colors.white;
const _tau = math.pi * 2;

/// One boss attack in flight: it charges at [from] (the boss), flies to
/// [to] (the player's ship) and bursts there, or on the shield when
/// [blocked]. [k] runs 0 → 1 over [enemyAttackSeconds].
class EnemyAttackFx {
  EnemyAttackFx({
    required this.canvas,
    required this.size,
    required this.from,
    required this.to,
    required this.r,
    required this.k,
    required this.tier,
    required this.time,
    this.skill,
    this.blocked = false,
    this.shieldRadius = 0,
  }) : ink = enemyAttackColor(skill);

  final Canvas canvas;
  final Size size;
  final Offset from, to;
  final double r, k, time, shieldRadius;
  final EnemyAttackTier tier;
  final DisruptSkill? skill;
  final bool blocked;
  final Color ink;

  int get level => tier.index;
  bool get finale => tier == EnemyAttackTier.finale;

  double get _chargeEnd => const [.2, .26, .32][level];
  double get _flightEnd => const [.52, .56, .6][level];
  double get charge => (k / _chargeEnd).clamp(0.0, 1.0);
  double get flight =>
      ((k - _chargeEnd) / (_flightEnd - _chargeEnd)).clamp(0.0, 1.0);
  double get impact => ((k - _flightEnd) / (1 - _flightEnd)).clamp(0.0, 1.0);

  /// Where the shots land: on the ship, or on the shield's rim.
  Offset get hitAt {
    if (!blocked || shieldRadius <= 0) return to;
    final d = from - to;
    return to + d / d.distance * shieldRadius;
  }

  /// How far the whole arena shakes from the blow at this moment.
  Offset get shake {
    if (k <= _flightEnd || k >= 1) return Offset.zero;
    final strength = const [.025, .06, .11][level] * r * (1 - impact);
    final calm = blocked ? .5 : 1.0;
    return Offset(
      math.sin(time * 73) * strength * calm,
      math.cos(time * 57) * strength * .7 * calm,
    );
  }

  final _pen = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final _fill = Paint();

  Paint _stroke(Color color, double width, double alpha) => _pen
    ..strokeWidth = width
    ..color = color.withValues(alpha: alpha.clamp(0.0, 1.0));
  Paint _solid(Color color, double alpha) =>
      _fill..color = color.withValues(alpha: alpha.clamp(0.0, 1.0));

  void _glow(Offset p, double radius, Color color, double alpha) {
    if (radius <= 0 || alpha <= 0) return;
    canvas.drawCircle(
      p,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: alpha.clamp(0.0, 1.0)),
            color.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: p, radius: radius)),
    );
  }

  void _beam(Offset a, Offset b, double width, Color color, double alpha) {
    canvas.drawLine(a, b, _stroke(color, width * 2.4, .2 * alpha));
    canvas.drawLine(a, b, _stroke(color, width, alpha));
    canvas.drawLine(a, b, _stroke(_white, width * .34, alpha));
  }

  /// A cheap pseudo-random number in 0..1 for spark [i].
  static double _rand(int i, int salt) =>
      ((math.sin(i * 12.9898 + salt * 78.233) * 43758.5453) % 1).abs();

  void paint() {
    if (k <= 0 || k >= 1 || r <= 0) return;
    if (finale) _dim();
    _charge();
    _flight();
    _impact();
  }

  /// B1000: the arena darkens while it charges.
  void _dim() {
    final dark = k < _flightEnd
        ? charge * .3
        : .3 * (1 - impact).clamp(0.0, 1.0);
    if (dark <= 0) return;
    canvas.drawRect(
      (Offset.zero & size).inflate(r),
      _solid(Colors.black, dark),
    );
  }

  void _charge() {
    // The charge glow lingers a little into the flight, then goes.
    final alive = k < _chargeEnd ? 1.0 : 1 - flight * 2;
    if (alive <= 0) return;
    final grow = Curves.easeIn.transform(charge);
    final reach = r * (1.2 + level * .35);

    if (finale) _runeCircle(grow, alive);

    _glow(from, r * (.35 + .45 * grow + level * .25), ink, .8 * alive);
    if (level > 0) _glow(from, r * .3 * grow, _white, .9 * alive);

    // A ring closes in on the muzzle.
    canvas.drawCircle(
      from,
      reach * (1 - grow * .85),
      _stroke(ink, 1.5 + level, .8 * alive * grow),
    );

    // Particles stream in toward the muzzle.
    final count = const [8, 12, 18][level];
    for (var i = 0; i < count; i++) {
      final phase = (charge * 1.6 + _rand(i, 1)) % 1;
      final angle = _tau * i / count + time * (level.isEven ? 1.5 : -1.5);
      final dist = reach * (1 - phase);
      final p = from + Offset.fromDirection(angle, dist);
      final tail = from + Offset.fromDirection(angle, dist + r * .18);
      canvas.drawLine(
        p,
        tail,
        _stroke(i.isEven ? ink : _white, 1.4, alive * phase),
      );
    }

    if (level == 0) return;
    // Bosses lock on: a flickering sight line and brackets on the ship.
    final flicker = .35 + .25 * math.sin(time * 42);
    canvas.drawLine(from, to, _stroke(ink, 1, flicker * alive));
    final lock = r * (1.4 - .7 * grow);
    for (var i = 0; i < 4; i++) {
      final angle = i * math.pi / 2 + math.pi / 4 + grow * math.pi / 2;
      final corner = to + Offset.fromDirection(angle, lock);
      final along = Offset.fromDirection(angle + math.pi * .75, r * .28);
      final across = Offset.fromDirection(angle - math.pi * .75, r * .28);
      final pen = _stroke(finale ? _gold : ink, 2, alive);
      canvas.drawLine(corner, corner + along, pen);
      canvas.drawLine(corner, corner + across, pen);
    }
  }

  /// B1000: a gold rune circle turns around the boss while it charges.
  void _runeCircle(double grow, double alive) {
    final size = r * 2.1 * (.6 + .4 * grow);
    final alpha = alive * grow;
    canvas.drawCircle(from, size, _stroke(_gold, 2, alpha));
    canvas.drawCircle(from, size * .82, _stroke(ink, 1.4, alpha * .8));
    for (var i = 0; i < 24; i++) {
      final angle = _tau * i / 24 + time * .9;
      final p = from + Offset.fromDirection(angle, size);
      canvas.drawLine(
        p,
        from + Offset.fromDirection(angle, size * (i.isEven ? .9 : .94)),
        _stroke(_gold, 1.6, alpha),
      );
    }
    // Two triangles turning against each other form a star.
    for (var t = 0; t < 2; t++) {
      final spin = t == 0 ? -time * 1.3 : time * 1.3 + math.pi;
      final path = Path();
      for (var i = 0; i < 3; i++) {
        final p = from + Offset.fromDirection(spin + _tau * i / 3, size * .8);
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      path.close();
      canvas.drawPath(path, _stroke(t == 0 ? _gold : ink, 1.5, alpha * .9));
    }
    // Data bits orbit on the rim.
    for (var i = 0; i < 12; i++) {
      final angle = _tau * i / 12 - time * 2.2;
      final p = from + Offset.fromDirection(angle, size * 1.12);
      canvas.drawRect(
        Rect.fromCenter(center: p, width: r * .09, height: r * .09),
        _solid(i.isEven ? _gold : _white, alpha),
      );
    }
  }

  void _flight() {
    if (k < _chargeEnd) return;
    final travel = Curves.easeIn.transform(flight);
    final target = hitAt;
    if (level > 0) {
      // A beam stretches out and thins away after it lands.
      final head = Offset.lerp(from, target, Curves.easeOut.transform(flight))!;
      final fade = 1 - impact;
      final width = r * (finale ? .34 : .2) * (.4 + .6 * fade);
      if (fade > 0) {
        if (finale) {
          _beam(from, head, width * 1.5, _gold, .55 * fade);
          _helix(from, head, width * 1.8, fade);
        }
        _beam(from, head, width, ink, fade);
        _glow(head, width * 3, _white, .7 * fade);
      }
    }

    // A volley of rounds; bosses' shots curve in from above and below.
    final count = const [5, 7, 10][level];
    final spread = r * const [.7, .8, 1.0][level];
    for (var i = 0; i < count; i++) {
      final delay = i * .055;
      final q = ((travel - delay) / (1 - delay * 1.2)).clamp(0.0, 1.0);
      if (q <= 0 || q >= 1) continue;
      final side = i.isEven ? 1.0 : -1.0;
      final lift = (i - (count - 1) / 2) * spread / count * 2;
      final control = Offset.lerp(
        from,
        target,
        .45,
      )!.translate(0, level == 0 ? lift : side * spread * (1 + _rand(i, 2)));
      Offset at(double u) {
        final p0 = from + Offset(0, level == 0 ? lift * .4 : 0);
        return p0 * ((1 - u) * (1 - u)) +
            control * (2 * u * (1 - u)) +
            target * (u * u);
      }

      final p = at(q);
      for (var j = 1; j <= 4; j++) {
        final back = at(math.max(0, q - j * .04));
        canvas.drawCircle(back, r * (.07 - j * .012), _solid(ink, .5 - j * .1));
      }
      final color = finale && i % 3 == 0 ? _gold : ink;
      _glow(p, r * (.22 + level * .05), color, .6);
      canvas.drawCircle(p, r * (.085 + level * .015), _solid(color, 1));
      canvas.drawCircle(p, r * .04, _solid(_white, 1));
    }
  }

  /// B1000: two strands wind around the beam.
  void _helix(Offset a, Offset b, double width, double alpha) {
    final d = b - a;
    final length = d.distance;
    if (length < 1) return;
    final dir = d / length;
    final normal = Offset(-dir.dy, dir.dx);
    for (var strand = 0; strand < 2; strand++) {
      final path = Path()..moveTo(a.dx, a.dy);
      const steps = 40;
      for (var i = 1; i <= steps; i++) {
        final u = i / steps;
        final wave = math.sin(u * 6 * math.pi - time * 24 + strand * math.pi);
        final p = a + dir * (length * u) + normal * (wave * width * 1.1);
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, _stroke(strand == 0 ? _gold : _white, 1.6, alpha));
    }
  }

  void _impact() {
    if (k < _flightEnd) return;
    final e = Curves.easeOut.transform(impact);
    final fade = 1 - impact;
    final at = hitAt;

    // A flash over the arena: tinted for bosses, white then gold for B1000.
    if (level > 0) {
      final flash = (1 - impact * 3).clamp(0.0, 1.0);
      if (flash > 0) {
        final rect = (Offset.zero & size).inflate(r);
        canvas.drawRect(rect, _solid(finale ? _white : ink, flash * .22));
        if (finale) canvas.drawRect(rect, _solid(_gold, flash * .18));
      }
    }

    _glow(at, r * (.8 + level * .5) * (.5 + e), _white, .75 * fade);

    final rings = level + 1;
    for (var i = 0; i < rings; i++) {
      final lag = i * .12;
      final g = ((impact - lag) / (1 - lag)).clamp(0.0, 1.0);
      if (g <= 0) continue;
      final color = [ink, _white, _gold][i];
      canvas.drawCircle(
        at,
        r * (.2 + (1.1 + level * .55) * Curves.easeOut.transform(g)),
        _stroke(color, (2 + level * 1.5) * (1 - g) + .8, 1 - g),
      );
    }

    // Long light rays turn out from the B1000 boss's blow.
    if (finale) {
      for (var i = 0; i < 10; i++) {
        final angle = _tau * i / 10 + impact * .8;
        final inner = r * .3 * (1 + e);
        final outer = r * (1 + 2.4 * e) * (i.isEven ? 1 : .7);
        canvas.drawLine(
          at + Offset.fromDirection(angle, inner),
          at + Offset.fromDirection(angle, outer),
          _stroke(i.isEven ? _gold : ink, 2.5 * fade + .5, fade * .8),
        );
      }
    }

    // Sparks fly out.
    final sparks = const [12, 18, 28][level];
    for (var i = 0; i < sparks; i++) {
      final angle = _tau * _rand(i, 3);
      final speed = .6 + _rand(i, 4) * (1 + level * .5);
      final p = at + Offset.fromDirection(angle, r * speed * e * 1.2);
      final len = r * .14 * fade;
      final color = i % 3 == 0 ? _white : (finale && i % 3 == 1 ? _gold : ink);
      canvas.drawLine(
        p,
        p + Offset.fromDirection(angle, len),
        _stroke(color, 1.6 + level * .4, fade),
      );
    }

    if (blocked) {
      _shieldHit(at, e, fade);
    } else {
      _skillMark(e, fade);
    }
    if (level > 0) _glitch(fade);
  }

  /// The shield takes the blow: hexagon cells light up where it lands.
  void _shieldHit(Offset at, double e, double fade) {
    for (var i = 0; i < 6; i++) {
      final angle = _tau * i / 6;
      final c = at + Offset.fromDirection(angle, r * .32 * (1 + e * .4));
      _hexagon(c, r * .17, _stroke(const Color(0xffb7fcff), 1.6, fade));
    }
    _hexagon(at, r * .2, _stroke(_white, 2, fade));
  }

  void _hexagon(Offset c, double size, Paint paint) {
    final path = Path();
    for (var i = 0; i < 6; i++) {
      final p = c + Offset.fromDirection(_tau * i / 6, size);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(path..close(), paint);
  }

  /// What the skill does, drawn on the ship: ice shards (フリーズ), a clock
  /// running backwards (クロックダウン), arrows turning back (ロールバック) or broken data
  /// blocks (データ破損).
  void _skillMark(double e, double fade) {
    final scale = 1 + level * .3;
    switch (skill) {
      case DisruptSkill.freeze:
        for (var i = 0; i < 6; i++) {
          final angle = _tau * i / 6 + math.pi / 6;
          final tip = to + Offset.fromDirection(angle, r * .75 * scale * e);
          final base = to + Offset.fromDirection(angle, r * .25 * scale * e);
          final side = Offset.fromDirection(angle + math.pi / 2, r * .07);
          final path = Path()
            ..moveTo(tip.dx, tip.dy)
            ..lineTo(base.dx + side.dx, base.dy + side.dy)
            ..lineTo(base.dx - side.dx, base.dy - side.dy)
            ..close();
          canvas.drawPath(path, _solid(ink, .75 * fade));
          canvas.drawPath(path, _stroke(_white, 1, fade));
        }
      case DisruptSkill.clockDown:
        final dial = r * .62 * scale;
        canvas.drawCircle(to, dial, _stroke(ink, 2, fade));
        for (var i = 0; i < 12; i++) {
          final angle = _tau * i / 12;
          canvas.drawLine(
            to + Offset.fromDirection(angle, dial * .82),
            to + Offset.fromDirection(angle, dial),
            _stroke(_white, 1.2, fade),
          );
        }
        // The hands spin backwards.
        canvas.drawLine(
          to,
          to + Offset.fromDirection(-math.pi / 2 - e * _tau * 1.5, dial * .8),
          _stroke(_white, 2, fade),
        );
        canvas.drawLine(
          to,
          to + Offset.fromDirection(-math.pi / 2 - e * _tau * .2, dial * .5),
          _stroke(ink, 2.5, fade),
        );
      case DisruptSkill.rollback:
        // Arrows running back around the ship, undoing what was saved up.
        final ring = r * .62 * scale;
        final box = Rect.fromCircle(center: to, radius: ring);
        for (var i = 0; i < 3; i++) {
          final start = _tau * i / 3 - e * _tau;
          canvas.drawArc(box, start, _tau * .24, false, _stroke(ink, 3, fade));
          final tip = to + Offset.fromDirection(start, ring);
          for (final turn in [-.55, .55]) {
            canvas.drawLine(
              tip,
              tip +
                  Offset.fromDirection(
                    start + math.pi / 2 + turn,
                    r * .22 * scale,
                  ),
              _stroke(_white, 2, fade),
            );
          }
        }
      case DisruptSkill.corrupt || null:
        for (var i = 0; i < 8 + level * 4; i++) {
          final p =
              to +
              Offset(
                    (_rand(i, 5) - .5) * r * 1.6 * scale,
                    (_rand(i, 6) - .5) * r * 1.2 * scale,
                  ) *
                  (.5 + e * .5);
          final w = r * (.08 + _rand(i, 7) * .2);
          canvas.drawRect(
            Rect.fromCenter(center: p, width: w, height: r * .07),
            _solid(i.isEven ? ink : _white, fade * .9),
          );
        }
    }
  }

  /// Bosses: torn scanlines flicker across the arena after the blow.
  void _glitch(double fade) {
    if (fade < .4) return;
    final bars = finale ? 8 : 4;
    final beat = (time * 18).floor();
    for (var i = 0; i < bars; i++) {
      final y = _rand(i, beat) * size.height;
      final x = (_rand(i, beat + 1) - .3) * size.width;
      canvas.drawRect(
        Rect.fromLTWH(x, y, size.width * (.2 + _rand(i, 9) * .5), r * .06),
        _solid(i.isEven ? ink : (finale ? _gold : _white), (fade - .4) * .6),
      );
    }
  }
}
