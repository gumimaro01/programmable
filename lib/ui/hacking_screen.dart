import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../battle/blocks.dart';
import '../game/catalog.dart';
import 'chip_card.dart';
import 'widgets.dart';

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
};

/// Index of the first line typed in the rarity colour for a pull whose best
/// chip is [best]. The last two lines are always coloured.
int hackColorFrom(Rarity best) {
  final total = hackLinesByRarity[best]!;
  final share = hackColorShareByRarity[best]!;
  return math.min(total - 2, (total * (1 - share)).round());
}

/// Opens the hacking animation for a gacha pull, then the blocks it got.
/// Tapping skips the code; the close button returns to the gacha.
Future<void> showHacking(BuildContext context, List<BlockType> pulled) {
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: true,
      transitionDuration: const Duration(milliseconds: 150),
      pageBuilder: (_, _, _) => HackingScreen(pulled: pulled),
      transitionsBuilder: (_, a, _, child) =>
          FadeTransition(opacity: a, child: child),
    ),
  );
}

/// Full-screen console that types the hacking code (longer for rarer
/// pulls), flashes the best rarity's colour, then lists the blocks.
class HackingScreen extends StatefulWidget {
  const HackingScreen({super.key, required this.pulled, this.seed});
  final List<BlockType> pulled;
  final int? seed;

  @override
  State<HackingScreen> createState() => _HackingScreenState();
}

class _HackingScreenState extends State<HackingScreen>
    with TickerProviderStateMixin {
  late final Rarity _best = bestRarity(widget.pulled);
  late final List<String> _script = hackingScript(_best, seed: widget.seed);
  late final int _chars = _script.fold(0, (n, l) => n + l.length);
  late final int _colorFrom = hackColorFrom(_best);
  late final AnimationController _typing = AnimationController(
    vsync: this,
    duration: hackLineDuration * _script.length,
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
    _typing
      ..addListener(_follow)
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) _reveal.forward();
      });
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
    if (!_done) _typing.value = 1;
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
              final rows = Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      _done
                          ? '> data mined: ${widget.pulled.length} chip(s)  (tap a chip for its effect)'
                          : '> hacking... ${(_typing.value * 100).floor()}%  (tap to skip)',
                      style: TextStyle(
                        fontSize: Fs.caption,
                        color: fg.withValues(alpha: 0.6),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      flex: 1,
                      child: ListView(
                        controller: _scroll,
                        children: [
                          for (final (i, l) in lines.indexed)
                            Text(
                              l + (i == lines.length - 1 && !_done ? '_' : ''),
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
                      Expanded(flex: 4, child: _results(context)),
                      const SizedBox(height: 12),
                      FilledButton(
                        key: const Key('hacking-close'),
                        style: primaryButton(),
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('閉じる'),
                      ),
                    ],
                  ],
                ),
              );
              final t = _reveal.value;
              return Stack(
                fit: StackFit.expand,
                children: [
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
  Widget _results(BuildContext context) {
    const cols = 4;
    const gap = 8.0;
    const pad = 12.0;
    final t = _reveal.value;
    return LayoutBuilder(
      builder: (context, box) {
        final w = (box.maxWidth - pad * 2 - gap * (cols - 1)) / cols;
        final h = w / 0.62;
        final n = widget.pulled.length;
        final rowsCount = (n + cols - 1) ~/ cols;
        final height = pad * 2 + rowsCount * h + (rowsCount - 1) * gap;
        // Rarer chips paint last so a zoomed chip stays on top.
        final order = [for (var i = 0; i < n; i++) i]
          ..sort(
            (a, b) =>
                rarityOf(widget.pulled[a]).index
                    .compareTo(rarityOf(widget.pulled[b]).index),
          );
        return SingleChildScrollView(
          key: const Key('hacking-results'),
          child: SizedBox(
            height: math.max(height, box.maxHeight),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (final i in order)
                  Positioned(
                    left: pad + (i % cols) * (w + gap),
                    top: pad + (i ~/ cols) * (h + gap),
                    width: w,
                    height: h,
                    child: _RevealChip(
                      key: Key('hacking-chip-$i'),
                      type: widget.pulled[i],
                      t: t,
                      onTap: () => showBlockPopup(context, widget.pulled[i]),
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
    required this.t,
    required this.onTap,
  });

  final BlockType type;
  final double t;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final r = rarityOf(type);
    final rare = context.pal.rarity(r);
    final card = ChipCard(type: type, onTap: onTap);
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
