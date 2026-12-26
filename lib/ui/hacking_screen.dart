import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../audio/sound.dart';
import '../battle/blocks.dart';
import '../game/catalog.dart';
import 'chip_card.dart';
import 'guide.dart';
import 'widgets.dart';
import '../l10n/l10n.dart';

/// Lines of fake hacking code typed before the result, by the best rarity
/// pulled. Rarer pulls run longer code.
const Map<Rarity, int> hackLinesByRarity = {
  Rarity.c: 6,
  Rarity.uc: 9,
  Rarity.r: 13,
  Rarity.sr: 19,
  Rarity.ssr: 27,
  Rarity.lr: 36,
  Rarity.xr: 48,
  Rarity.zr: 54,
  Rarity.ur: 60,
};

/// Time for one line of code to type out.
const Duration hackLineDuration = Duration(milliseconds: 85);

/// Highest rarity among [pulled].
Rarity bestRarity(Iterable<BlockType> pulled) =>
    pulled.map(rarityOf).reduce((a, b) => a.index >= b.index ? a : b);

/// The fake hacking code for a pull whose best block is [best]: connect,
/// break in, dump and decrypt, then "ACCESS GRANTED". Its length is
/// [hackLinesByRarity]. [seed] makes it repeatable.
List<String> hackingScript(Rarity best, {int? seed}) {
  final rnd = math.Random(seed);
  final total = hackLinesByRarity[best]!;
  String hex(int digits) =>
      List.generate(digits, (_) => '0123456789ABCDEF'[rnd.nextInt(16)]).join();
  String ip() =>
      '10.${rnd.nextInt(256)}.${rnd.nextInt(256)}.${rnd.nextInt(256)}';
  final body = <String Function()>[
    () => '\$ nmap -p ${rnd.nextInt(9000) + 22} ${ip()}  open',
    () => '[ok] handshake 0x${hex(8)}',
    () => '\$ bypass --firewall layer${rnd.nextInt(9) + 1}',
    () => '0x${hex(4)}: ${List.generate(6, (_) => hex(2)).join(' ')}',
    () => '\$ inject payload.bin @0x${hex(6)}',
    () => '[..] brute-force key ${hex(4)}-${hex(4)}',
    () => '\$ sudo mount /dev/blk${rnd.nextInt(8)} /mnt/data',
    () => '[ok] token ${hex(12).toLowerCase()}',
    () => '\$ trace --route ${ip()}',
    () => 'segment ${rnd.nextInt(900) + 100} ${'#' * (rnd.nextInt(10) + 4)}',
  ];
  final lines = <String>['\$ ssh root@${ip()} -p 22', '[ok] connected'];
  const tail = ['\$ decrypt chip_data.enc', '>> ACCESS GRANTED'];
  while (lines.length < total - tail.length) {
    lines.add(body[rnd.nextInt(body.length)]());
  }
  final out = [...lines.take(total - tail.length), ...tail];
  // The line where the code turns the rarity colour says so.
  final from = hackColorFrom(best);
  if (from < total - tail.length) {
    out[from] = '!! ${best.label}-class signal detected';
  }
  return out;
}

/// Share of the hacking code typed in the best rarity's colour. Rarer pulls
/// turn earlier: a C pull only colours the last two lines, an XR pull the
/// last three quarters.
const Map<Rarity, double> hackColorShareByRarity = {
  Rarity.c: 0,
  Rarity.uc: 0.4,
  Rarity.r: 0.5,
  Rarity.sr: 0.55,
  Rarity.ssr: 0.6,
  Rarity.lr: 0.7,
  Rarity.xr: 0.75,
  Rarity.zr: 0.9,
  Rarity.ur: 1,
};

/// Index of the first line typed in the rarity colour for a pull whose best
/// chip is [best]. The last two lines are always coloured.
int hackColorFrom(Rarity best) {
  final total = hackLinesByRarity[best]!;
  final share = hackColorShareByRarity[best]!;
  return math.min(total - 2, (total * (1 - share)).round());
}

/// Opens the hacking animation for a gacha pull, then the blocks it got.
/// [fresh] are the ones among them that the player never had before.
/// Tapping skips the code; the close button returns to the gacha.
Future<void> showHacking(
  BuildContext context,
  List<BlockType> pulled, {
  Set<BlockType> fresh = const {},
}) {
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: true,
      transitionDuration: const Duration(milliseconds: 150),
      pageBuilder: (_, _, _) => HackingScreen(pulled: pulled, fresh: fresh),
      transitionsBuilder: (_, a, _, child) =>
          FadeTransition(opacity: a, child: child),
    ),
  );
}

/// Full-screen console that types the hacking code (longer for rarer
/// pulls), flashes the best rarity's colour, then lists the blocks.
class HackingScreen extends StatefulWidget {
  const HackingScreen({
    super.key,
    required this.pulled,
    this.seed,
    this.fresh = const {},
  });
  final List<BlockType> pulled;

  /// Chips the player got for the first time. The first card of each says so.
  final Set<BlockType> fresh;
  final int? seed;

  @override
  State<HackingScreen> createState() => _HackingScreenState();
}

class _HackingScreenState extends State<HackingScreen>
    with TickerProviderStateMixin, MusicZone {
  /// A loop runs through the code, the reveal and the chip list; closing
  /// goes back to the gacha screen's music.
  @override
  Bgm get music => Bgm.decrypt;

  late final Rarity _best = bestRarity(widget.pulled);
  late final List<String> _script = hackingScript(_best, seed: widget.seed);
  late final int _chars = _script.fold(0, (n, l) => n + l.length);
  late final int _colorFrom = hackColorFrom(_best);
  late final AnimationController _typing = AnimationController(
    vsync: this,
    duration:
        const Duration(milliseconds: 650) + hackLineDuration * _script.length,
  )..forward();

  /// The reveal after the code: shake, glow and (LR / XR) the zoom.
  late final AnimationController _reveal = AnimationController(
    vsync: this,
    duration: hackRevealDuration,
  );
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    // The practice's next lesson ("閉じる") shows once the reveal is over.
    _reveal.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) {
        PracticeScope.done(context, 'hacking-revealed');
      }
    });
    _typing
      ..addListener(_follow)
      ..addListener(_click)
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) {
          Sound.fx(revealFor(_best));
          _reveal.forward();
        }
      });
  }

  int _linesHeard = 0;

  /// A key click for each new line, and an alarm when the code turns the
  /// rarity colour on an SR or better.
  void _click() {
    final n = _typed(_typing.value).length;
    if (n <= _linesHeard) return;
    final skipped = _typing.isCompleted;
    if (!skipped) {
      if (_linesHeard <= _colorFrom &&
          n > _colorFrom &&
          _best.index >= Rarity.sr.index) {
        Sound.fx(Sfx.signal);
      } else {
        Sound.fx(Sfx.typeTick);
      }
    }
    _linesHeard = n;
  }

  @override
  void dispose() {
    _typing.dispose();
    _reveal.dispose();
    _scroll.dispose();
    super.dispose();
  }

  bool get _done => _typing.isCompleted;

  /// Keeps the newest line in view while typing.
  void _follow() {
    if (!_scroll.hasClients) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  void _skip() {
    if (!_done) {
      _typing.value = 1;
      return;
    }
    _reveal.value = 1;
  }

  /// The script typed up to [t] (0..1), character by character.
  List<String> _typed(double t) {
    var left = (_chars * t).floor();
    final out = <String>[];
    for (final line in _script) {
      if (left <= 0) break;
      out.add(line.substring(0, math.min(left, line.length)));
      left -= line.length;
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final rare = p.rarity(_best);
    const fg = Color(0xFF3DFF8C);
    return Scaffold(
      key: const Key('hacking'),
      backgroundColor: const Color(0xFF020604),
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _skip,
        child: SafeArea(
          child: AnimatedBuilder(
            animation: Listenable.merge([_typing, _reveal]),
            builder: (context, _) {
              final lines = _typed(_typing.value);
              final motion = !MediaQuery.disableAnimationsOf(context);
              final t = motion ? _reveal.value : 1.0;
              final signal = lines.length > _colorFrom ? rare : fg;
              final rows = Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(
                          _done ? Icons.check_circle : Icons.memory,
                          color: signal,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _done
                                ? tr(
                                    'チップ獲得  ×${widget.pulled.length}',
                                    'Chips acquired  ×${widget.pulled.length}',
                                  )
                                : tr(
                                    'データ解析  ${(_typing.value * 100).floor()}%',
                                    'Analyzing data  ${(_typing.value * 100).floor()}%',
                                  ),
                            style: TextStyle(
                              color: signal,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Text(
                          _done
                              ? tr('タップで詳細', 'Tap for details')
                              : tr('タップでスキップ', 'Tap to skip'),
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (!_done)
                      Expanded(
                        flex: 2,
                        child: CustomPaint(
                          key: const Key('mining-core'),
                          painter: _Core(motion ? _typing.value : 0, signal),
                          child: Center(
                            child: FractionallySizedBox(
                              heightFactor: motion
                                  ? .18 +
                                        .105 *
                                            math
                                                .pow(_typing.value, 4)
                                                .toDouble()
                                  : .21,
                              child: FittedBox(
                                child: Icon(
                                  _typing.value > .9
                                      ? Icons.lock_open_rounded
                                      : Icons.memory,
                                  color: signal,
                                  shadows: [
                                    Shadow(
                                      blurRadius: 14,
                                      color: signal.withValues(alpha: .8),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (!_done)
                      LinearProgressIndicator(
                        value: _typing.value,
                        color: signal,
                        backgroundColor: Colors.white12,
                        minHeight: 2,
                      ),
                    const SizedBox(height: 6),
                    if (_done)
                      Row(
                        children: [
                          Text(
                            widget.fresh.isEmpty
                                ? '› ACCESS GRANTED'
                                : tr(
                                    '図鑑に新規登録  +${widget.fresh.length}種',
                                    'New in archive  +${widget.fresh.length}',
                                  ),
                            style: const TextStyle(
                              color: Colors.white60,
                              fontSize: 11,
                              letterSpacing: 1.2,
                            ),
                          ),
                          const Spacer(),
                          Icon(Icons.auto_awesome, size: 14, color: rare),
                          const SizedBox(width: 4),
                          Text(
                            _best.label,
                            style: TextStyle(
                              color: rare,
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      )
                    else
                      Expanded(
                        child: ListView(
                          controller: _scroll,
                          children: [
                            for (final (i, l) in lines.indexed)
                              Text(
                                l +
                                    (i == lines.length - 1 && !_done
                                        ? '_'
                                        : ''),
                                style: TextStyle(
                                  fontSize: Fs.caption,
                                  height: 1.4,
                                  // From [hackColorFrom] on, the code turns
                                  // the rarity colour.
                                  color: i >= _colorFrom ? rare : fg,
                                  fontWeight:
                                      i == _script.length - 1 || i == _colorFrom
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                ),
                              ),
                          ],
                        ),
                      ),
                    if (_done) ...[
                      const SizedBox(height: 12),
                      Expanded(flex: 4, child: _results(context, t)),
                      const SizedBox(height: 12),
                      FilledButton(
                        key: const Key('hacking-close'),
                        style: primaryButton(),
                        onPressed: () {
                          PracticeScope.done(context, 'hacking-close');
                          Navigator.of(context).pop();
                        },
                        child: Text(tr('閉じる', 'Close')),
                      ),
                    ],
                  ],
                ),
              );

              return Stack(
                fit: StackFit.expand,
                children: [
                  if (_done && t < 1)
                    IgnorePointer(
                      child: CustomPaint(painter: _Rays(t, rare, _best.index)),
                    ),
                  Transform.translate(
                    key: const Key('hacking-shake'),
                    offset: Offset(
                      hackShake(_best, t),
                      hackShake(_best, t, vertical: true),
                    ),
                    child: rows,
                  ),
                  // Rare pulls flash their colour once the code is through.
                  if (_done && _best.index >= Rarity.sr.index)
                    IgnorePointer(
                      child: ColoredBox(
                        color: rare.withValues(
                          alpha:
                              (_best.index >= Rarity.lr.index ? 0.5 : 0.35) *
                              (1 - (t / 0.5).clamp(0.0, 1.0)),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// The chips pulled, drawn like the chip list. SR and SSR chips glow;
  /// LR and XR chips also have a light behind them and zoom out and back.
  /// Tapping a chip shows its effect.
  Widget _results(BuildContext context, double t) {
    const gap = 8.0;
    const pad = 12.0;

    return LayoutBuilder(
      builder: (context, box) {
        final n = widget.pulled.length;
        final cols = math.min(
          n,
          box.maxWidth >= 400
              ? 4
              : box.maxWidth >= 290
              ? 3
              : 2,
        );
        final rowsCount = (n + cols - 1) ~/ cols;
        final fitWidth =
            .62 * (box.maxHeight - pad * 2 - (rowsCount - 1) * gap) / rowsCount;
        final w = math.min(
          math.max(82.0, fitWidth),
          math.min(
            n == 1 ? 182.0 : 122.0,
            (box.maxWidth - pad * 2 - gap * (cols - 1)) / cols,
          ),
        );
        final h = w / 0.62;
        final spread = math.min(.46, (n - 1) * .073);
        double progress(int i) =>
            ((t - spread * i / math.max(1, n - 1)) / (1 - spread)).clamp(
              0.0,
              1.0,
            );
        final height = pad * 2 + rowsCount * h + (rowsCount - 1) * gap;
        // The chips that zoom paint last, the rarest on top. The others go row
        // by row, so that no "new" is under the glow of the chip above it.
        int layer(int i) {
          final r = rarityOf(widget.pulled[i]).index;
          return r < Rarity.lr.index ? -1 : r;
        }

        final order = [for (var i = 0; i < n; i++) i]
          ..sort((a, b) {
            final byLayer = layer(a).compareTo(layer(b));
            return byLayer != 0 ? byLayer : a.compareTo(b);
          });
        return SingleChildScrollView(
          key: const Key('hacking-results'),
          child: SizedBox(
            height: math.max(height, box.maxHeight),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (final i in order)
                  Positioned(
                    left:
                        (box.maxWidth +
                                gap -
                                math.min(cols, n - (i ~/ cols) * cols) *
                                    (w + gap)) /
                            2 +
                        (i % cols) * (w + gap),
                    top:
                        math.max(0.0, (box.maxHeight - height) / 2) +
                        pad +
                        (i ~/ cols) * (h + gap),
                    width: w,
                    height: h,
                    child: _Deal(
                      progress: progress(i),
                      color: context.pal.rarity(rarityOf(widget.pulled[i])),
                      child: _RevealChip(
                        key: Key('hacking-chip-$i'),
                        type: widget.pulled[i],
                        fresh:
                            widget.fresh.contains(widget.pulled[i]) &&
                            widget.pulled.indexOf(widget.pulled[i]) == i,
                        t: progress(i),
                        onTap: () => showBlockPopup(context, widget.pulled[i]),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// How long the shake, glow burst and zoom take after the code is through.
const Duration hackRevealDuration = Duration(milliseconds: 1800);

/// Screen shake (px) at reveal time [t] (0..1) for a pull whose best chip
/// is [best]: none below SR, a short shake for SR and SSR, a stronger and
/// longer one for LR and XR. It dies out and ends at 0.
double hackShake(Rarity best, double t, {bool vertical = false}) {
  if (best.index < Rarity.sr.index) return 0;
  final strong = best.index >= Rarity.lr.index;
  final amp = strong ? 14.0 : 6.0;
  final span = strong ? 0.6 : 0.35;
  if (t <= 0 || t >= span) return 0;
  final decay = 1 - t / span;
  final waves = strong ? 18 : 12;
  final phase = vertical ? 1.3 : 0;
  return amp * decay * math.sin(t / span * waves * math.pi + phase);
}

/// Zoom of an LR or XR chip at reveal time [t]: up to x1.6 and back to x1.
double hackZoom(Rarity r, double t) {
  if (r.index < Rarity.lr.index) return 1;
  const start = 0.1;
  const end = 0.85;
  if (t <= start || t >= end) return 1;
  final u = (t - start) / (end - start);
  return 1 + 0.6 * math.sin(u * math.pi);
}

/// One pulled chip with its rarity effect.
class _RevealChip extends StatelessWidget {
  const _RevealChip({
    super.key,
    required this.type,
    required this.fresh,
    required this.t,
    required this.onTap,
  });

  final BlockType type;

  /// The player's first one: marked "new".
  final bool fresh;
  final double t;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final r = rarityOf(type);
    final rare = context.pal.rarity(r);
    Widget card = ChipCard(type: type, raised: true, onTap: onTap);
    if (fresh) {
      card = Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: [
          card,
          const Positioned(
            left: 0,
            right: 0,
            top: -8,
            child: IgnorePointer(child: Center(child: NewTag())),
          ),
        ],
      );
    }
    if (r.index < Rarity.sr.index) return card;
    // A burst at the start that settles to a steady glow.
    final burst = 1 - (t / 0.6).clamp(0.0, 1.0);
    final glow = DecoratedBox(
      key: Key('chip-glow-${type.name}'),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: rare.withValues(alpha: 0.75),
            blurRadius: 14 + 18 * burst,
            spreadRadius: 2 + 4 * burst,
          ),
        ],
      ),
      child: card,
    );
    if (r.index < Rarity.lr.index) return glow;
    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.expand,
      children: [
        // Light behind the chip.
        Positioned(
          left: -56,
          right: -56,
          top: -56,
          bottom: -56,
          child: IgnorePointer(
            child: DecoratedBox(
              key: Key('chip-backlight-${type.name}'),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  stops: const [0, 0.45, 1],
                  colors: [
                    rare.withValues(alpha: 0.75 + 0.25 * burst),
                    rare.withValues(alpha: 0.35 + 0.2 * burst),
                    rare.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
        ),
        Transform.scale(scale: hackZoom(r, t), child: glow),
      ],
    );
  }
}

/// "new" on a chip that the player got for the first time.
class NewTag extends StatelessWidget {
  const NewTag({super.key});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xffe6003c),
      borderRadius: BorderRadius.circular(9),
      border: Border.all(color: Colors.white, width: 1.5),
      boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 4)],
    ),
    child: const Padding(
      padding: EdgeInsets.fromLTRB(8, 0, 8, 1),
      child: Text(
        'new',
        style: TextStyle(
          color: Colors.white,
          fontSize: 13,
          height: 1.25,
          fontWeight: FontWeight.w900,
          letterSpacing: .5,
        ),
      ),
    ),
  );
}

/// A sealed chip rises edge-on and turns toward the player.
class _Deal extends StatelessWidget {
  const _Deal({
    required this.progress,
    required this.color,
    required this.child,
  });
  final double progress;
  final Color color;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final u = Curves.easeInOut.transform((progress / .33).clamp(0.0, 1.0));
    final face = u >= .5;
    final angle = (face ? u - 1 : u) * math.pi;
    return IgnorePointer(
      ignoring: !face,
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, .0016)
          ..translateByDouble(0, 32 * (1 - u), 0, 1)
          ..rotateY(angle),
        child: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            Offstage(offstage: !face, child: child),
            if (!face)
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: color, width: 2),
                  borderRadius: BorderRadius.circular(9),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      const Color(0xff101526),
                      Color.lerp(const Color(0xff111528), color, .35)!,
                      const Color(0xff060e1e),
                    ],
                  ),
                ),
                child: Icon(Icons.lock_outline, color: color, size: 32),
              ),
          ],
        ),
      ),
    );
  }
}

class _Core extends CustomPainter {
  _Core(this.t, this.color);
  final double t;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.shortestSide * .36;
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          color.withValues(alpha: .12 + .28 * t),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: center, radius: r * 1.4));
    canvas.drawCircle(center, r * 1.4, paint);
    paint
      ..shader = null
      ..style = PaintingStyle.stroke;
    for (int j = 0; j < 3; j++) {
      final radius = r * (.58 + j * .2);
      final ring = Rect.fromCircle(center: center, radius: radius);
      final count = [6, 32, 12][j];
      paint
        ..strokeWidth = j == 1 ? 4 : 1.6
        ..color = color.withValues(alpha: .45 + .45 * t);
      for (int i = 0; i < count; i++) {
        final angle =
            math.pi * 2 * i / count + (j.isEven ? 1 : -1) * (2 * t + 5 * t * t);
        canvas.drawArc(ring, angle, math.pi * 1.55 / count, false, paint);
      }
    }
    // Small packets converge on the unlocked core.
    for (int i = 0; i < 8; i++) {
      final a = i * math.pi / 4 + t * math.pi;
      final d = Offset(math.cos(a), math.sin(a));
      final pos = center + d * r * (1.16 - .83 * math.pow(t, 6).toDouble());
      canvas.drawCircle(
        pos,
        3.6,
        paint
          ..style = PaintingStyle.fill
          ..color = color,
      );
      canvas.drawCircle(pos, 1.8, paint..color = Colors.white);
    }
    paint
      ..color = color
      ..style = PaintingStyle.stroke;
    for (int i = 0; i < 54; i++) {
      final a = i * 2.4 + t;
      final d = Offset(math.cos(a), math.sin(a));
      final pos = center + d * r * (.43 + ((i * .61 - 3 * t) % 1) * .94);
      canvas.drawLine(pos, pos + d * (2 + 5 * t), paint..strokeWidth = 1.3);
    }
  }

  @override
  bool shouldRepaint(_Core old) => t != old.t || color != old.color;
}

class _Rays extends CustomPainter {
  _Rays(this.t, this.color, this.rank);
  final double t;
  final Color color;
  final int rank;
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()..strokeCap = StrokeCap.round;
    final center = s.center(Offset.zero);
    final f = Curves.easeOut.transform(t);
    for (int i = 0; i < 24 + rank * 10; i++) {
      final dir = Offset(math.cos(i * 2.4), math.sin(i * 2.4));
      final pos =
          center + dir * s.longestSide * f * (.16 + .52 * ((i * .57) % 1));
      p
        ..color = (i % 4 == 0 ? Colors.white : color).withValues(
          alpha: .85 * (1 - t),
        )
        ..strokeWidth = 1.0 + i % 3;
      c.drawLine(pos, pos + dir * (2 + 35 * (1 - f)), p);
    }
  }

  @override
  bool shouldRepaint(_Rays old) =>
      old.t != t || old.color != color || old.rank != rank;
}
