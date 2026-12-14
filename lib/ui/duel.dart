import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../battle/balance.dart';
import '../battle/blocks.dart';
import 'arena_scenery.dart';
import 'attack_fx.dart';
import 'cyber_space.dart';
import 'enemy_painter.dart';
import 'theme.dart';

/// Transient effects use real time so fast-forward does not skip the hit.
class Duel extends StatelessWidget {
  const Duel({
    super.key,
    required this.floor,
    required this.shields,
    required this.attacks,
    this.defeated = 0,
    this.burst = 0,
    required this.rank,
    required this.time,
    required this.hit,
    required this.damage,
    required this.chip,
    required this.pulse,
    required this.counter,
    this.dissolve,
    this.ripples = const [],
    this.travel,
  });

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
  final int floor, damage, shields;
  final List<AttackFx> attacks;
  final EnemyRank rank;
  final BlockType? chip;
  final double time, hit, pulse, counter;
  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            key: const Key('duel'),
            painter: _Arena(
              context.pal,
              floor,
              rank,
              still ? 0 : time,
              still ? 0 : hit,
              still ? 0 : pulse,
              still ? 0 : counter,
              chip,
              shields,
              still ? const [] : attacks,
              defeated,
              still ? 0 : burst,
              dissolve,
              still ? const [] : ripples,
              still ? null : travel,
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
          if (hit > 0)
            Align(
              alignment: Alignment(.68, still ? -.54 : -.4 - (1 - hit) * .39),
              child: Opacity(
                opacity: math.min(1, hit * 3),
                child: Text(
                  '−$damage',
                  key: const Key('hit-value'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    shadows: [Shadow(color: Colors.black, blurRadius: 5)],
                  ),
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
    this.chip,
    this.shields,
    this.attacks,
    this.defeated,
    this.burst,
    this.dissolve,
    this.ripples,
    this.travel,
  );
  final AppPalette palette;
  final double? travel;
  final double? dissolve;
  final List<double> ripples;
  final int defeated;
  final double burst;
  final int floor, shields;
  final List<AttackFx> attacks;
  final EnemyRank rank;
  final double time, hit, pulse, counter;
  final BlockType? chip;
  @override
  void paint(Canvas c, Size s) {
    if (s.isEmpty) return;
    final w = s.width, h = s.height, mid = h * .52;
    final bounds = Offset.zero & s;
    // Moving on: the floor grid slides 6 lanes left (whole lanes, so it
    // lines up again on arrival) and the streaks move two widths.
    final going = travel == null
        ? 0.0
        : Curves.easeInOut.transform(travel!.clamp(0.0, 1.0));
    // Into a new sector, the colours change and the scenery cross-fades on
    // the way.
    final from = arenaDepthFor(defeated), to = arenaDepthFor(floor);
    final crossing = travel != null && defeated > 0 && !identical(from, to);
    final depth = crossing ? ArenaDepth.lerp(from, to, going) : to;
    c.drawRect(
      bounds,
      Paint()..shader = LinearGradient(colors: depth.sky).createShader(bounds),
    );
    if (crossing) {
      paintScenery(c, s, from.scene, time, opacity: 1 - going);
      paintScenery(c, s, to.scene, time, opacity: going);
    } else {
      paintScenery(c, s, to.scene, time);
    }
    final lanes = going * _travelLanes;
    final pen = Paint()..style = PaintingStyle.stroke;
    // The floor grid fades out as the dive leaves the ground behind.
    if (depth.gridAlpha > 0) {
      pen
        ..color = depth.grid.withValues(alpha: depth.grid.a * depth.gridAlpha)
        ..strokeWidth = 1;
      for (int i = -12; i <= 12 + _travelLanes; i++) {
        final lane = i - lanes;
        c.drawLine(
          Offset(w / 2 + lane * w / 22, h * .55),
          Offset(w / 2 + lane * w / 6, h),
          pen,
        );
      }
      for (int i = 0; i < 9; i++) {
        final y = h * (.55 + .45 * math.pow((i + time * .85) % 9 / 9, 2));
        c.drawLine(Offset(0, y), Offset(w, y), pen);
      }
    }
    // While moving, the streaks stretch into speed lines.
    final stretch = travel == null ? 0.0 : math.sin(going * math.pi) * w * .12;
    for (int i = 0; i < 46; i++) {
      final v = Offset(
        (i * 71 + time * (8 + i % 4 * 7) - going * w * 2) % w,
        (i * 43.0) % h,
      );
      c.drawLine(
        v,
        v.translate(2 + i % 6 * 1.0 + stretch, 0),
        pen
          ..color = depth.streak
          ..strokeWidth = 1,
      );
    }
    // Deeper sectors close in: a darker edge the further down.
    if (depth.vignette > 0) {
      c.drawRect(
        bounds,
        Paint()
          ..shader = RadialGradient(
            radius: .9,
            colors: [
              Colors.black.withValues(alpha: 0),
              Colors.black.withValues(alpha: depth.vignette),
            ],
            stops: const [.55, 1],
          ).createShader(bounds),
      );
    }
    final r = math.min(w * .109, h * .22);
    // The ship surges ahead while moving on, then settles back.
    final surge = math.sin(going * math.pi);
    final a = Offset(
      w * .2 + surge * r * .6,
      mid + math.sin(time * 3) * r * .09,
    );
    final b = Offset(w * .8, mid + math.cos(time * 2) * r * .09);
    // The next enemy comes in from the right in the second half.
    final arrive = travel == null
        ? 1.0
        : Curves.easeOutCubic.transform(((travel! - .35) / .65).clamp(0, 1));
    final enemyShift = (1 - arrive) * w * .6;
    void halo(Offset center, Color color, double angle) {
      c.drawCircle(
        center,
        r * 1.72,
        Paint()
          ..shader = RadialGradient(
            colors: [color.withValues(alpha: .42), color.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: center, radius: r * 1.72)),
      );
      for (int j = 0; j < 4; j++) {
        c.drawArc(
          Rect.fromCircle(center: center, radius: r * 1.25),
          angle + j * math.pi / 2,
          1.06,
          false,
          pen
            ..color = color.withValues(alpha: .55)
            ..strokeWidth = 1.4,
        );
      }
    }

    halo(a, aqua, time);
    if (dissolve == null && (burst == 0 || defeated != floor)) {
      halo(b.translate(enemyShift, 0), const Color(0xffff4777), -time);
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
        Offset(-43 - math.max(pulse, surge) * 16, 11),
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
      c.scale(scale);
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
    if (counter > 0) {
      // The enemy fires back: three red rounds with short streaks fly
      // toward the player.
      final p = Offset.lerp(b, a, 1 - counter)!;
      final color = Color.lerp(Colors.white, const Color(0xffff4e80), counter)!;
      for (int i = 0; i < 3; i++) {
        final x = p.translate(i * r * .45, (i - 1) * r * .22);
        c.drawLine(
          x,
          x.translate(r * .5, 0),
          Paint()
            ..strokeCap = StrokeCap.round
            ..color = color.withValues(alpha: .45)
            ..strokeWidth = 3,
        );
        c.drawCircle(x, r * .08, Paint()..color = color);
      }
    }
    for (final fx in attacks) {
      fx.paint(c, a.translate(r * .8, 0), b, r, time);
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
      old.travel != travel ||
      old.palette != palette;
}

/// Lanes the floor grid slides by while moving on to the next floor.
const _travelLanes = 6;

/// The look of one sector of 100 floors in the battle arena.
class ArenaDepth {
  const ArenaDepth(
    this.name,
    this.scene,
    this.sky,
    this.grid,
    this.streak,
    this.vignette, {
    this.gridAlpha = 1,
  });

  /// The sector's name, for docs and tests.
  final String name;

  /// What is drawn behind the fight.
  final ArenaScene scene;

  /// Background gradient, left to right.
  final List<Color> sky;
  final Color grid, streak;

  /// How dark the edges get (0 = none).
  final double vignette;

  /// How much of the floor grid shows (0 = none, out in space).
  final double gridAlpha;

  /// Between [a] and [b], [t] of the way.
  static ArenaDepth lerp(ArenaDepth a, ArenaDepth b, double t) {
    if (identical(a, b)) return a;
    return ArenaDepth(
      t < .5 ? a.name : b.name,
      t < .5 ? a.scene : b.scene,
      [
        for (var i = 0; i < a.sky.length; i++)
          Color.lerp(a.sky[i], b.sky[i], t)!,
      ],
      Color.lerp(a.grid, b.grid, t)!,
      Color.lerp(a.streak, b.streak, t)!,
      a.vignette + (b.vignette - a.vignette) * t,
      gridAlpha: a.gridAlpha + (b.gridAlpha - a.gridAlpha) * t,
    );
  }
}

/// Every 100 floors the dive climbs further from the data city into space
/// (B1-100 is the first sector, B901-1000 the last): the city, its towers,
/// the sky's edge, orbit, the moon, an asteroid belt, a nebula, a galaxy and
/// finally a black hole.
const arenaDepths = <ArenaDepth>[
  ArenaDepth(
    '電脳都市',
    ArenaScene.city,
    [Color(0xff092c40), Color(0xff070d1f), Color(0xff301632)],
    Color(0x3348beff),
    Colors.white24,
    0,
  ),
  ArenaDepth(
    '高層区画',
    ArenaScene.highrise,
    [Color(0xff0a2046), Color(0xff050a1c), Color(0xff1c1840)],
    Color(0x334a9cff),
    Color(0x3dd8ecff),
    .08,
  ),
  ArenaDepth(
    '成層圏',
    ArenaScene.stratosphere,
    [Color(0xff0c1a44), Color(0xff050818), Color(0xff1a1238)],
    Color(0x3370c8ff),
    Color(0x3dd8ecff),
    .12,
    gridAlpha: .6,
  ),
  ArenaDepth(
    '宇宙の縁',
    ArenaScene.edgeOfSpace,
    [Color(0xff081432), Color(0xff03050f), Color(0xff120c2a)],
    Color(0x3370c8ff),
    Color(0x3dffffff),
    .16,
    gridAlpha: .3,
  ),
  ArenaDepth(
    '衛星軌道',
    ArenaScene.orbit,
    [Color(0xff060c24), Color(0xff02030a), Color(0xff0e0a22)],
    Color(0x3370c8ff),
    Color(0x3dffffff),
    .2,
    gridAlpha: .12,
  ),
  ArenaDepth(
    '月面',
    ArenaScene.moon,
    [Color(0xff070a1a), Color(0xff020308), Color(0xff0c0a1a)],
    Color(0x33c8c8ff),
    Color(0x33ffffff),
    .24,
    gridAlpha: 0,
  ),
  ArenaDepth(
    '小惑星帯',
    ArenaScene.asteroids,
    [Color(0xff140c1e), Color(0xff030206), Color(0xff1a0e16)],
    Color(0x33ffc080),
    Color(0x3dffe0c0),
    .28,
    gridAlpha: 0,
  ),
  ArenaDepth(
    '星雲',
    ArenaScene.nebula,
    [Color(0xff1c0a2e), Color(0xff050310), Color(0xff0a1430)],
    Color(0x33ff80d0),
    Color(0x3dffc0f0),
    .3,
    gridAlpha: 0,
  ),
  ArenaDepth(
    '銀河核',
    ArenaScene.galaxy,
    [Color(0xff100a26), Color(0xff030208), Color(0xff1a1030)],
    Color(0x33b49cff),
    Color(0x3de0d8ff),
    .34,
    gridAlpha: 0,
  ),
  ArenaDepth(
    '事象の地平',
    ArenaScene.blackHole,
    [Color(0xff1a0606), Color(0xff010001), Color(0xff200408)],
    Color(0x40ff3030),
    Color(0x40ffb080),
    .45,
    gridAlpha: 0,
  ),
];

/// The sector look for [floor]: B1-100 → 0, B101-200 → 1, … B901-1000 → 9.
ArenaDepth arenaDepthFor(int floor) =>
    arenaDepths[((floor.clamp(1, maxFloor) - 1) ~/ 100).clamp(
      0,
      arenaDepths.length - 1,
    )];

class FloorFlash extends StatelessWidget {
  const FloorFlash(this.floor, this.life, {super.key});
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
              width: 134,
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
              child: Text(
                floorLabel(floor),
                textAlign: TextAlign.center,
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
    );
  }
}
