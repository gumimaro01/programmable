import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../audio/sound.dart';
import 'opening_story.dart';
import 'theme.dart';

/// Seconds a story panel stays before the next one comes on its own (only
/// up to the third panel; after that each panel waits for a tap).
const double panelSeconds = 4.5;

/// Panels that come on their own; later ones wait for a tap.
const int autoPanels = 3;

/// Plays a story ([pages]) as a comic: the first [autoPanels] panels come
/// on their own every [panelSeconds]; after that each tap shows the next
/// panel. A tap after the last panel, or SKIP, calls [onDone] (once).
/// Used by the opening and by the ending after B1000.
class StoryPlayer extends StatefulWidget {
  const StoryPlayer({
    super.key,
    required this.pages,
    required this.onDone,
    this.keyPrefix = 'story',
    this.skipKey = const Key('opening-skip'),
    this.title = 'STORY',
  });

  final List<List<StoryPanel>> pages;
  final VoidCallback onDone;

  /// Panels are keyed `<keyPrefix>-panel-<page>-<panel>`.
  final String keyPrefix;
  final Key skipKey;

  /// Shown before the page number, as in "STORY  1 / 2".
  final String title;

  @override
  State<StoryPlayer> createState() => _StoryPlayerState();
}

class _StoryPlayerState extends State<StoryPlayer>
    with SingleTickerProviderStateMixin {
  /// Seconds since the story started.
  double _t = 0;

  /// The story page and how many of its panels are up.
  int _page = 0, _shown = 1;

  /// When the newest panel came up, in [_t] seconds.
  double _since = 0;

  bool _done = false;

  List<List<StoryPanel>> get _pages => widget.pages;

  /// Panels shown so far in the whole story.
  int get _panelsSoFar {
    var n = _shown;
    for (var i = 0; i < _page; i++) {
      n += _pages[i].length;
    }
    return n;
  }

  late final Ticker _ticker = createTicker((elapsed) {
    setState(() => _t = elapsed.inMicroseconds / 1e6);
    if (_panelsSoFar < autoPanels && _t - _since >= panelSeconds) {
      _next(sound: false);
    }
  });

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

  /// Shows the next panel or page; after the last panel, ends the story.
  void _next({bool sound = true}) {
    if (_shown == _pages[_page].length && _page == _pages.length - 1) {
      _finish();
      return;
    }
    if (sound) Sound.fx(Sfx.tap);
    setState(() {
      _since = _t;
      if (_shown < _pages[_page].length) {
        _shown++;
      } else {
        _page++;
        _shown = 1;
      }
    });
  }

  void _finish() {
    if (_done) return;
    _done = true;
    Sound.fx(Sfx.open);
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final still = MediaQuery.disableAnimationsOf(context);
    // Reduced motion: everything shown at once, nothing moves.
    final t = still ? 0.0 : _t;
    final age = still ? 0.0 : _t - _since;
    final label = TextStyle(
      fontFamily: appFont,
      fontSize: Fs.caption,
      letterSpacing: 2,
      color: p.muted,
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _next,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  '${widget.title}  ${_page + 1} / ${_pages.length}',
                  style: label,
                ),
                const Spacer(),
                TextButton(
                  key: widget.skipKey,
                  onPressed: _finish,
                  child: Text(
                    'SKIP >>',
                    style: label.copyWith(color: p.accent),
                  ),
                ),
              ],
            ),
            Expanded(
              child: StoryPage(
                key: ValueKey('${widget.keyPrefix}-page-$_page'),
                pages: _pages,
                keyPrefix: widget.keyPrefix,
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
      ),
    );
  }
}

/// A story on its own screen, over the drifting grid: the ending after
/// B1000 is cleared, and replays from 設定. [onDone] runs after the last
/// panel or SKIP; by default it closes the screen.
class StoryScreen extends StatefulWidget {
  const StoryScreen({
    super.key,
    required this.pages,
    this.onDone,
    this.keyPrefix = 'story',
    this.title = 'STORY',
  });

  /// The ending, shown once after the last floor is cleared.
  const StoryScreen.ending({super.key, this.onDone})
    : pages = endingPages,
      keyPrefix = 'ending',
      title = 'ENDING';

  /// The story after 裏B1000, shown once.
  const StoryScreen.reverseEnding({super.key, this.onDone})
    : pages = reverseEndingPages,
      keyPrefix = 'reverse-ending',
      title = 'TRUE ENDING';

  final List<List<StoryPanel>> pages;
  final void Function(BuildContext context)? onDone;
  final String keyPrefix, title;

  @override
  State<StoryScreen> createState() => _StoryScreenState();
}

class _StoryScreenState extends State<StoryScreen>
    with SingleTickerProviderStateMixin, MusicZone {
  @override
  Bgm get music => Bgm.lobby;

  double _t = 0;
  late final Ticker _ticker = createTicker(
    (elapsed) => setState(() => _t = elapsed.inMicroseconds / 1e6),
  );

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

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final still = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      backgroundColor: p.bg,
      body: CustomPaint(
        key: Key('${widget.keyPrefix}-screen'),
        painter: StoryGridPainter(p, still ? 0 : _t),
        child: SafeArea(
          child: StoryPlayer(
            pages: widget.pages,
            keyPrefix: widget.keyPrefix,
            skipKey: Key('${widget.keyPrefix}-skip'),
            title: widget.title,
            onDone: () {
              final done = widget.onDone;
              if (done != null) {
                done(context);
              } else {
                Navigator.of(context).maybePop();
              }
            },
          ),
        ),
      ),
    );
  }
}

/// Background: a faint grid drifting down, with a scan line passing over.
class StoryGridPainter extends CustomPainter {
  const StoryGridPainter(this.p, this.t);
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
  bool shouldRepaint(StoryGridPainter old) => true;
}
