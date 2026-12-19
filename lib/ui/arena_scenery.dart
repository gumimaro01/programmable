import 'dart:math' as math;
import 'dart:ui';

import '../l10n/l10n.dart';

/// Each 100-floor sector has its own silhouette, material and light.
enum ArenaScene {
  gateway,
  matrix,
  relay,
  archive,
  firewall,
  helix,
  prism,
  quarantine,
  abyss,
  core,
}

class ArenaDepth {
  const ArenaDepth(this._name, this.scene, this.base, this.light, this.trace);
  final String _name;
  String get name => trData(_name);
  final ArenaScene scene;
  final Color base, light, trace;
}

const arenaDepths = [
  ArenaDepth(
    '接続ゲート',
    ArenaScene.gateway,
    Color(0xff041331),
    Color(0xff20caff),
    Color(0xff647bff),
  ),
  ArenaDepth(
    '演算回廊',
    ArenaScene.matrix,
    Color(0xff011e1b),
    Color(0xff00f4a1),
    Color(0xffa2ff66),
  ),
  ArenaDepth(
    '転送ハブ',
    ArenaScene.relay,
    Color(0xff250f3d),
    Color(0xffba7aff),
    Color(0xffff66d8),
  ),
  ArenaDepth(
    '記憶庫',
    ArenaScene.archive,
    Color(0xff072344),
    Color(0xffa9f7ff),
    Color(0xff228aff),
  ),
  ArenaDepth(
    '防壁層',
    ArenaScene.firewall,
    Color(0xff331009),
    Color(0xffff962c),
    Color(0xffff4031),
  ),
  ArenaDepth(
    '螺旋回路',
    ArenaScene.helix,
    Color(0xff051037),
    Color(0xff37ffeb),
    Color(0xff995cff),
  ),
  ArenaDepth(
    '暗号結晶',
    ArenaScene.prism,
    Color(0xff340e32),
    Color(0xffff76cf),
    Color(0xffffc084),
  ),
  ArenaDepth(
    '隔離領域',
    ArenaScene.quarantine,
    Color(0xff1a2006),
    Color(0xffceff40),
    Color(0xffffb51f),
  ),
  ArenaDepth(
    '深淵',
    ArenaScene.abyss,
    Color(0xff080622),
    Color(0xff777aff),
    Color(0xffd0bdff),
  ),
  ArenaDepth(
    '最深核',
    ArenaScene.core,
    Color(0xff290211),
    Color(0xffff234a),
    Color(0xffffb558),
  ),
];

ArenaDepth arenaDepthFor(int floor) =>
    arenaDepths[((floor - 1) ~/ 100).clamp(0, arenaDepths.length - 1)];

const _tau = math.pi * 2;

/// A portal expands from the vanishing point on a sector change. Both
/// layers share the same travel phase so the new chamber meets the old one.
void paintDive(
  Canvas canvas,
  Size size,
  int floor,
  int defeated,
  double time,
  double travel,
) {
  final next = arenaDepthFor(floor), old = arenaDepthFor(defeated);
  final crossing = defeated > 0 && next != old && travel < 1;
  final radius = size.shortestSide * .5;
  if (radius <= 0) return;
  canvas.save();
  canvas.clipRect(Offset.zero & size);
  canvas.translate(size.width / 2, size.height * .5);
  canvas.scale(radius);
  final bounds = Rect.fromCenter(
    center: Offset.zero,
    width: size.width / radius,
    height: size.height / radius,
  );
  if (crossing) {
    _Chamber(canvas, bounds, old, time, travel).paint();
    final aperture = _polygon(
      bounds.bottomRight.distance * travel * 1.1,
      8,
      math.pi / 8,
    );
    canvas.save();
    canvas.clipPath(aperture);
    _Chamber(canvas, bounds, next, time, travel).paint();
    canvas.restore();
    for (final width in [.14, .04, .009]) {
      canvas.drawPath(
        aperture,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..color = next.light.withValues(
            alpha: width > .1
                ? .16
                : width > .02
                ? .52
                : .95,
          ),
      );
    }
  } else {
    _Chamber(canvas, bounds, next, time, travel).paint();
  }
  canvas.restore();
}

Path _polygon(double radius, int sides, double angle) => Path()
  ..addPolygon([
    for (int i = 0; i < sides; i++)
      Offset.fromDirection(angle + i * _tau / sides, radius),
  ], true);

class _Chamber {
  _Chamber(this.c, this.bounds, this.depth, this.time, this.travel);
  final Canvas c;
  final Rect bounds;
  final ArenaDepth depth;
  final double time, travel;
  final pen = Paint()..style = PaintingStyle.stroke;
  final fill = Paint();
  Color get light => depth.light;
  Color get trace => depth.trace;
  double get reach => bounds.bottomRight.distance;
  double get speed => math.sin(travel * math.pi);
  double get phase => time * (.22 + .025 * depth.scene.index) + travel * 3;

  Paint stroke(Color color, double a, [double w = .007]) => pen
    ..color = color.withValues(alpha: a)
    ..strokeWidth = w;
  void line(Offset p, Offset q, Color color, double a, [double w = .007]) =>
      c.drawLine(p, q, stroke(color, a, w));
  void panel(Rect r, Color color, double a) =>
      c.drawRect(r, fill..color = color.withValues(alpha: a));
  void gate(
    int sides,
    double radius,
    double spin,
    double alpha, {
    Color? color,
  }) {
    final path = _polygon(radius, sides, spin);
    final tint = color ?? light;
    c.drawPath(path, stroke(tint, alpha * .13, .065 * radius));
    c.drawPath(path, stroke(tint, alpha, .004 + .009 * radius));
  }

  void arcs(
    double radius,
    int count,
    double spin,
    Color color,
    double alpha,
    double width,
  ) {
    final box = Rect.fromCircle(center: Offset.zero, radius: radius);
    for (int i = 0; i < count; i++) {
      c.drawArc(
        box,
        spin + i * _tau / count,
        _tau * .72 / count,
        false,
        stroke(color, alpha, width),
      );
    }
  }

  void paint() {
    final bg = Paint()
      ..shader = Gradient.radial(
        Offset.zero,
        reach,
        [
          const Color(0xff010312),
          depth.base,
          Color.lerp(depth.base, light, .22)!,
          depth.base,
        ],
        const [0, .26, .69, 1],
      );
    c.drawRect(bounds, bg);
    // Foreshortened wiring and travelling packets. Whole phase steps
    // ensure a seamless return to idle at the end of each flight.
    for (int i = 0; i < 40; i++) {
      final v = Offset.fromDirection(i * _tau / 40);
      final tint = i % 3 == 0 ? trace : light;
      final u = ((i * 37 % 41) / 41 + phase * (i.isEven ? 1 : 2) / 3) % 1;
      final radius = .10 + u * u * reach;
      if (i.isEven) line(v * .14, v * reach, tint, .13, .004);
      line(
        v * radius,
        v * (radius + .015 + u * (.055 + speed * .61)),
        tint,
        .24 + .45 * u,
        .003 + u * .009,
      );
    }
    switch (depth.scene) {
      case ArenaScene.gateway:
        for (int i = 0; i < 8; i++) {
          c.rotate(_tau / 8);
          for (final sign in [-1, 1]) {
            line(
              Offset(.25, sign * .025),
              Offset(reach, sign * .19),
              trace,
              .48,
              .011,
            );
          }
        }
      case ArenaScene.matrix:
        // Falling columns of discrete address bits.
        for (int i = -12; i <= 12; i++) {
          final x = i * bounds.right / 12;
          for (int j = 0; j < 12; j++) {
            final y =
                ((j * .14 + i * 1.37 + time * (.28 + i.abs() % 4 * .08)) %
                    2.6) -
                1.3;
            final w = (i * 7 + j * 3) % 5 == 0 ? .041 : .012;
            panel(
              Rect.fromLTWH(x, y, w, .063),
              j == 11 ? trace : light,
              .055 + j * .024,
            );
          }
        }
      case ArenaScene.relay:
        for (int i = 0; i < 3; i++) {
          arcs(
            .52 + i * .24,
            3 + i,
            time * (i.isEven ? .48 : -.31),
            i == 1 ? trace : light,
            .49,
            .042,
          );
        }
        for (int i = 0; i < 60; i++) {
          final v = Offset.fromDirection(i * _tau / 60);
          line(v * .84, v * (i % 5 == 0 ? .94 : .88), light, .47);
        }
      case ArenaScene.archive:
        for (int i = -8; i <= 8; i++) {
          final x = i * bounds.right / 8;
          final h = .15 + .51 * (.5 + .5 * math.sin(i * 37 + time * .58));
          for (final side in [-1, 1]) {
            final y = side * (bounds.bottom - h * .5);
            panel(
              Rect.fromCenter(
                center: Offset(x, y),
                width: bounds.right * .105,
                height: h,
              ),
              trace,
              .27,
            );
            for (int k = 0; k < 5; k++) {
              final top = side * (bounds.bottom - h + k * .028);
              line(
                Offset(x - .044, top),
                Offset(x + .044, top),
                light,
                k == 0 ? .8 : .25,
                .012,
              );
            }
          }
        }
      case ArenaScene.firewall:
        for (final sign in [-1, 1]) {
          for (int i = -10; i <= 10; i++) {
            final x = bounds.right * i * .11;
            line(
              Offset(x, sign * .96),
              Offset(x + .095, sign * .77),
              light,
              .48,
              .055,
            );
          }
          line(
            Offset(bounds.left, sign * .71),
            Offset(bounds.right, sign * .71),
            trace,
            .65,
            .016,
          );
        }
      case ArenaScene.helix:
        for (int i = 0; i < 26; i++) {
          final k = (i + phase % 1) / 26;
          final p = Offset.fromDirection(
            k * 5 - time * .37,
            .14 + k * k * reach,
          );
          line(p, -p, light, .12, .01);
          for (final sign in [-1, 1]) {
            c.drawCircle(
              p * sign.toDouble(),
              .009 + k * .032,
              fill..color = (sign == 1 ? light : trace).withValues(alpha: .75),
            );
          }
        }
      case ArenaScene.prism:
        for (int i = 0; i < 12; i++) {
          final v = Offset.fromDirection(_tau * i / 12 + time * .04);
          final p = Offset(-v.dy, v.dx);
          final edge = v * (.42 + .20 * math.cos(i * 17 + time * .62));
          c.drawPath(
            Path()..addPolygon([edge, v * 1.25 + p * .21, v * reach], true),
            fill..color = (i.isEven ? light : trace).withValues(alpha: .17),
          );
          line(edge, v * 1.25 + p * .21, light, .54, .009);
        }
      case ArenaScene.quarantine:
        for (int row = -5; row <= 5; row++) {
          for (int j = -5; j <= 5; j++) {
            final p = Offset((j + (!row.isEven ? .5 : 0)) * .38, row * .33);
            if (p.distance < .55 || !bounds.inflate(.2).contains(p)) continue;
            c.drawPath(
              _polygon(.205, 6, math.pi / 6).shift(p),
              stroke(light, .16, .008),
            );
            if ((row * 5 + j) % 7 == 0)
              c.drawPath(
                _polygon(.19, 6, math.pi / 6).shift(p),
                fill
                  ..color = trace.withValues(
                    alpha: .15 + .09 * math.sin(time * 2 + j),
                  ),
              );
          }
        }
      case ArenaScene.abyss:
        for (int i = 0; i < 18; i++) {
          final r = .21 + i * .065;
          arcs(
            r,
            2,
            math.log(r) * 2 - time * .24,
            i % 4 == 0 ? trace : light,
            .24,
            .019,
          );
        }
        c.drawCircle(Offset.zero, .255, fill..color = const Color(0xff010111));
        arcs(.27, 1, time, trace, .94, .016);
      case ArenaScene.core:
        for (int i = 0; i < 12; i++) {
          c.rotate(math.pi / 6);
          line(const Offset(.46, 0), Offset(reach, 0), light, .22, .071);
          line(const Offset(.48, 0), const Offset(.96, 0), trace, .52, .012);
          panel(const Rect.fromLTWH(.62, -.04, .18, .08), light, .56);
        }
        arcs(.43, 6, -time * .34, trace, .86, .022);
        gate(4, .34, 0, .95);
        gate(4, .24, 0, .75, color: trace);
        c.drawCircle(
          Offset.zero,
          .09 + .018 * math.sin(time * 4),
          fill..color = light,
        );
    }
    final sides = const [8, 4, 0, 4, 6, 0, 3, 6, 0, 4][depth.scene.index];
    for (int i = 0; i < 7; i++) {
      final z = (i + phase % 1) / 7;
      final r = .105 + z * z * (reach + .08);
      final a = .68 * math.sin(z * math.pi);
      if (sides == 0) {
        arcs(r, 8, time * .12, light, a * .57, .011);
      } else {
        final spin = switch (depth.scene) {
          ArenaScene.prism => z * 2 + time * .12,
          ArenaScene.core => 0.0,
          _ => math.pi / sides,
        };
        gate(sides, r, spin, a);
      }
    }
    // Keep the combat lane quiet while leaving the ceiling and floor lit.
    final shade = Paint()
      ..shader = Gradient.linear(
        bounds.topCenter,
        bounds.bottomCenter,
        [
          const Color(0x50000310),
          const Color(0x00000310),
          const Color(0x98000310),
          const Color(0x00000310),
          const Color(0x50000310),
        ],
        const [0, .18, .52, .82, 1],
      );
    c.drawRect(bounds, shade);
  }
}
