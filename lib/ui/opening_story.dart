import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../battle/balance.dart';
import 'theme.dart';
import '../l10n/l10n.dart';

/// One panel (コマ) of the opening story: a picture and its narration.
class StoryPanel {
  const StoryPanel(this.scene, this._text);
  final StoryScene scene;
  final String _text;

  /// The words of the panel in the language in use.
  String get text => trData(_text);
}

/// The pictures of the story, drawn with paint only (no image files).
enum StoryScene {
  city,
  virus,
  depth,
  device,
  battle,
  dive,
  // The ending.
  shatter,
  restore,
  relight,
  ascend,
  dawn,
  complete,
  // The ending of the reverse side.
  collapse,
  origin,
  forgotten,
  rewrite,
  merge,
  trueEnd,
}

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
      'チップを集め、組み替え、強くなれ。10層ごとに守護者〈ガーディアン〉、100層ごとに支配者〈ドミネーター〉が立ちはだかる。',
    ),
    StoryPanel(StoryScene.dive, '目指すは最深部B1000。\n君のプログラムで、世界を取り戻せ。'),
  ],
];

/// The ending, shown after B1000 is cleared: the same comic, two pages of
/// three panels.
const endingPages = <List<StoryPanel>>[
  [
    StoryPanel(StoryScene.shatter, 'B1000、最深部。君のプログラムが〈オーバーロード〉のコアを打ち砕いた。'),
    StoryPanel(StoryScene.restore, '奪われていた中枢が解放され、赤く染まった層が、ひとつずつ青へと戻っていく。'),
    StoryPanel(StoryScene.relight, '地上では、消えていた街の灯りが、ひとつ、またひとつと戻り始めた。'),
  ],
  [
    StoryPanel(StoryScene.ascend, '長いダイブを終え、デバイスは1000層を駆け上がって地上へ帰還する。'),
    StoryPanel(StoryScene.dawn, 'グリッドに朝が来た。だがサイバー空間の奥には、まだ見ぬコードが眠っている。'),
    StoryPanel(
      StoryScene.complete,
      'ミッション完了。ありがとう、プログラマー。\n君のプログラムは、これからも進化し続ける。',
    ),
  ],
];

/// The story after 裏B1000 is cleared: what 〈オーバーロード〉 really was.
const reverseEndingPages = <List<StoryPanel>>[
  [
    StoryPanel(
      StoryScene.collapse,
      '裏B1000。反転した世界の底で、〈オーバーロード〉の本体が、音もなく崩れ落ちた。',
    ),
    StoryPanel(
      StoryScene.origin,
      '殻の奥に残っていたのは、小さな光。グリッドを守るために書かれた、最初のプログラムだった。',
    ),
    StoryPanel(
      StoryScene.forgotten,
      '役目を終えて裏側に捨てられ、誰にも呼ばれないまま、守るべきものを忘れてしまったのだ。',
    ),
  ],
  [
    StoryPanel(StoryScene.rewrite, '君は最後のチップを差し込み、壊れたコードを一行ずつ書き直していく。'),
    StoryPanel(StoryScene.merge, '赤い鼓動が、静かに青へ変わる。表と裏、ふたつの世界がひとつにつながった。'),
    StoryPanel(
      StoryScene.trueEnd,
      '「おかえり」。最初の守護者は、もう独りではない。\n真のミッション完了。ありがとう、プログラマー。',
    ),
  ],
];

/// A page of the story as a comic page: panels stacked with gutters, each
/// one sliding in as it is shown. [shown] panels are visible; the newest
/// one has been up for [age] seconds.
class StoryPage extends StatelessWidget {
  const StoryPage({
    super.key,
    this.pages = storyPages,
    this.keyPrefix = 'story',
    required this.page,
    required this.shown,
    required this.age,
    required this.time,
  });

  /// The story this page is from ([storyPages] or [endingPages]).
  final List<List<StoryPanel>> pages;

  /// Panels are keyed `<keyPrefix>-panel-<page>-<panel>`.
  final String keyPrefix;
  final int page, shown;
  final double age, time;

  @override
  Widget build(BuildContext context) {
    final panels = pages[page];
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
                    key: Key('$keyPrefix-panel-$page-$i'),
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
      case StoryScene.shatter:
        _shatter(c, s);
      case StoryScene.restore:
        _restore(c, s);
      case StoryScene.relight:
        _city(c, s, lightsOut: 1 - (age / 2.2).clamp(0.0, 1.0), virus: false);
      case StoryScene.ascend:
        _ascend(c, s);
      case StoryScene.dawn:
        _city(c, s, lightsOut: 0, virus: false, dawn: true);
      case StoryScene.complete:
        _complete(c, s);
      case StoryScene.collapse:
        _collapse(c, s);
      case StoryScene.origin:
        _origin(c, s);
      case StoryScene.forgotten:
        _forgotten(c, s);
      case StoryScene.rewrite:
        _rewrite(c, s);
      case StoryScene.merge:
        _merge(c, s);
      case StoryScene.trueEnd:
        _complete(
          c,
          s,
          title: 'TRUE MISSION COMPLETE',
          line: 'REVERSE B1000 CLEAR',
          friend: true,
        );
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
  /// the sky and the windows go dark as [lightsOut] goes 0 → 1. Without
  /// it, [lightsOut] above 0 leaves some windows dark (the ending turns
  /// them back on), and [dawn] lights the sky with a rising sun.
  void _city(
    Canvas c,
    Size s, {
    required double lightsOut,
    required bool virus,
    bool dawn = false,
  }) {
    final w = s.width, h = s.height;
    _sky(
      c,
      s,
      virus
          ? const Color(0xff2a0614)
          : dawn
          ? const Color(0xff163a5e)
          : const Color(0xff061a2e),
      dawn ? const Color(0xff5a3248) : const Color(0xff04070d),
    );
    final ground = h * .62;
    if (dawn) {
      // The sun coming up behind the city, rays turning slowly.
      final sun = Offset(w * .5, ground - h * .14);
      c.drawCircle(
        sun,
        h * .45,
        Paint()
          ..shader = RadialGradient(
            colors: [_gold.withValues(alpha: .55), _gold.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: sun, radius: h * .45)),
      );
      for (var k = 0; k < 10; k++) {
        final dir = math.pi + (k + .5) * math.pi / 10 + .04 * math.sin(time);
        c.drawLine(
          sun + Offset.fromDirection(dir, h * .16),
          sun + Offset.fromDirection(dir, h * .36),
          _stroke
            ..color = _gold.withValues(alpha: .35)
            ..strokeWidth = 2,
        );
      }
      c.drawCircle(sun, h * .12, Paint()..color = const Color(0xffffe7a8));
    }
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
          final off =
              (virus || lightsOut > 0) && rnd.nextDouble() < lightsOut * 1.15;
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
    if (dawn) return;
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
    const labels = ['B1', 'B10', 'B100', '…', 'B1000'];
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
    _text(c, 'B1000', Offset(center.dx - 16, center.dy - h * .16), _gold, 11);
  }

  /// The virus core at B1000 breaking apart: shards fly out from a white
  /// flash, rings spread, and the red fades as [age] grows.
  void _shatter(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final k = (age / 1.6).clamp(0.0, 1.0);
    _sky(
      c,
      s,
      Color.lerp(const Color(0xff2a0614), const Color(0xff07243a), k)!,
      const Color(0xff04070d),
    );
    final core = Offset(w * .62, h * .3);
    final cr = h * .11;
    // Rings from the blast.
    for (var j = 0; j < 3; j++) {
      final t = ((time * .7 + j / 3) % 1);
      c.drawCircle(
        core,
        cr * (1 + 3 * t),
        _stroke
          ..color = Colors.white.withValues(alpha: .5 * (1 - t))
          ..strokeWidth = 2,
      );
    }
    // Shards of the spiked shell flying apart.
    final rnd = math.Random(11);
    for (var j = 0; j < 18; j++) {
      final dir = j * math.pi * 2 / 18 + rnd.nextDouble() * .3;
      final dist = cr * (.6 + 2.6 * k * (.6 + rnd.nextDouble() * .6));
      final at = core + Offset.fromDirection(dir, dist);
      final size = cr * (.18 + rnd.nextDouble() * .16) * (1 - .5 * k);
      final shard = Path()
        ..moveTo(at.dx + size, at.dy)
        ..lineTo(at.dx - size * .6, at.dy - size * .7)
        ..lineTo(at.dx - size * .3, at.dy + size * .8)
        ..close();
      c.save();
      c.translate(at.dx, at.dy);
      c.rotate(dir + time * (j.isEven ? 1 : -1));
      c.translate(-at.dx, -at.dy);
      c.drawPath(shard, Paint()..color = _red.withValues(alpha: 1 - .6 * k));
      c.restore();
    }
    // The flash where the core was.
    c.drawCircle(
      core,
      cr * (1.6 - .6 * k),
      Paint()
        ..shader = RadialGradient(
          colors: [Colors.white, _gold.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: core, radius: cr * 1.6)),
    );
    // The player's ship, holding its fire, on the left.
    final a = Offset(w * .2, h * .3 + 3 * math.sin(time * 3));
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
    _text(c, 'B1000', Offset(w * .05, h * .05), _gold, 11);
  }

  /// The cross-section of cyber space again, the layers turning from red
  /// back to blue from the bottom up as [age] grows.
  void _restore(Canvas c, Size s) {
    final w = s.width, h = s.height;
    _sky(c, s, const Color(0xff07243a), const Color(0xff04101c));
    final bottom = h * .64;
    const labels = ['B1', 'B10', 'B100', '…', 'B1000'];
    final n = labels.length;
    for (var k = 0; k < n; k++) {
      final y = h * .07 + (bottom - h * .07) * k / (n - 1);
      final inset = w * (.05 + k * .05);
      // Each layer flips once the wave from the bottom reaches it.
      final reach = (age / 2.4 * n - (n - 1 - k)).clamp(0.0, 1.0);
      final color = Color.lerp(_red, _cyan, reach)!;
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
    }
    // The freed core at the bottom glows blue; data rises from it.
    final core = Offset(w / 2, bottom + 2);
    c.drawCircle(
      core,
      h * .09,
      Paint()
        ..shader = RadialGradient(colors: [_cyan, _cyan.withValues(alpha: 0)])
            .createShader(Rect.fromCircle(center: core, radius: h * .09)),
    );
    for (var j = 0; j < 4; j++) {
      final t = (time * .45 + j / 4) % 1;
      final y = bottom - (bottom - h * .07) * t;
      final x = w / 2 + (j - 1.5) * w * .06;
      c.drawLine(
        Offset(x, y + 12),
        Offset(x, y),
        _stroke
          ..color = Colors.white.withValues(alpha: .8 * (1 - t))
          ..strokeWidth = 2,
      );
    }
  }

  /// Heading home: the ship climbs, the depth counter running back up to
  /// B1 while light lines stream down past it.
  void _ascend(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final k = (age / 3).clamp(0.0, 1.0);
    _sky(
      c,
      s,
      Color.lerp(const Color(0xff07243a), const Color(0xff1c5070), k)!,
      const Color(0xff030812),
    );
    for (var j = 0; j < 14; j++) {
      final x = w * ((j * 37 % 100) / 100);
      final t = (time * (.8 + j % 3 * .3) + j * .13) % 1;
      final y = -20 + (h * .7) * t;
      c.drawLine(
        Offset(x, y),
        Offset(x, y + 16 + j % 4 * 6),
        _stroke
          ..color = _cyan.withValues(alpha: .45)
          ..strokeWidth = 1,
      );
    }
    final ship = Offset(w / 2, h * .36 + 3 * math.sin(time * 3));
    // Exhaust trailing down.
    c.drawLine(
      ship.translate(0, 8),
      ship.translate(0, 26 + 6 * math.sin(time * 12)),
      _stroke
        ..color = _gold
        ..strokeWidth = 4,
    );
    final path = Path()
      ..moveTo(ship.dx, ship.dy - 14)
      ..lineTo(ship.dx + 14, ship.dy + 10)
      ..lineTo(ship.dx, ship.dy + 5)
      ..lineTo(ship.dx - 14, ship.dy + 10)
      ..close();
    c.drawPath(path, Paint()..color = const Color(0xff136988));
    c.drawPath(
      path,
      _stroke
        ..color = _cyan
        ..strokeWidth = 1.6,
    );
    final floor = (maxFloor - (maxFloor - 1) * Curves.easeIn.transform(k))
        .round();
    _text(c, 'B$floor', Offset(w * .06, h * .06), _gold, 13);
  }

  /// The last panel: MISSION COMPLETE in a frame, with a slow glow.
  /// With [friend], the first guardian floats beside the frame.
  void _complete(
    Canvas c,
    Size s, {
    String title = 'MISSION COMPLETE',
    String line = 'B1000 CLEAR',
    bool friend = false,
  }) {
    final w = s.width, h = s.height;
    _sky(c, s, const Color(0xff061a2e), const Color(0xff04070d));
    final glow = .6 + .4 * math.sin(time * 2);
    final center = Offset(w / 2, h * .28);
    c.drawCircle(
      center,
      w * .4,
      Paint()
        ..shader = RadialGradient(
          colors: [
            _cyan.withValues(alpha: .25 * glow),
            _cyan.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: w * .4)),
    );
    final box = Rect.fromCenter(center: center, width: w * .7, height: h * .26);
    c.drawRect(box, Paint()..color = const Color(0xcc04121c));
    c.drawRect(
      box,
      _stroke
        ..color = _cyan
        ..strokeWidth = 2,
    );
    _centerText(
      c,
      title,
      center.translate(0, -h * .035),
      _gold,
      16,
      maxWidth: box.width - 16,
    );
    _centerText(
      c,
      line,
      center.translate(0, h * .06),
      _cyan,
      11,
      maxWidth: box.width - 16,
    );
    if (friend) {
      _guardian(
        c,
        Offset(box.right - 4, box.top - 2 + 3 * math.sin(time * 2)),
        h * .09,
        _cyan,
      );
    }
  }

  /// The first guardian: a small diamond of light with one round eye.
  void _guardian(Canvas c, Offset at, double r, Color color) {
    c.drawCircle(
      at,
      r * 2.4,
      Paint()
        ..shader = RadialGradient(
          colors: [color.withValues(alpha: .45), color.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: at, radius: r * 2.4)),
    );
    final body = Path()
      ..moveTo(at.dx, at.dy - r)
      ..lineTo(at.dx + r, at.dy)
      ..lineTo(at.dx, at.dy + r)
      ..lineTo(at.dx - r, at.dy)
      ..close();
    c.drawPath(body, Paint()..color = const Color(0xff0f2233));
    c.drawPath(
      body,
      _stroke
        ..color = color
        ..strokeWidth = 2,
    );
    c.drawCircle(at, r * .34, Paint()..color = Colors.white);
    c.drawCircle(
      at.translate(r * .1 * math.sin(time * 1.6), 0),
      r * .16,
      Paint()..color = const Color(0xff0f2233),
    );
  }

  /// 裏B1000: an upside-down city hangs above while the huge red shell
  /// crumbles, its plates sinking away as [age] grows.
  void _collapse(Canvas c, Size s) {
    final w = s.width, h = s.height;
    _sky(c, s, const Color(0xff3a0a10), const Color(0xff0a0306));
    final rnd = math.Random(5);
    for (var x = 0.0; x < w;) {
      final bw = w * (.05 + rnd.nextDouble() * .06);
      final bh = h * (.05 + rnd.nextDouble() * .16);
      final rect = Rect.fromLTWH(x, 0, bw - 3, bh);
      c.drawRect(rect, Paint()..color = const Color(0xff1c080c));
      c.drawRect(
        rect,
        _stroke
          ..color = _red.withValues(alpha: .4)
          ..strokeWidth = 1,
      );
      x += bw;
    }
    final k = (age / 2.6).clamp(0.0, 1.0);
    final core = Offset(w / 2, h * .38);
    final cr = h * .2;
    for (var j = 0; j < 14; j++) {
      // Plates let go one after another and sink.
      final drop = ((k * 1.8) - j * .055).clamp(0.0, 1.0);
      final dir = j * math.pi * 2 / 14;
      final at =
          core +
          Offset.fromDirection(dir, cr * (1 + .25 * drop)) +
          Offset(0, h * .4 * drop * drop);
      c.save();
      c.translate(at.dx, at.dy);
      c.rotate(dir + drop * (j.isEven ? 1.4 : -1.4));
      final plate = Path()
        ..moveTo(cr * .34, 0)
        ..lineTo(-cr * .14, -cr * .24)
        ..lineTo(-cr * .14, cr * .24)
        ..close();
      final fade = 1 - .75 * drop;
      c.drawPath(
        plate,
        Paint()..color = const Color(0xff5a0a20).withValues(alpha: fade),
      );
      c.drawPath(
        plate,
        _stroke
          ..color = _red.withValues(alpha: fade)
          ..strokeWidth = 1.6,
      );
      c.restore();
    }
    // The light that was inside begins to show.
    c.drawCircle(
      core,
      cr * .9,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Color.lerp(_red, Colors.white, k)!,
            _red.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: core, radius: cr * .9)),
    );
  }

  /// What was left inside: the first guardian, small and dim, the oldest
  /// line of code beside it.
  void _origin(Canvas c, Size s) {
    final w = s.width, h = s.height;
    _sky(c, s, const Color(0xff120a16), const Color(0xff05060b));
    final at = Offset(w * .5, h * .3 + 3 * math.sin(time * 1.6));
    for (var j = 0; j < 3; j++) {
      final t = (time * .25 + j / 3) % 1;
      c.drawCircle(
        at,
        h * (.1 + .3 * t),
        _stroke
          ..color = _gold.withValues(alpha: .4 * (1 - t))
          ..strokeWidth = 1.2,
      );
    }
    _guardian(c, at, h * .11, _gold);
    _text(c, 'guardian_000.prg', Offset(w * .06, h * .06), _gold, 11);
    _text(c, 'protect(GRID);', Offset(w * .06, h * .14), Colors.white70, 11);
  }

  /// Left behind on the reverse side: the guardian alone on a dark floor
  /// far below the lit front side, its colour turning red.
  void _forgotten(Canvas c, Size s) {
    final w = s.width, h = s.height;
    _sky(c, s, const Color(0xff0a1a28), const Color(0xff16040a));
    // The front side, bright and out of reach.
    for (var j = 0; j < 9; j++) {
      final x = w * (.06 + j * .11);
      c.drawLine(
        Offset(x, h * .05),
        Offset(x + w * .07, h * .05),
        _stroke
          ..color = _cyan.withValues(alpha: .5 + .3 * math.sin(time * 2 + j))
          ..strokeWidth = 3,
      );
    }
    final ground = h * .56;
    c.drawLine(
      Offset(w * .1, ground),
      Offset(w * .9, ground),
      _stroke
        ..color = _red.withValues(alpha: .5)
        ..strokeWidth = 1.5,
    );
    // Dust falling past it, year after year.
    for (var j = 0; j < 18; j++) {
      final t = (time * .12 + j * .137) % 1;
      c.drawCircle(
        Offset(
          w * ((j * 53 % 100) / 100) + 6 * math.sin(time + j),
          h * .1 + (ground - h * .1) * t,
        ),
        1.2,
        Paint()..color = Colors.white.withValues(alpha: .35 * (1 - t)),
      );
    }
    final turned = (age / 3).clamp(0.0, 1.0);
    _guardian(
      c,
      Offset(w * .5, ground - h * .1),
      h * .08,
      Color.lerp(_gold, _red, turned)!,
    );
  }

  /// Rewriting the broken code: red lines turn blue from the top down, a
  /// gold chip slotted in beside them.
  void _rewrite(Canvas c, Size s) {
    final w = s.width, h = s.height;
    _sky(c, s, const Color(0xff071c2a), const Color(0xff04080d));
    const lines = [
      'while (alone) {',
      '  attack(ALL);',
      '}',
      'remember(GRID);',
      'protect(EVERYONE);',
    ];
    for (var j = 0; j < lines.length; j++) {
      final k = ((age - .4 - j * .5) / .4).clamp(0.0, 1.0);
      final y = h * (.07 + j * .105);
      // The old lines are struck through; the new ones are written in.
      final old = j < 3;
      if (!old && k == 0) continue;
      final color = old
          ? Color.lerp(_red, _red.withValues(alpha: .35), k)!
          : _cyan;
      final text = old
          ? lines[j]
          : lines[j].substring(0, (lines[j].length * k).ceil());
      _text(c, text, Offset(w * .08, y), color, 12);
      if (old && k > 0) {
        c.drawLine(
          Offset(w * .08, y + 8),
          Offset(w * (.08 + .38 * k), y + 8),
          _stroke
            ..color = _red.withValues(alpha: .7)
            ..strokeWidth = 1.5,
        );
      }
    }
    // The last chip clicks into its slot.
    final slot = Rect.fromCenter(
      center: Offset(w * .8, h * .32),
      width: h * .22,
      height: h * .32,
    );
    c.drawRect(
      slot,
      _stroke
        ..color = _cyan.withValues(alpha: .7)
        ..strokeWidth = 1.5,
    );
    final t = Curves.easeOutCubic.transform((age / .7).clamp(0.0, 1.0));
    final chip = slot.deflate(4).shift(Offset(0, -h * .4 * (1 - t)));
    c.drawRect(chip, Paint()..color = _gold);
    c.drawRect(
      Rect.fromLTWH(chip.left + 4, chip.top + 5, chip.width - 8, 4),
      Paint()..color = const Color(0xff04121c),
    );
  }

  /// Front and reverse joined: the red half below turns blue as a beam runs
  /// through the line between the two worlds.
  void _merge(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final k = (age / 2.6).clamp(0.0, 1.0);
    final low = Color.lerp(_red, _cyan, k)!;
    _sky(
      c,
      s,
      const Color(0xff07243a),
      Color.lerp(const Color(0xff2a0614), const Color(0xff07243a), k)!,
    );
    final mid = h * .33;
    final rnd = math.Random(9);
    for (var x = w * .02; x < w * .98;) {
      final bw = w * (.05 + rnd.nextDouble() * .05);
      final bh = h * (.08 + rnd.nextDouble() * .18);
      for (final up in [true, false]) {
        final rect = Rect.fromLTWH(x, up ? mid - bh : mid, bw - 3, bh);
        c.drawRect(rect, Paint()..color = const Color(0xff0d1726));
        c.drawRect(
          rect,
          _stroke
            ..color = (up ? _cyan : low).withValues(alpha: .6)
            ..strokeWidth = 1,
        );
      }
      x += bw;
    }
    c.drawLine(
      Offset(w * .5 * (1 - k), mid),
      Offset(w * (.5 + .5 * k), mid),
      _stroke
        ..color = Colors.white
        ..strokeWidth = 2.5,
    );
    // Data crosses between the two worlds.
    for (var j = 0; j < 8; j++) {
      final t = (time * .4 + j / 8) % 1;
      final y = mid + (j.isEven ? -1 : 1) * h * .24 * (1 - 2 * t);
      c.drawCircle(
        Offset(w * (.1 + j * .115), y),
        2.4,
        Paint()..color = _gold.withValues(alpha: k),
      );
    }
  }

  /// [s] centred on [center], shrunk to fit [maxWidth].
  void _centerText(
    Canvas c,
    String s,
    Offset center,
    Color color,
    double size, {
    double maxWidth = double.infinity,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          fontFamily: appFont,
          fontSize: size,
          fontWeight: FontWeight.bold,
          letterSpacing: 2,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final k = tp.width > maxWidth ? maxWidth / tp.width : 1.0;
    c.save();
    c.translate(center.dx, center.dy);
    c.scale(k);
    tp.paint(c, Offset(-tp.width / 2, -tp.height / 2));
    c.restore();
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
