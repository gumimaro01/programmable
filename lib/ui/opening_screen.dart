import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../audio/sound.dart';
import 'opening_story.dart';
import 'theme.dart';

/// Shows the opening screen until the player taps, then fades to [child]
/// (ホーム, or the tutorial on the first start). [child] is only built
/// after the tap, so its music and timers start with it.
class OpeningGate extends StatefulWidget {
  const OpeningGate({super.key, required this.child});
  final Widget child;

  @override
  State<OpeningGate> createState() => _OpeningGateState();
}

class _OpeningGateState extends State<OpeningGate> {
  bool _started = false;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: Duration(
      milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 450,
    ),
    child: _started
        ? KeyedSubtree(key: const ValueKey('app'), child: widget.child)
        : OpeningScreen(
            key: const ValueKey('opening-screen'),
            onStart: () => setState(() => _started = true),
          ),
  );
}

/// The opening: first the title screen, "PROGRAMMABLE" typed out over a
/// boot log and a grid, in the colours of the chosen design; a tap there
/// plays the story as a comic ([storyPages]). Drawn only with text and
/// paint.
///
/// The first [autoPanels] panels come on their own every [panelSeconds];
/// after that each tap shows the next panel. A tap after the last panel,
/// or SKIP, calls [onStart]. Every tap clicks.
///
/// The ホーム music plays from here. On phones it starts with the app; on
/// the web it starts on the first tap, since browsers allow no sound
/// before one (see [Sound.unlock]).
class OpeningScreen extends StatefulWidget {
  const OpeningScreen({super.key, required this.onStart});
  final VoidCallback onStart;

  @override
  State<OpeningScreen> createState() => _OpeningScreenState();
}

const _title = 'PROGRAMMABLE';

const _bootLog = [
  '> BOOT  kernel ........ OK',
  '> LOAD  chips ......... OK',
  '> LINK  cyber space ... OK',
  '> READY',
];

/// Seconds a story panel stays before the next one comes on its own (only
/// up to the third panel; after that each panel waits for a tap).
const double panelSeconds = 4.5;

/// Panels that come on their own; later ones wait for a tap.
const int autoPanels = 3;

class _OpeningScreenState extends State<OpeningScreen>
    with SingleTickerProviderStateMixin, MusicZone {
  @override
  Bgm get music => Bgm.lobby;

  /// Intro: the title types in over [_intro], the log lines follow.
  static const _intro = Duration(milliseconds: 1800);

  /// Seconds since the screen opened.
  double _t = 0;

  /// Whether the title has been tapped and the story is playing.
  bool _inStory = false;

  /// The story page and how many of its panels are up.
  int _page = 0, _shown = 1;

  /// When the title or the newest panel came up, in [_t] seconds.
  double _since = 0;

  /// Panels shown so far in the whole story.
  int get _panelsSoFar {
    var n = _shown;
    for (var i = 0; i < _page; i++) {
      n += storyPages[i].length;
    }
    return n;
  }

  late final Ticker _ticker = createTicker((elapsed) {
    setState(() => _t = elapsed.inMicroseconds / 1e6);
    if (_inStory && _panelsSoFar < autoPanels && _t - _since >= panelSeconds) {
      _next(sound: false);
    }
  });
  bool _tapped = false;

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  /// Starts the story from the title.
  void _play() {
    Sound.fx(Sfx.open);
    setState(() {
      _inStory = true;
      _since = _t;
    });
  }

  /// Shows the next panel or page; after the last panel, starts the game.
  void _next({bool sound = true}) {
    if (_shown == storyPages[_page].length && _page == storyPages.length - 1) {
      _start();
      return;
    }
    if (sound) Sound.fx(Sfx.tap);
    setState(() {
      _since = _t;
      if (_shown < storyPages[_page].length) {
        _shown++;
      } else {
        _page++;
        _shown = 1;
      }
    });
  }

  void _tap() => _inStory ? _next() : _play();

  void _start() {
    if (_tapped) return;
    _tapped = true;
    Sound.fx(Sfx.open);
    widget.onStart();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final still = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      backgroundColor: p.bg,
      body: GestureDetector(
        key: const Key('opening'),
        behavior: HitTestBehavior.opaque,
        onTap: _tap,
        child: Builder(
          builder: (context) {
            // Reduced motion: everything shown at once, nothing moves.
            final t = still ? 0.0 : _t;
            final shown = still ? 0.0 : _t - _since;
            final intro = still
                ? 1.0
                : (shown * 1000 / _intro.inMilliseconds).clamp(0.0, 1.0);
            return CustomPaint(
              painter: _GridPainter(p, t),
              child: SafeArea(
                child: _inStory ? _story(p, t, shown) : _content(p, t, intro),
              ),
            );
          },
        ),
      ),
    );
  }

  /// The story page with its page number, a tap hint and SKIP.
  Widget _story(AppPalette p, double t, double age) {
    final label = TextStyle(
      fontFamily: appFont,
      fontSize: Fs.caption,
      letterSpacing: 2,
      color: p.muted,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('STORY  ${_page + 1} / ${storyPages.length}', style: label),
              const Spacer(),
              TextButton(
                key: const Key('opening-skip'),
                onPressed: _start,
                child: Text('SKIP >>', style: label.copyWith(color: p.accent)),
              ),
            ],
          ),
          Expanded(
            child: StoryPage(
              key: ValueKey('story-page-$_page'),
              page: _page,
              shown: _shown,
              age: age,
              time: t,
            ),
          ),
          const SizedBox(height: 8),
          Opacity(
            opacity: 0.45 + 0.55 * (0.5 + 0.5 * math.cos(t * 3.4)),
            child: Text(
              'TAP >',
              textAlign: TextAlign.right,
              style: label.copyWith(color: p.ink),
            ),
          ),
        ],
      ),
    );
  }

  Widget _content(AppPalette p, double t, double intro) {
    final typed = (_title.length * math.min(1.0, intro * 1.6)).floor();
    final cursorOn = (t * 2).floor().isEven;
    final logShown = ((intro - 0.5) / 0.5 * _bootLog.length).ceil().clamp(
      0,
      _bootLog.length,
    );
    final ready = intro >= 1;
    final titleStyle = TextStyle(
      fontFamily: appFont,
      fontSize: 38,
      fontWeight: FontWeight.w900,
      letterSpacing: 3,
      color: p.ink,
      shadows: p.glow
          ? [Shadow(color: p.accent.withValues(alpha: 0.8), blurRadius: 18)]
          : null,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          const Spacer(flex: 3),
          _Frame(
            p: p,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: _title.substring(0, typed)),
                        // Untyped letters keep their space so the title
                        // does not shift while it types in.
                        TextSpan(
                          text: _title.substring(typed),
                          style: const TextStyle(color: Colors.transparent),
                        ),
                        TextSpan(
                          text: '_',
                          style: TextStyle(
                            color: cursorOn ? p.accent : Colors.transparent,
                            shadows: const [],
                          ),
                        ),
                      ],
                    ),
                    key: const Key('opening-title'),
                    style: titleStyle,
                    semanticsLabel: _title,
                  ),
                ),
                const SizedBox(height: 6),
                Opacity(
                  opacity: ((intro - 0.55) / 0.25).clamp(0.0, 1.0),
                  child: Text(
                    'プログラマブル',
                    style: TextStyle(
                      fontFamily: appFont,
                      fontSize: Fs.title,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 8,
                      color: p.accent,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          SizedBox(
            height: _bootLog.length * 18.0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < logShown; i++)
                  Text(
                    _bootLog[i],
                    style: TextStyle(
                      fontFamily: appFont,
                      fontSize: Fs.caption,
                      height: 1.6,
                      color: i == _bootLog.length - 1 ? p.accent : p.muted,
                    ),
                  ),
              ],
            ),
          ),
          const Spacer(flex: 2),
          Opacity(
            // Breathes once the boot log is done.
            opacity: ready ? 0.45 + 0.55 * (0.5 + 0.5 * math.cos(t * 3.4)) : 0,
            child: Column(
              children: [
                Text(
                  'TAP TO START',
                  style: TextStyle(
                    fontFamily: appFont,
                    fontSize: Fs.title,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 4,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '画面をタップしてスタート',
                  style: TextStyle(
                    fontFamily: appFont,
                    fontSize: Fs.caption,
                    color: p.muted,
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
        ],
      ),
    );
  }
}

/// The box around the title: a panel with corner brackets, styled by the
/// design (glowing on ターミナル, hard lines on モノクロ, soft on ブループリント).
class _Frame extends StatelessWidget {
  const _Frame({required this.p, required this.child});
  final AppPalette p;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: _CornerPainter(p.accent),
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 26, 16, 22),
      decoration: BoxDecoration(
        color: p.surface.withValues(alpha: p.dark ? 0.7 : 0.85),
        borderRadius: p.br,
        border: Border.all(color: p.line, width: p.border),
        boxShadow: p.glowOf(p.accent, blur: 24),
      ),
      child: child,
    ),
  );
}

class _CornerPainter extends CustomPainter {
  const _CornerPainter(this.color);
  final Color color;

  @override
  void paint(Canvas c, Size s) {
    const l = 14.0, o = -5.0;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final path = Path()
      ..moveTo(o, o + l)
      ..lineTo(o, o)
      ..lineTo(o + l, o)
      ..moveTo(s.width - o - l, o)
      ..lineTo(s.width - o, o)
      ..lineTo(s.width - o, o + l)
      ..moveTo(s.width - o, s.height - o - l)
      ..lineTo(s.width - o, s.height - o)
      ..lineTo(s.width - o - l, s.height - o)
      ..moveTo(o + l, s.height - o)
      ..lineTo(o, s.height - o)
      ..lineTo(o, s.height - o - l);
    c.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_CornerPainter old) => old.color != color;
}

/// Background: a faint grid drifting down, with a scan line passing over.
class _GridPainter extends CustomPainter {
  const _GridPainter(this.p, this.t);
  final AppPalette p;
  final double t;

  @override
  void paint(Canvas c, Size s) {
    const step = 28.0;
    final grid = Paint()
      ..color = p.dark
          ? p.accent.withValues(alpha: 0.07)
          // モノクロ draws its lines in ink, so keep them faint.
          : p.line.withValues(alpha: p.design == DesignTheme.mono ? 0.07 : 0.6)
      ..strokeWidth = 1;
    final shift = (t * 10) % step;
    for (var x = (s.width % step) / 2; x < s.width; x += step) {
      c.drawLine(Offset(x, 0), Offset(x, s.height), grid);
    }
    for (var y = shift - step; y < s.height; y += step) {
      c.drawLine(Offset(0, y), Offset(s.width, y), grid);
    }
    // Scan line: one sweep every 4 seconds.
    final y = (t / 4 % 1) * (s.height + 80) - 40;
    final rect = Rect.fromLTWH(0, y - 40, s.width, 80);
    c.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            p.accent.withValues(alpha: 0),
            p.accent.withValues(alpha: p.dark ? 0.10 : 0.06),
            p.accent.withValues(alpha: 0),
          ],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_GridPainter old) => true;
}
