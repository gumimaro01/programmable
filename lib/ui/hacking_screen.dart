import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../battle/blocks.dart';
import '../game/catalog.dart';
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
  const tail = ['\$ decrypt block_data.enc', '>> ACCESS GRANTED'];
  while (lines.length < total - tail.length) {
    lines.add(body[rnd.nextInt(body.length)]());
  }
  return [...lines.take(total - tail.length), ...tail];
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
    with SingleTickerProviderStateMixin {
  late final Rarity _best = bestRarity(widget.pulled);
  late final List<String> _script = hackingScript(_best, seed: widget.seed);
  late final int _chars = _script.fold(0, (n, l) => n + l.length);
  late final AnimationController _typing = AnimationController(
    vsync: this,
    duration: hackLineDuration * _script.length,
  )..forward();
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _typing.addListener(_follow);
  }

  @override
  void dispose() {
    _typing.dispose();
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
            animation: _typing,
            builder: (context, _) {
              final lines = _typed(_typing.value);
              final rows = Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      _done
                          ? '> data mined: ${widget.pulled.length} block(s)'
                          : '> hacking... ${(_typing.value * 100).floor()}%  (tap to skip)',
                      style: TextStyle(
                        fontSize: Fs.caption,
                        color: fg.withValues(alpha: 0.6),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      flex: _done ? 2 : 1,
                      child: ListView(
                        controller: _scroll,
                        children: [
                          for (final (i, l) in lines.indexed)
                            Text(
                              l + (i == lines.length - 1 && !_done ? '_' : ''),
                              style: TextStyle(
                                fontSize: Fs.caption,
                                height: 1.4,
                                // The last lines glow in the rarity colour.
                                color: i >= _script.length - 2 ? rare : fg,
                                fontWeight: i == _script.length - 1
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (_done) ...[
                      const SizedBox(height: 12),
                      Expanded(flex: 3, child: _results(context, fg)),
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
              // Rare pulls flash their colour once the code is through.
              return Stack(
                fit: StackFit.expand,
                children: [
                  rows,
                  if (_done && _best.index >= Rarity.sr.index)
                    IgnorePointer(
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0.35, end: 0),
                        duration: const Duration(milliseconds: 600),
                        builder: (_, v, _) =>
                            ColoredBox(color: rare.withValues(alpha: v)),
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

  Widget _results(BuildContext context, Color fg) {
    final p = context.pal;
    return Container(
      key: const Key('hacking-results'),
      decoration: BoxDecoration(
        border: Border.all(color: fg.withValues(alpha: 0.5)),
      ),
      child: ListView(
        padding: const EdgeInsets.all(8),
        children: [
          for (final t in widget.pulled)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  SizedBox(
                    width: 44,
                    child: Text(
                      rarityOf(t).label,
                      style: TextStyle(
                        color: p.rarity(rarityOf(t)),
                        fontWeight: FontWeight.bold,
                        fontSize: Fs.body,
                      ),
                    ),
                  ),
                  BlockTag(t),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      t.label,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: fg, fontSize: Fs.body),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
