import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../audio/sound.dart';
import 'theme.dart';

/// Shows the opening screen when the app starts, then [child] after the
/// player taps.
class OpeningGate extends StatefulWidget {
  const OpeningGate({super.key, required this.child});
  final Widget child;

  @override
  State<OpeningGate> createState() => _OpeningGateState();
}

class _OpeningGateState extends State<OpeningGate> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 450),
    child: _open
        ? KeyedSubtree(key: const ValueKey('game'), child: widget.child)
        : OpeningScreen(
            key: const ValueKey('opening'),
            onStart: () => setState(() => _open = true),
          ),
  );
}

/// The title screen: a neon grid running into the distance, the logo with
/// a little glitch, boot log lines typing out and "TAP TO START".
class OpeningScreen extends StatefulWidget {
  const OpeningScreen({super.key, required this.onStart});
  final VoidCallback onStart;

  @override
  State<OpeningScreen> createState() => _OpeningScreenState();
}

class _OpeningScreenState extends State<OpeningScreen>
    with SingleTickerProviderStateMixin, MusicZone {
  @override
  Bgm get music => Bgm.lobby;

  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 60),
  )..repeat();
  bool _started = false;

  static const _boot = [
    '> BIOS CHECK ............ OK',
    '> MOUNT /dev/chip0 ...... OK',
    '> LOAD kernel.prg ....... OK',
    '> LINK NETWORK .......... OK',
    '> SYSTEM READY',
  ];

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  void _start() {
    if (_started) return;
    _started = true;
    Sound.fx(Sfx.dive);
    widget.onStart();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final still = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      key: const Key('opening'),
      backgroundColor: const Color(0xff03060f),
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _start,
        child: AnimatedBuilder(
          animation: _clock,
          builder: (context, _) {
            final t = still ? 30.0 : _clock.value * 60;
            return Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(painter: _GridPainter(t, p.accent)),
                SafeArea(
                  child: Column(
                    children: [
                      const Spacer(flex: 3),
                      _Logo(time: t, accent: p.accent, still: still),
                      const SizedBox(height: 8),
                      Text(
                        'プログラマブル',
                        style: TextStyle(
                          color: p.accent.withValues(alpha: .85),
                          fontSize: Fs.body,
                          letterSpacing: 8,
                        ),
                      ),
                      const Spacer(flex: 2),
                      Opacity(
                        opacity: still
                            ? 1
                            : 0.35 + 0.65 * (0.5 + 0.5 * math.sin(t * 4)),
                        child: Text(
                          'TAP TO START',
                          key: const Key('tap-to-start'),
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: Fs.heading,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 6,
                            shadows: [Shadow(color: p.accent, blurRadius: 14)],
                          ),
                        ),
                      ),
                      const SizedBox(height: 28),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        child: _BootLog(
                          lines: _boot,
                          time: still ? 99 : t,
                          color: p.accent,
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo({required this.time, required this.accent, required this.still});
  final double time;
  final Color accent;
  final bool still;

  @override
  Widget build(BuildContext context) {
    // A short glitch every few seconds: the logo splits into a cyan and a
    // magenta copy for a moment.
    final phase = time % 3.2;
    final glitch = !still && phase < 0.14;
    final shift = glitch ? 3.0 + 3 * math.sin(time * 90) : 0.0;
    TextStyle style(Color c) => TextStyle(
      color: c,
      fontSize: 40,
      fontWeight: FontWeight.w900,
      letterSpacing: 3,
    );
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Stack(
          children: [
            if (glitch) ...[
              Transform.translate(
                offset: Offset(-shift, 0),
                child: Text(
                  'PROGRAMMABLE',
                  style: style(const Color(0xccff2bd6)),
                ),
              ),
              Transform.translate(
                offset: Offset(shift, 0),
                child: Text(
                  'PROGRAMMABLE',
                  style: style(const Color(0xcc22f3ff)),
                ),
              ),
            ],
            Text(
              'PROGRAMMABLE',
              key: const Key('opening-logo'),
              style: style(Colors.white).copyWith(
                shadows: [
                  Shadow(color: accent, blurRadius: 18),
                  Shadow(color: accent, blurRadius: 36),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Boot log lines typing out one after another.
class _BootLog extends StatelessWidget {
  const _BootLog({
    required this.lines,
    required this.time,
    required this.color,
  });
  final List<String> lines;
  final double time;
  final Color color;

  @override
  Widget build(BuildContext context) {
    const perChar = 0.025, gap = 0.25;
    var at = 0.4;
    final shown = <String>[];
    for (final l in lines) {
      final chars = ((time - at) / perChar).floor().clamp(0, l.length);
      if (time < at) break;
      shown.add(l.substring(0, chars));
      at += l.length * perChar + gap;
    }
    return SizedBox(
      height: lines.length * 16.0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final l in shown)
            Text(
              l,
              maxLines: 1,
              overflow: TextOverflow.clip,
              style: TextStyle(
                color: color.withValues(alpha: .7),
                fontSize: 11,
                height: 1.4,
                fontFamily: 'monospace',
              ),
            ),
        ],
      ),
    );
  }
}

/// A neon floor grid scrolling towards the viewer under a glowing horizon,
/// with faint scanlines over everything.
class _GridPainter extends CustomPainter {
  _GridPainter(this.time, this.accent);
  final double time;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final horizon = h * .58;
    // Sky glow at the horizon.
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, horizon),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [const Color(0xff03060f), accent.withValues(alpha: .18)],
        ).createShader(Rect.fromLTWH(0, 0, w, horizon)),
    );
    final line = Paint()
      ..strokeWidth = 1.2
      ..color = accent.withValues(alpha: .55);
    canvas.drawLine(Offset(0, horizon), Offset(w, horizon), line);
    // Lines running to the vanishing point.
    final cx = w / 2;
    for (var i = -12; i <= 12; i++) {
      final x = cx + i * w * .12;
      canvas.drawLine(
        Offset(cx + i * 6.0, horizon),
        Offset(x, h),
        line..color = accent.withValues(alpha: .35),
      );
    }
    // Cross lines coming closer.
    final scroll = (time * .5) % 1;
    for (var k = 0; k < 14; k++) {
      final z = (k + 1 - scroll) / 14;
      if (z <= 0) continue;
      final y = horizon + (h - horizon) * z * z;
      canvas.drawLine(
        Offset(0, y),
        Offset(w, y),
        line..color = accent.withValues(alpha: .1 + .4 * z),
      );
    }
    // Scanlines.
    final scan = Paint()..color = const Color(0x14000000);
    for (var y = 0.0; y < h; y += 3) {
      canvas.drawRect(Rect.fromLTWH(0, y, w, 1), scan);
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) =>
      old.time != time || old.accent != accent;
}
