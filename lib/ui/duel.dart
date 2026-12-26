import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../battle/balance.dart';
import '../battle/blocks.dart';
import 'arena_scenery.dart';
import 'attack_fx.dart';
import 'cyber_space.dart';
import 'enemy_attack_fx.dart';
import 'enemy_painter.dart';
import 'finale.dart';
import 'theme.dart';
import '../l10n/l10n.dart';
import '../l10n/numbers.dart';

/// How much bigger the B1000 boss is drawn than the other bosses.
const double finalBossScale = 1.32;

/// Transient effects use real time so fast-forward does not skip the hit.
class Duel extends StatelessWidget {
  const Duel({
    super.key,
    required this.floor,
    this.tower = Tower.front,
    required this.shields,
    required this.attacks,
    this.defeated = 0,
    this.burst = 0,
    required this.rank,
    required this.time,
    required this.hit,
    required this.damage,
    this.hits = 1,
    required this.chip,
    required this.pulse,
    required this.counter,
    this.counterSkill,
    this.counterBlocked = false,
    this.dissolve,
    this.ripples = const [],
    this.travel,
    this.entrance,
    this.finale,
  });

  /// Seconds since the B1000 boss was destroyed, while the finale plays
  /// ([finaleSeconds]); null otherwise. The boss fades out slowly, the
  /// control core it held is left glowing, the ship flies up to it and
  /// draws it in. The battle screen whites out over the end.
  final double? finale;

  /// The B1000 boss rising in after the ship arrives: 0 just arrived, 1 in
  /// place; null otherwise. It grows out of the dark, shaking, and wakes
  /// with a gold shockwave.
  final double? entrance;

  /// Moving on to the next floor after a win: 0 just set off, 1 arrived;
  /// null otherwise. The scenery streams to the left, the ship surges
  /// ahead and the next enemy comes in from the right.
  final double? travel;

  /// A destroyed boss fading out: 0 just beaten, 1 gone; null otherwise.
  /// It shakes harder and fainter as it goes, with no beam or flash.
  final double? dissolve;

  /// Seconds since each of the destroyed boss's blasts: one ring each,
  /// spreading out from around the boss and fading.
  final List<double> ripples;
  final int defeated;
  final double burst;
  final int floor, damage, hits, shields;

  /// The side [floor] is on; it decides the floor that is drawn.
  final Tower tower;
  final List<AttackFx> attacks;
  final EnemyRank rank;
  final BlockType? chip;
  final double time, hit, pulse, counter;

  /// The skill behind the boss's attack ([counter]), which sets its colour
  /// and what it leaves on the ship, and whether a shield took it.
  final DisruptSkill? counterSkill;
  final bool counterBlocked;
  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final scene = tower.sceneFloor(floor);
    final beaten = tower.sceneFloor(defeated);
    final sector = arenaDepthFor(
      travel != null && travel! < .5 && defeated > 0 ? beaten : scene,
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            key: const Key('duel'),
            painter: _Arena(
              context.pal,
              scene,
              rank,
              still ? 0 : time,
              still ? 0 : hit,
              still ? 0 : pulse,
              still ? 0 : counter,
              counterSkill,
              counterBlocked,
              chip,
              shields,
              still ? const [] : attacks,
              beaten,
              still ? 0 : burst,
              dissolve,
              still ? const [] : ripples,
              still ? null : travel,
              still ? null : entrance,
              still ? null : finale,
            ),
          ),
          Positioned(
            left: 80,
            right: 80,
            top: 4,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xcc020818),
                    border: Border(bottom: BorderSide(color: sector.light)),
                  ),
                  child: Text(
                    '${(sector.scene.index + 1).toString().padLeft(2, "0")}  /  ${sector.name}',
                    style: TextStyle(
                      fontSize: 11,
                      letterSpacing: 1,
                      color: sector.light,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const Positioned(
            top: 6,
            left: 10,
            child: Text(
              'PLAYER',
              style: TextStyle(fontSize: 10, letterSpacing: 2, color: aqua),
            ),
          ),
          Positioned(
            top: 6,
            right: 10,
            child: Text(
              // While moving on, the floor just beaten: the next one shows
              // on arrival.
              'NODE ${(travel != null && defeated > 0 ? defeated : floor).toString().padLeft(4, "0")}',
              style: const TextStyle(
                fontSize: 10,
                letterSpacing: 1,
                color: Color(0xffff899f),
              ),
            ),
          ),
          if (finale case final t? when finaleRecover(t) > .5)
            Align(
              alignment: const Alignment(0, .72),
              child: Opacity(
                opacity: ((finaleRecover(t) - .5) / .2).clamp(0.0, 1.0),
                child: Text(
                  tr('中枢制御核  回収', 'Core recovered'),
                  key: Key('core-recovered'),
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    letterSpacing: 4,
                    fontWeight: FontWeight.bold,
                    shadows: [Shadow(color: coreGold, blurRadius: 12)],
                  ),
                ),
              ),
            ),
          if (hit > 0)
            Align(
              alignment: Alignment(.68, still ? -.54 : -.4 - (1 - hit) * .39),
              child: Opacity(
                opacity: math.min(1, hit * 3),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '−${shortNumber(damage)}',
                      key: const Key('hit-value'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        shadows: [Shadow(color: Colors.black, blurRadius: 5)],
                      ),
                    ),
                    if (hits > 1)
                      Text(
                        '${withCommas(hits)} HIT',
                        key: const Key('hit-count'),
                        style: const TextStyle(
                          color: Color(0xffffe08a),
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1,
                          shadows: [Shadow(color: Colors.black, blurRadius: 5)],
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Arena extends CustomPainter {
  const _Arena(
    this.palette,
    this.floor,
    this.rank,
    this.time,
    this.hit,
    this.pulse,
    this.counter,
    this.counterSkill,
    this.counterBlocked,
    this.chip,
    this.shields,
    this.attacks,
    this.defeated,
    this.burst,
    this.dissolve,
    this.ripples,
    this.travel,
    this.entrance,
    this.finale,
  );
  final AppPalette palette;
  final double? finale;
  final double? travel;
  final double? entrance;
  final double? dissolve;
  final List<double> ripples;
  final int defeated;
  final double burst;
  final int floor, shields;
  final List<AttackFx> attacks;
  final EnemyRank rank;
  final double time, hit, pulse, counter;
  final DisruptSkill? counterSkill;
  final bool counterBlocked;
  final BlockType? chip;
  @override
  void paint(Canvas c, Size s) {
    if (s.isEmpty) return;
    final w = s.width, h = s.height, mid = h * .52;
    final going = travel == null
        ? 0.0
        : Curves.easeInOut.transform(travel!.clamp(0.0, 1.0));
    paintDive(c, s, floor, travel == null ? 0 : defeated, time, going);
    final pen = Paint()..style = PaintingStyle.stroke;
    final r = math.min(w * .109, h * .22);
    // The boss's attack, built here so its blow can shake the arena.
    final tier = enemyAttackTierFor(floor);
    EnemyAttackFx? blow(Offset from, Offset to) => counter > 0
        ? EnemyAttackFx(
            canvas: c,
            size: s,
            from: from,
            to: to,
            r: r,
            k: 1 - counter,
            tier: tier,
            time: time,
            skill: counterSkill,
            blocked: counterBlocked,
            shieldRadius: r * 1.44,
          )
        : null;
    // The ship surges ahead while moving on, then settles back.
    final surge = math.sin(going * math.pi);
    var a = Offset(w * .2 + surge * r * .6, mid + math.sin(time * 3) * r * .09);
    // The B1000 boss is bigger, so it stands a little further in.
    final big = floor == maxFloor;
    final b = Offset(w * (big ? .77 : .8), mid + math.cos(time * 2) * r * .09);
    // The finale: once the boss has faded, the ship flies up to the core
    // it left behind.
    final t = finale;
    final move = t == null ? 0.0 : finaleMove(t);
    if (t != null) {
      final dock = Offset(b.dx - r * 2.3, mid + math.sin(time * 3) * r * .09);
      a = Offset.lerp(a, dock, Curves.easeInOutCubic.transform(move))!;
    }
    final thrust = t == null ? surge : math.sin(move * math.pi);
    // Its entrance: it rises out of the dark over the first 80%, then
    // wakes with a gold shockwave.
    final rise = entrance == null
        ? 1.0
        : Curves.easeInOutCubic.transform((entrance! / .8).clamp(0.0, 1.0));
    final rising = entrance != null;
    // The next enemy comes in from the right in the second half.
    final arrive = travel == null
        ? 1.0
        : Curves.easeOutCubic.transform(((travel! - .35) / .65).clamp(0, 1));
    final enemyShift = (1 - arrive) * w * .6;
    final quake = blow(b.translate(-r, 0), Offset(w * .2, mid))?.shake;
    c.save();
    if (quake != null) c.translate(quake.dx, quake.dy);
    void halo(
      Offset center,
      Color color,
      double angle, {
      double size = 1,
      double alpha = 1,
    }) {
      if (size <= 0 || alpha <= 0) return;
      c.drawCircle(
        center,
        r * 1.72 * size,
        Paint()
          ..shader =
              RadialGradient(
                colors: [
                  color.withValues(alpha: .42 * alpha),
                  color.withValues(alpha: 0),
                ],
              ).createShader(
                Rect.fromCircle(center: center, radius: r * 1.72 * size),
              ),
      );
      for (int j = 0; j < 4; j++) {
        c.drawArc(
          Rect.fromCircle(center: center, radius: r * 1.25 * size),
          angle + j * math.pi / 2,
          1.06,
          false,
          pen
            ..color = color.withValues(alpha: .55 * alpha)
            ..strokeWidth = 1.4,
        );
      }
    }

    if (rising) {
      // The arena dims while the last boss rises in.
      c.drawRect(
        Offset.zero & s,
        Paint()..color = Colors.black.withValues(alpha: .5 * (1 - rise * .8)),
      );
    }

    halo(a, aqua, time);
    if (dissolve == null && (burst == 0 || defeated != floor)) {
      halo(
        b.translate(enemyShift, 0),
        big ? const Color(0xffffb347) : const Color(0xffff4777),
        big ? -time * .6 : -time,
        size: big ? finalBossScale * (.35 + .65 * rise) : 1,
        alpha: rise,
      );
    }
    c.save();
    c.translate(a.dx - hit * r * .15, a.dy);
    c.scale(r / 40);
    void plate(List<Offset> pts, Color fill) {
      final path = Path()..addPolygon(pts, true);
      c.drawPath(path, Paint()..color = fill);
      c.drawPath(
        path,
        pen
          ..color = aqua
          ..strokeWidth = 1.5,
      );
    }

    for (final sign in [-1.0, 1.0]) {
      c.save();
      c.scale(1, sign);
      plate(const [
        Offset(-36, 37),
        Offset(-16, 5),
        Offset(24, 6),
        Offset(-8, 24),
      ], const Color(0xff136988));
      plate(const [
        Offset(-28, 5),
        Offset(-15, 19),
        Offset(39, 0),
        Offset(-9, 0),
      ], const Color(0xff102b50));
      c.drawLine(
        const Offset(-28, 11),
        Offset(-43 - math.max(pulse, thrust) * 16, 11),
        pen
          ..color = sky
          ..strokeWidth = 3,
      );
      c.restore();
    }
    plate(const [
      Offset(-15, 0),
      Offset(0, -10),
      Offset(23, 0),
      Offset(0, 10),
    ], aqua);
    c.drawCircle(Offset.zero, 5, Paint()..color = Colors.white);
    c.restore();
    final side = r * 2.85;
    void enemy(
      int node,
      EnemyRank kind,
      double scale,
      double flash, {
      double shift = 0,
    }) {
      if (scale <= 0) return;
      c.save();
      c.translate(b.dx + shift, b.dy);
      c.scale(scale * (node == maxFloor ? finalBossScale : 1));
      c.translate(-side / 2, -side / 2);
      EnemyPainter(
        time: time,
        floor: node,
        rank: kind,
        hitFlash: flash,
        palette: palette,
      ).paint(c, Size.square(side));
      c.restore();
    }

    final fading = dissolve;
    if (fading != null) {
      _fadeOut(c, b, r, fading, () => enemy(floor, rank, 1, 0));
      if (t != null) {
        // The control core shows through as the boss fades, until the
        // ship draws it in.
        final recover = finaleRecover(t);
        if (recover == 0) {
          paintControlCore(
            c,
            b,
            r,
            time,
            alpha: ((finaleFade(t) - .45) / .45).clamp(0.0, 1.0),
            scale: .6 + .4 * finaleFade(t),
          );
        } else {
          paintRecovery(c, b, a.translate(r * .7, 0), r, time, recover);
        }
      }
    } else if (rising) {
      _rise(c, s, b, r, entrance!, rise, () => enemy(floor, rank, 1, 0));
    } else if (burst == 0) {
      enemy(floor, rank, 1, hit, shift: enemyShift);
    } else {
      final progress = 1 - burst;
      final oldRank = rankForFloor(defeated);
      enemy(defeated, oldRank, (1 - progress * 3).clamp(0, 1), 1);
      if (travel != null) {
        enemy(floor, rank, 1, 0, shift: enemyShift);
      } else if (defeated != floor) {
        enemy(
          floor,
          rank,
          Curves.easeOut.transform(((progress - .35) / .65).clamp(0, 1)),
          0,
        );
      }
      final tint = switch (oldRank) {
        EnemyRank.normal => const Color(0xffff638b),
        EnemyRank.midBoss => const Color(0xff7deaff),
        EnemyRank.boss => const Color(0xffffd576),
      };
      final radius = r * (.25 + 1.55 * (1 - burst * burst));
      c.drawCircle(
        b,
        radius,
        pen
          ..color = tint.withValues(alpha: burst)
          ..strokeWidth = 1 + 3 * burst,
      );
      final spark = Paint();
      for (int i = 0; i < 18 + oldRank.index * 8; i++) {
        final delta = Offset.fromDirection(
          i * 2.4 + defeated,
          radius * (.55 + (i * 17 % 13) * .052),
        );
        final point = b + delta;
        c.drawRect(
          Rect.fromCenter(
            center: point,
            width: (3 + i % 6) * burst,
            height: 4 * burst,
          ),
          spark
            ..color = (i.isEven ? Colors.white : tint).withValues(alpha: burst),
        );
      }
    }
    if (shields > 0) {
      final radius = r * 1.44;
      final area = Rect.fromCircle(center: a, radius: radius);
      c.drawCircle(
        a,
        radius,
        Paint()
          ..shader = const RadialGradient(
            colors: [Color(0x003daaff), Color(0x2248ccff), Color(0x9975f5ff)],
            stops: [0, .8, 1],
          ).createShader(area),
      );
      c.drawCircle(
        a,
        radius,
        pen
          ..color = const Color(0xffb7fcff)
          ..strokeWidth = 1.6,
      );
      for (int layer = 0; layer < shields; layer++) {
        final ring = area.inflate(r * .09 * (layer + 1));
        for (int i = 0; i < 6; i++) {
          c.drawArc(
            ring,
            i * math.pi / 3 + time * (layer.isEven ? 1 : -1),
            .8,
            false,
            pen
              ..color = aqua
              ..strokeWidth = 2,
          );
        }
      }
    }
    if (pulse > 0) {
      final tint = chip?.isAction == true ? sky : aqua;
      c.drawCircle(
        a,
        r * (2 - pulse),
        pen
          ..color = tint.withValues(alpha: pulse)
          ..strokeWidth = 2,
      );
    }
    for (final fx in attacks) {
      fx.paint(c, a.translate(r * .8, 0), b, r, time);
    }
    // The boss fires back from its front, over everything else.
    final muzzle = b.translate(-r * (big ? 1.25 : .95), 0);
    blow(muzzle, a)?.paint();
    c.restore();
  }

  /// The B1000 boss rising in, drawn by [draw] at [center]: it grows from
  /// far away out of the dark ([rise] 0 → 1) while the screen shakes and
  /// gold rings pulse from it, then a shockwave and a flash as it wakes
  /// ([k] past .8).
  void _rise(
    Canvas c,
    Size s,
    Offset center,
    double r,
    double k,
    double rise,
    void Function() draw,
  ) {
    const gold = Color(0xffffce68);
    final pen = Paint()..style = PaintingStyle.stroke;
    // Slow rings pulse out of the boss as it comes in.
    for (var i = 0; i < 4; i++) {
      final age = (k * 4 - i * .7) % 1;
      if (k * 4 < i * .7 || k > .8) continue;
      c.drawCircle(
        center,
        r * finalBossScale * (.4 + age * 1.6),
        pen
          ..color = gold.withValues(alpha: (1 - age) * .5)
          ..strokeWidth = 2,
      );
    }
    final shake = r * .06 * (1 - rise) + (k > .8 ? r * .05 * (1 - k) / .2 : 0);
    final dx = shake * math.sin(time * 67);
    final dy = shake * .7 * math.cos(time * 51);
    final dark = 1 - Curves.easeIn.transform(rise);
    c.save();
    c.translate(center.dx + dx, center.dy + dy);
    // Grows from far away: a third of its size, sinking up from below.
    final grow = .34 + .66 * rise;
    c.scale(grow);
    c.translate(-center.dx, -center.dy + r * .8 * (1 - rise));
    c.saveLayer(
      null,
      Paint()
        ..color = Colors.white.withValues(alpha: (k / .25).clamp(0.0, 1.0))
        ..colorFilter = ColorFilter.mode(
          Colors.black.withValues(alpha: .85 * dark),
          BlendMode.srcATop,
        ),
    );
    draw();
    c.restore();
    c.restore();
    if (k > .8) {
      // It wakes: a gold shockwave and a white flash over the arena.
      final wake = (k - .8) / .2;
      final grow = Curves.easeOut.transform(wake);
      for (var ring = 0; ring < 2; ring++) {
        c.drawCircle(
          center,
          r * finalBossScale * (.6 + grow * 2.2) * (1 - ring * .3),
          pen
            ..color = (ring == 0 ? gold : Colors.white).withValues(
              alpha: (1 - wake) * .9,
            )
            ..strokeWidth = 5 * (1 - wake) + 1,
        );
      }
      c.drawRect(
        Offset.zero & s,
        Paint()..color = Colors.white.withValues(alpha: .35 * (1 - wake)),
      );
    }
  }

  /// The destroyed boss: drawn by [draw] at [center], shaking harder and
  /// fading out as [k] goes 0 → 1, while rings spread from around it like
  /// explosions ([ripples]).
  void _fadeOut(
    Canvas c,
    Offset center,
    double r,
    double k,
    void Function() draw,
  ) {
    final alpha = (1 - k) * (1 - k * .3);
    if (alpha > 0.01) {
      final shake = r * (.03 + .16 * k);
      final dx = time == 0 ? 0.0 : shake * math.sin(time * 71);
      final dy = time == 0 ? 0.0 : shake * .6 * math.cos(time * 53);
      c.saveLayer(
        null,
        Paint()..color = Colors.white.withValues(alpha: alpha.clamp(0, 1)),
      );
      c.translate(dx, dy);
      draw();
      c.restore();
    }
    final tint = switch (rank) {
      EnemyRank.boss => const Color(0xffffd576),
      _ => const Color(0xff7deaff),
    };
    const life = .9;
    final pen = Paint()..style = PaintingStyle.stroke;
    for (var i = 0; i < ripples.length; i++) {
      final age = ripples[i] / life;
      if (age >= 1) continue;
      final last = i == ripples.length - 1 && k >= .9;
      // Each blast goes off at a different spot on the boss; the last
      // one is in the middle and the biggest.
      final at = last || i == 0
          ? center
          : center + Offset.fromDirection(i * 2.4, r * (.35 + i % 3 * .15));
      final grow = Curves.easeOut.transform(age);
      final size = r * (last ? 2.4 : 1.5);
      for (var ring = 0; ring < 2; ring++) {
        final radius = size * (.15 + grow) * (1 - ring * .35);
        if (radius <= 0) continue;
        c.drawCircle(
          at,
          radius,
          pen
            ..color = (ring == 0 ? tint : Colors.white).withValues(
              alpha: (1 - age) * (ring == 0 ? .9 : .6),
            )
            ..strokeWidth = (last ? 4 : 2.5) * (1 - age) + 1,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Arena old) =>
      old.dissolve != dissolve ||
      old.ripples.length != ripples.length ||
      old.burst != burst ||
      old.defeated != defeated ||
      old.time != time ||
      old.floor != floor ||
      old.shields != shields ||
      old.attacks != attacks ||
      old.hit != hit ||
      old.pulse != pulse ||
      old.counter != counter ||
      old.counterSkill != counterSkill ||
      old.counterBlocked != counterBlocked ||
      old.travel != travel ||
      old.entrance != entrance ||
      old.finale != finale ||
      old.palette != palette;
}

class FloorFlash extends StatelessWidget {
  const FloorFlash(
    this.floor,
    this.life, {
    super.key,
    this.tower = Tower.front,
  });
  final Tower tower;
  final int floor;
  final double life;
  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final t = 1 - life;
    final slide = still
        ? 0.0
        : t < .16
        ? (t / .16 - 1) * .35
        : t > .72
        ? (t - .72) * .9
        : 0.0;
    return IgnorePointer(
      child: Align(
        alignment: const Alignment(0, .83),
        child: FractionalTranslation(
          translation: Offset(slide, 0),
          child: Opacity(
            opacity: still ? 1 : math.min(1, life * 4),
            child: Container(
              width: switch (tower) {
                Tower.front => 134,
                Tower.reverse => 176,
                Tower.endless => 210,
              },
              padding: const EdgeInsets.symmetric(vertical: 2),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.transparent,
                    Color(0xf2051227),
                    Color(0xff042741),
                    Color(0xf2051227),
                    Colors.transparent,
                  ],
                ),
                border: Border.symmetric(horizontal: BorderSide(color: aqua)),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  floorLabel(floor, tower),
                  style: const TextStyle(
                    fontSize: 27,
                    fontStyle: FontStyle.italic,
                    fontWeight: FontWeight.w900,
                    height: 1.2,
                    color: Colors.white,
                    shadows: [Shadow(color: aqua, blurRadius: 16)],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
