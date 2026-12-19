import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../battle/balance.dart';
import '../l10n/l10n.dart';

/// The red alert on boss floors, like the emergency warnings in anime: the
/// screen pulses red, hazard stripes run across the top and bottom and a
/// "WARNING" (mid-boss) / "EMERGENCY" (big boss) banner blinks in the
/// middle. After [intro] seconds only a slow red glow at the edges stays
/// while the boss is alive.
///
/// The red pulses at most about 1.5 times a second (well under the 3 flashes
/// a second that can trigger seizures), and with reduced motion nothing
/// flashes or moves.
class EmergencyAlert extends StatelessWidget {
  const EmergencyAlert({
    super.key,
    required this.rank,
    required this.elapsed,
    required this.intro,
  });

  /// The boss on this floor. Nothing is drawn for normal enemies.
  final EnemyRank rank;

  /// Seconds since the boss appeared.
  final double elapsed;

  /// Seconds the full alert (banner and stripes) runs.
  final double intro;

  static const red = Color(0xffff1f3d);

  @override
  Widget build(BuildContext context) {
    if (rank == EnemyRank.normal) return const SizedBox.shrink();
    final still = MediaQuery.disableAnimationsOf(context);
    final big = rank == EnemyRank.boss;
    final introOn = elapsed < intro;
    // 0..1 within the intro: fades in fast and out over the last 0.3 s.
    final introLevel = introOn
        ? math.min(1.0, math.min(elapsed / 0.12, (intro - elapsed) / 0.3))
        : 0.0;
    // Rotating-light pulse: 1.4 Hz in the intro, a slow 0.7 Hz after.
    final hz = introOn ? 1.4 : 0.7;
    final wave = still ? 0.5 : 0.5 - 0.5 * math.cos(2 * math.pi * hz * elapsed);
    final glow = introOn
        ? (0.35 + 0.65 * wave) * introLevel
        : (big ? 0.35 : 0.25) * (0.4 + 0.6 * wave);
    final tint = introOn ? (big ? 0.2 : 0.14) * wave * introLevel : 0.0;
    final blinkOn = still || (elapsed * 3).floor().isEven;

    return IgnorePointer(
      child: Stack(
        key: Key('emergency-${rank.name}'),
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: _AlertPainter(
              glow: glow,
              tint: tint,
              stripes: introLevel,
              scroll: still ? 0 : elapsed * 60,
            ),
          ),
          if (introOn)
            Align(
              alignment: const Alignment(0, -.2),
              child: Opacity(
                opacity: introLevel,
                child: _Banner(
                  title: big ? 'EMERGENCY' : 'WARNING',
                  subtitle: big
                      ? tr('大ボス接近', 'BIG BOSS APPROACHING')
                      : tr('中ボス接近', 'MID-BOSS APPROACHING'),
                  lit: blinkOn,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.title,
    required this.subtitle,
    required this.lit,
  });
  final String title, subtitle;
  final bool lit;

  @override
  Widget build(BuildContext context) {
    const red = EmergencyAlert.red;
    return Container(
      key: const Key('emergency-banner'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xdd12000a),
        border: const Border.symmetric(
          horizontal: BorderSide(color: red, width: 3),
        ),
        boxShadow: [
          BoxShadow(color: red.withValues(alpha: .5), blurRadius: 24),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  color: lit ? red : red.withValues(alpha: .35),
                  size: 34,
                ),
                const SizedBox(width: 10),
                Text(
                  title,
                  style: TextStyle(
                    color: lit ? Colors.white : red,
                    fontSize: 36,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 6,
                    shadows: const [Shadow(color: red, blurRadius: 18)],
                  ),
                ),
                const SizedBox(width: 10),
                Icon(
                  Icons.warning_amber_rounded,
                  color: lit ? red : red.withValues(alpha: .35),
                  size: 34,
                ),
              ],
            ),
          ),
          Text(
            subtitle,
            style: const TextStyle(
              color: red,
              fontSize: 14,
              fontWeight: FontWeight.bold,
              letterSpacing: 4,
            ),
          ),
        ],
      ),
    );
  }
}

class _AlertPainter extends CustomPainter {
  _AlertPainter({
    required this.glow,
    required this.tint,
    required this.stripes,
    required this.scroll,
  });

  /// Strength of the red glow at the edges, 0..1.
  final double glow;

  /// Red over the whole screen, 0..1.
  final double tint;

  /// Hazard stripes at the top and bottom, 0..1.
  final double stripes;

  /// Stripe offset in pixels.
  final double scroll;

  @override
  void paint(Canvas canvas, Size size) {
    const red = EmergencyAlert.red;
    final rect = Offset.zero & size;
    if (tint > 0) {
      canvas.drawRect(rect, Paint()..color = red.withValues(alpha: tint));
    }
    if (glow > 0) {
      final edge = math.min(size.width, size.height) * .22;
      final paint = Paint();
      for (final (side, begin, end) in [
        (
          Rect.fromLTWH(0, 0, size.width, edge),
          Alignment.topCenter,
          Alignment.bottomCenter,
        ),
        (
          Rect.fromLTWH(0, size.height - edge, size.width, edge),
          Alignment.bottomCenter,
          Alignment.topCenter,
        ),
        (
          Rect.fromLTWH(0, 0, edge, size.height),
          Alignment.centerLeft,
          Alignment.centerRight,
        ),
        (
          Rect.fromLTWH(size.width - edge, 0, edge, size.height),
          Alignment.centerRight,
          Alignment.centerLeft,
        ),
      ]) {
        paint.shader = LinearGradient(
          begin: begin,
          end: end,
          colors: [
            red.withValues(alpha: .55 * glow),
            red.withValues(alpha: 0),
          ],
        ).createShader(side);
        canvas.drawRect(side, paint);
      }
    }
    if (stripes > 0) {
      const band = 18.0;
      for (final top in [0.0, size.height - band]) {
        final area = Rect.fromLTWH(0, top, size.width, band);
        canvas.save();
        canvas.clipRect(area);
        canvas.drawRect(
          area,
          Paint()..color = const Color(0xff120006).withValues(alpha: stripes),
        );
        final paint = Paint()..color = red.withValues(alpha: .9 * stripes);
        const w = 16.0;
        final shift = (top == 0 ? scroll : -scroll) % (w * 2);
        for (var x = -band - w * 2 + shift; x < size.width + band; x += w * 2) {
          canvas.drawPath(
            Path()
              ..moveTo(x, top + band)
              ..lineTo(x + w, top + band)
              ..lineTo(x + w + band, top)
              ..lineTo(x + band, top)
              ..close(),
            paint,
          );
        }
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_AlertPainter old) =>
      old.glow != glow ||
      old.tint != tint ||
      old.stripes != stripes ||
      old.scroll != scroll;
}
