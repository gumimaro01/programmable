import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

/// One panel (コマ) of the opening story: a picture and its narration.
class StoryPanel {
  const StoryPanel(this.scene, this.text);
  final StoryScene scene;
  final String text;
}

/// The pictures of the story, drawn with paint only (no image files).
enum StoryScene { city, virus, depth, device, battle, dive }

/// The story, two pages of three panels each, told before the title.
const storyPages = <List<StoryPanel>>[
  [
    StoryPanel(StoryScene.city, '西暦20XX年。街のすべては、巨大ネットワーク〈グリッド〉で動いていた。'),
    StoryPanel(
      StoryScene.virus,
      'ある夜、正体不明のウイルス〈オーバーロード〉がグリッドを乗っ取った。街の灯りが、次々と消えていく。',
    ),
    StoryPanel(
      StoryScene.depth,
      '奪われた中枢は、サイバー空間の地下1000層。侵食された防衛プログラムが、各層を守っている。',
    ),
  ],
  [
    StoryPanel(
      StoryScene.device,
      '残された手段はひとつ。自分で組んだプログラムをデバイスに積み、サイバー空間へダイブすること。',
    ),
    StoryPanel(
      StoryScene.battle,
      'チップを集め、組み替え、強くなれ。10層ごとに中ボス、100層ごとに大ボスが待ち受ける。',
    ),
    StoryPanel(StoryScene.dive, '目指すは最深部1000F。\n君のプログラムで、世界を取り戻せ。'),
  ],
];

/// A page of the story as a comic page: panels stacked with gutters, each
/// one sliding in as it is shown. [shown] panels are visible; the newest
/// one has been up for [age] seconds.
class StoryPage extends StatelessWidget {
  const StoryPage({
    super.key,
    required this.page,
    required this.shown,
    required this.age,
    required this.time,
  });
  final int page, shown;
  final double age, time;

  @override
  Widget build(BuildContext context) {
    final panels = storyPages[page];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < panels.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          Expanded(
            // The middle panel is a little taller, like a comic page.
            flex: i == 1 ? 6 : 5,
            child: i < shown
                ? _PanelIn(
                    key: Key('story-panel-$page-$i'),
                    // Panels slide in from alternating sides.
                    fromLeft: (page * 3 + i).isEven,
                    progress: i == shown - 1
                        ? (age / 0.45).clamp(0.0, 1.0)
                        : 1.0,
                    child: _Panel(
                      panel: panels[i],
                      time: time,
                      age: i == shown - 1 ? age : 99,
                      tilt: i.isEven ? 1 : -1,
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ],
    );
  }
}

class _PanelIn extends StatelessWidget {
  const _PanelIn({
    super.key,
    required this.fromLeft,
    required this.progress,
    required this.child,
  });
  final bool fromLeft;
  final double progress;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final k = still ? 1.0 : Curves.easeOutCubic.transform(progress);
    return Opacity(
      opacity: k,
      child: FractionalTranslation(
        translation: Offset((1 - k) * (fromLeft ? -.25 : .25), 0),
        child: child,
      ),
    );
  }
}

/// One panel: the picture in a thick comic frame, the narration in a box
/// at the bottom.
class _Panel extends StatelessWidget {
  const _Panel({
    required this.panel,
    required this.time,
    required this.age,
    required this.tilt,
  });
  final StoryPanel panel;
  final double time, age;
  final int tilt;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final still = MediaQuery.disableAnimationsOf(context);
    return Container(
      decoration: BoxDecoration(
        color: p.consoleBg,
        border: Border.all(color: p.ink, width: 2.5),
        boxShadow: p.glowOf(p.accent, blur: 14),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRect(
            child: CustomPaint(
              painter: StoryArt(
                panel.scene,
                p,
                time: still ? 0 : time,
                age: still ? 99 : age,
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomLeft,
            child: Container(
              margin: const EdgeInsets.fromLTRB(6, 0, 6, 6),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: p.surface.withValues(alpha: 0.94),
                border: Border.all(color: p.ink, width: 1.5),
              ),
              child: Text(
                panel.text,
                style: TextStyle(
                  fontFamily: appFont,
                  fontSize: Fs.caption + 1,
                  height: 1.45,
                  color: p.ink,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Draws the picture of one story [scene]. [time] moves the loops, [age]
/// (seconds since the panel came up) plays one-off changes such as the
/// lights going out.
class StoryArt extends CustomPainter {
  StoryArt(this.scene, this.p, {this.time = 0, this.age = 99});
  final StoryScene scene;
  final AppPalette p;
  final double time, age;

  /// Drawings use fixed colours that read on the dark panel in every design.
  static const _cyan = Color(0xff4fe6ff);
  static const _red = Color(0xffff3d6e);
  static const _gold = Color(0xffffd576);

  @override
  void paint(Canvas c, Size s) {
    if (s.isEmpty) return;
    // Pictures sit above the narration box, which covers about the bottom
    // third, so the action is drawn in the upper part.
    switch (scene) {
      case StoryScene.city:
        _city(c, s, lightsOut: 0, virus: false);
      case StoryScene.virus:
        _city(c, s, lightsOut: (age / 2.2).clamp(0.0, 1.0), virus: true);
      case StoryScene.depth:
        _depth(c, s);
      case StoryScene.device:
        _device(c, s);
      case StoryScene.battle:
        _battle(c, s);
      case StoryScene.dive:
        _dive(c, s);
    }
  }

  Paint get _stroke => Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  void _sky(Canvas c, Size s, Color top, Color bottom) {
    final r = Offset.zero & s;
    c.drawRect(
      r,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, bottom],
        ).createShader(r),
    );
  }

  /// A skyline joined by network lines. With [virus], a red core hangs in
  /// the sky and the windows go dark as [lightsOut] goes 0 → 1.
  void _city(
    Canvas c,
    Size s, {
    required double lightsOut,
    required bool virus,
  }) {
    final w = s.width, h = s.height;
    _sky(
      c,
      s,
      virus ? const Color(0xff2a0614) : const Color(0xff061a2e),
      const Color(0xff04070d),
    );
    final ground = h * .62;
    final rnd = math.Random(7);
    final tops = <Offset>[];
    var x = -4.0;
    var i = 0;
    while (x < w) {
      final bw = w * (.07 + rnd.nextDouble() * .07);
      final bh = h * (.18 + rnd.nextDouble() * .34);
      final rect = Rect.fromLTWH(x, ground - bh, bw - 3, bh + h);
      c.drawRect(rect, Paint()..color = const Color(0xff0d1726));
      c.drawRect(
        rect,
        _stroke
          ..color = _cyan.withValues(alpha: .35)
          ..strokeWidth = 1,
      );
      // Windows: each one turns off at its own moment as the virus spreads.
      for (var wy = rect.top + 6; wy < ground - 4; wy += 9) {
        for (var wx = rect.left + 4; wx < rect.right - 4; wx += 7) {
          final off = virus && rnd.nextDouble() < lightsOut * 1.15;
          if (rnd.nextDouble() < .35) continue;
          c.drawRect(
            Rect.fromLTWH(wx, wy, 3, 4),
            Paint()
              ..color = off
                  ? const Color(0xff1a1d26)
                  : (virus ? _gold : _cyan).withValues(alpha: .8),
          );
        }
      }
      tops.add(Offset(rect.center.dx, rect.top));
      x += bw;
      i++;
    }
    // The network: arcs from rooftop to rooftop, with data running along.
    for (var k = 0; k + 1 < tops.length; k++) {
      final a = tops[k], b = tops[k + 1];
      final mid = Offset((a.dx + b.dx) / 2, math.min(a.dy, b.dy) - h * .12);
      final path = Path()
        ..moveTo(a.dx, a.dy)
        ..quadraticBezierTo(mid.dx, mid.dy, b.dx, b.dy);
      final color = virus && (k * .17 % 1) < lightsOut ? _red : _cyan;
      c.drawPath(
        path,
        _stroke
          ..color = color.withValues(alpha: .55)
          ..strokeWidth = 1.2,
      );
      final metric = path.computeMetrics().first;
      final t = (time * .6 + k * .23) % 1;
      final pos = metric.getTangentForOffset(metric.length * t)!.position;
      c.drawCircle(pos, 2.2, Paint()..color = color);
      c.drawCircle(a, 2.4, Paint()..color = color);
    }
    if (i == 0) return;
    if (!virus) {
      // A calm moon-like hub over the city.
      final hub = Offset(w * .78, h * .2);
      c.drawCircle(
        hub,
        h * .09,
        _stroke
          ..color = _cyan.withValues(alpha: .7)
          ..strokeWidth = 2,
      );
      c.drawCircle(hub, h * .04, Paint()..color = _cyan.withValues(alpha: .6));
      return;
    }
    // The virus core: a red eye with spikes, pulsing, tendrils reaching down.
    final core = Offset(w * .5, h * .2);
    final pulse = 1 + .08 * math.sin(time * 5);
    final cr = h * .1 * pulse;
    c.drawCircle(
      core,
      cr * 2.4,
      Paint()
        ..shader = RadialGradient(
          colors: [_red.withValues(alpha: .45), _red.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: core, radius: cr * 2.4)),
    );
    final spikes = Path();
    for (var k = 0; k < 24; k++) {
      final r = k.isEven ? cr * 1.35 : cr * .85;
      final v = core + Offset.fromDirection(k * math.pi / 12 + time * .4, r);
      k == 0 ? spikes.moveTo(v.dx, v.dy) : spikes.lineTo(v.dx, v.dy);
    }
    spikes.close();
    c.drawPath(spikes, Paint()..color = const Color(0xff5a0a20));
    c.drawPath(
      spikes,
      _stroke
        ..color = _red
        ..strokeWidth = 1.6,
    );
    c.drawCircle(core, cr * .42, Paint()..color = _red);
    c.drawCircle(
      core.translate(cr * .1 * math.sin(time * 2), 0),
      cr * .16,
      Paint()..color = Colors.white,
    );
    for (var k = 0; k < 5; k++) {
      final end = Offset(w * (.12 + k * .19), ground - h * .05);
      final reach = (lightsOut * 1.4 - k * .08).clamp(0.0, 1.0);
      if (reach <= 0) continue;
      final path = Path()
        ..moveTo(core.dx, core.dy + cr)
        ..quadraticBezierTo(
          (core.dx + end.dx) / 2 + 20 * math.sin(time * 2 + k),
          (core.dy + end.dy) / 2,
          core.dx + (end.dx - core.dx) * reach,
          core.dy + cr + (end.dy - core.dy - cr) * reach,
        );
      c.drawPath(
        path,
        _stroke
          ..color = _red.withValues(alpha: .8)
          ..strokeWidth = 2,
      );
    }
  }

  /// A cross-section of cyber space: layers going down to a red core at
  /// 1000F, with a guard on each marked layer.
  void _depth(Canvas c, Size s) {
    final w = s.width, h = s.height;
    _sky(c, s, const Color(0xff07243a), const Color(0xff1c0412));
    final bottom = h * .64;
    const labels = ['1F', '10F', '100F', '…', '1000F'];
    for (var k = 0; k < labels.length; k++) {
      final y = h * .07 + (bottom - h * .07) * k / (labels.length - 1);
      final inset = w * (.05 + k * .05);
      final color = Color.lerp(_cyan, _red, k / (labels.length - 1))!;
      final path = Path()
        ..moveTo(inset, y)
        ..lineTo(w - inset, y)
        ..lineTo(w - inset - 8, y + 7)
        ..lineTo(inset + 8, y + 7)
        ..close();
      c.drawPath(path, Paint()..color = color.withValues(alpha: .25));
      c.drawPath(
        path,
        _stroke
          ..color = color
          ..strokeWidth = 1.2,
      );
      _text(c, labels[k], Offset(inset + 4, y - 14), color, 10);
      if (k > 0 && k != 3) {
        // A guard program on the layer: a small diamond eye.
        final g = Offset(w - inset - 22, y - 7 + 2 * math.sin(time * 3 + k));
        final d = Path()
          ..moveTo(g.dx, g.dy - 7)
          ..lineTo(g.dx + 7, g.dy)
          ..lineTo(g.dx, g.dy + 7)
          ..lineTo(g.dx - 7, g.dy)
          ..close();
        c.drawPath(d, Paint()..color = color);
        c.drawCircle(g, 2, Paint()..color = Colors.white);
      }
    }
    // The stolen core at the very bottom.
    final core = Offset(w / 2, bottom + 2);
    c.drawCircle(
      core,
      h * .09,
      Paint()
        ..shader = RadialGradient(colors: [_red, _red.withValues(alpha: 0)])
            .createShader(Rect.fromCircle(center: core, radius: h * .09)),
    );
    // A falling marker shows the way down.
    final y = h * .07 + (bottom - h * .07) * ((time * .35) % 1);
    c.drawLine(
      Offset(w / 2, y - 14),
      Offset(w / 2, y),
      _stroke
        ..color = Colors.white.withValues(alpha: .8)
        ..strokeWidth = 2,
    );
  }

  /// The player's device: a board with slots, chips clicking in one by one.
  void _device(Canvas c, Size s) {
    final w = s.width, h = s.height;
    _sky(c, s, const Color(0xff071c2a), const Color(0xff04080d));
    final body = Rect.fromCenter(
      center: Offset(w / 2, h * .33),
      width: math.min(w * .62, h * 1.3),
      height: h * .5,
    );
    c.drawRRect(
      RRect.fromRectAndRadius(body, const Radius.circular(10)),
      Paint()..color = const Color(0xff0f2233),
    );
    c.drawRRect(
      RRect.fromRectAndRadius(body, const Radius.circular(10)),
      _stroke
        ..color = _cyan
        ..strokeWidth = 2,
    );
    // Circuit traces on the board.
    for (var k = 0; k < 5; k++) {
      final y = body.top + body.height * (.15 + k * .17);
      c.drawLine(
        Offset(body.left + 6, y),
        Offset(body.left + body.width * .2, y),
        _stroke
          ..color = _cyan.withValues(alpha: .35)
          ..strokeWidth = 1,
      );
    }
    const slots = 4;
    final slotW = body.width * .14, gap = body.width * .05;
    final left = body.center.dx - (slots * slotW + (slots - 1) * gap) / 2;
    for (var k = 0; k < slots; k++) {
      final slot = Rect.fromLTWH(
        left + k * (slotW + gap),
        body.top + body.height * .22,
        slotW,
        body.height * .56,
      );
      c.drawRect(
        slot,
        _stroke
          ..color = _cyan.withValues(alpha: .5)
          ..strokeWidth = 1,
      );
      // Chips drop in one after another, then stay lit.
      final t = ((age - .3 - k * .45) / .35).clamp(0.0, 1.0);
      if (t <= 0) continue;
      final chip = slot.deflate(3).shift(Offset(0, -h * .3 * (1 - t)));
      c.drawRect(chip, Paint()..color = k == 3 ? _gold : _cyan);
      c.drawRect(
        Rect.fromLTWH(chip.left + 3, chip.top + 4, chip.width - 6, 3),
        Paint()..color = const Color(0xff04121c),
      );
    }
    final lit = age > 2.2 && (time * 3).floor().isEven;
    c.drawCircle(
      Offset(body.right - 12, body.top + 12),
      4,
      Paint()..color = lit ? _gold : _cyan.withValues(alpha: .4),
    );
    _text(c, 'main.prg', Offset(body.left + 8, body.bottom - 16), _cyan, 10);
  }

  /// The player's ship firing at a guard program, WARNING above.
  void _battle(Canvas c, Size s) {
    final w = s.width, h = s.height;
    _sky(c, s, const Color(0xff092c40), const Color(0xff301632));
    for (var k = 0; k < 7; k++) {
      final y = h * (.1 + k * .09);
      final x = (w - (time * 160 + k * 97) % (w + 60));
      c.drawLine(
        Offset(x, y),
        Offset(x + 30, y),
        _stroke
          ..color = Colors.white24
          ..strokeWidth = 1,
      );
    }
    final mid = h * .33;
    // Player ship: an arrow of plates.
    final a = Offset(w * .22, mid + 3 * math.sin(time * 3));
    final ship = Path()
      ..moveTo(a.dx + 22, a.dy)
      ..lineTo(a.dx - 16, a.dy - 14)
      ..lineTo(a.dx - 8, a.dy)
      ..lineTo(a.dx - 16, a.dy + 14)
      ..close();
    c.drawPath(ship, Paint()..color = const Color(0xff136988));
    c.drawPath(
      ship,
      _stroke
        ..color = _cyan
        ..strokeWidth = 1.6,
    );
    // Guard: a hexagon with an eye.
    final b = Offset(w * .76, mid + 3 * math.cos(time * 2));
    final hex = Path();
    for (var k = 0; k < 6; k++) {
      final v =
          b + Offset.fromDirection(k * math.pi / 3 + math.pi / 6, h * .17);
      k == 0 ? hex.moveTo(v.dx, v.dy) : hex.lineTo(v.dx, v.dy);
    }
    hex.close();
    c.drawPath(hex, Paint()..color = const Color(0xff4a0f22));
    c.drawPath(
      hex,
      _stroke
        ..color = _red
        ..strokeWidth = 2,
    );
    c.drawCircle(b, h * .05, Paint()..color = _red);
    c.drawCircle(b, h * .02, Paint()..color = Colors.white);
    // Shots: short bolts flying across.
    for (var k = 0; k < 3; k++) {
      final t = (time * 1.4 + k / 3) % 1;
      final p0 = Offset.lerp(a.translate(24, 0), b.translate(-h * .17, 0), t)!;
      c.drawLine(
        p0,
        p0.translate(18, 0),
        _stroke
          ..color = _cyan
          ..strokeWidth = 3,
      );
    }
    // WARNING band.
    final band = Rect.fromLTWH(0, h * .03, w, 16);
    c.drawRect(band, Paint()..color = _red.withValues(alpha: .25));
    _text(
      c,
      'WARNING',
      Offset(w / 2 - 30, h * .03 + 1),
      (time * 3).floor().isEven ? _red : Colors.white,
      12,
    );
  }

  /// Diving down: a tunnel of squares rushing past toward a light.
  void _dive(Canvas c, Size s) {
    final w = s.width, h = s.height;
    _sky(c, s, const Color(0xff030812), const Color(0xff030812));
    final center = Offset(w / 2, h * .33);
    for (var k = 0; k < 9; k++) {
      final t = ((k / 9) + time * .45) % 1;
      final scale = math.pow(t, 2.2).toDouble();
      final r = Rect.fromCenter(
        center: center,
        width: w * 1.3 * scale + 6,
        height: h * 1.1 * scale + 4,
      );
      c.drawRect(
        r,
        _stroke
          ..color = _cyan.withValues(alpha: (scale * .9).clamp(0.0, .9))
          ..strokeWidth = 1 + 2 * scale,
      );
    }
    for (var k = 0; k < 16; k++) {
      final dir = k * math.pi / 8 + .2;
      final t = (time * .9 + k * .37) % 1;
      final from = center + Offset.fromDirection(dir, w * .08 + w * .5 * t);
      c.drawLine(
        from,
        from + Offset.fromDirection(dir, 10 + 30 * t),
        _stroke
          ..color = Colors.white.withValues(alpha: .5 * t)
          ..strokeWidth = 1,
      );
    }
    c.drawCircle(
      center,
      h * .07,
      Paint()
        ..shader = RadialGradient(
          colors: [Colors.white, _cyan.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: center, radius: h * .07)),
    );
    // The ship from behind, heading in.
    final ship = Offset(w / 2, h * .5);
    final path = Path()
      ..moveTo(ship.dx, ship.dy - 12)
      ..lineTo(ship.dx + 16, ship.dy + 8)
      ..lineTo(ship.dx, ship.dy + 3)
      ..lineTo(ship.dx - 16, ship.dy + 8)
      ..close();
    c.drawPath(path, Paint()..color = const Color(0xff136988));
    c.drawPath(
      path,
      _stroke
        ..color = _cyan
        ..strokeWidth = 1.6,
    );
    _text(c, '1000F', Offset(center.dx - 16, center.dy - h * .16), _gold, 11);
  }

  void _text(Canvas c, String s, Offset at, Color color, double size) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          fontFamily: appFont,
          fontSize: size,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, at);
  }

  @override
  bool shouldRepaint(StoryArt old) =>
      old.scene != scene || old.time != time || old.age != age || old.p != p;
}
