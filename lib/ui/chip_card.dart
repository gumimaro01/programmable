import 'package:flutter/material.dart';

import '../battle/blocks.dart';
import '../game/catalog.dart';
import 'theme.dart';

/// Cartridge colour of each chip category. Fixed (not per design) so a chip
/// looks the same on every theme.
const Map<BlockCategory, Color> chipBodyColors = {
  BlockCategory.attack: Color(0xFFE5484D),
  BlockCategory.special: Color(0xFF8E4EC6),
  BlockCategory.mod: Color(0xFF2B8FD6),
};

/// Emblem drawn in the middle of a chip, by category.
IconData chipGlyph(BlockCategory c) => switch (c) {
  BlockCategory.attack => Icons.flash_on,
  BlockCategory.special => Icons.auto_awesome,
  BlockCategory.mod => Icons.tune,
};

/// A chip (チップ) drawn as a cartridge: a dark label window framed in the
/// rarity colour with the category, rarity, emblem, name and effect range,
/// a plate with the cost in GB, and gold contacts at the bottom.
/// Long names and ranges are cut with "…".
class ChipCard extends StatelessWidget {
  const ChipCard({
    super.key,
    required this.type,
    this.level = 0,
    this.count,
    this.selected = false,
    this.onTap,
  });

  final BlockType type;
  final int level;

  /// "x3" on the plate; hidden when null.
  final int? count;

  /// Picked in a list (thicker frame and a ring around the cartridge).
  final bool selected;
  final VoidCallback? onTap;

  static const Color _window = Color(0xFF0B1016);
  static const Color _plate = Color(0xFF1B232C);

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final rarity = rarityOf(type);
    final rare = p.rarity(rarity);
    final body = chipBodyColors[type.category]!;
    final shiny = rarity.index >= Rarity.sr.index;
    const white = Colors.white;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(body, Colors.white, 0.18)!,
              body,
              Color.lerp(body, Colors.black, 0.25)!,
            ],
          ),
          border: Border.all(
            color: selected ? p.ink : Color.lerp(body, Colors.black, 0.4)!,
            width: selected ? 2.5 : 1,
          ),
          boxShadow: [
            if (selected)
              BoxShadow(color: rare.withValues(alpha: 0.6), blurRadius: 10),
          ],
        ),
        padding: const EdgeInsets.fromLTRB(5, 5, 5, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.fromLTRB(5, 4, 5, 4),
                decoration: BoxDecoration(
                  color: _window,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: rare, width: shiny ? 2 : 1.5),
                  gradient: shiny
                      ? LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            _window,
                            Color.alphaBlend(
                              rare.withValues(alpha: 0.22),
                              _window,
                            ),
                            _window,
                          ],
                        )
                      : null,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Text(
                          blockTag(type),
                          style: TextStyle(
                            fontSize: 10,
                            height: 1.1,
                            fontWeight: FontWeight.bold,
                            color: p.category(type.category),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          rarity.label,
                          style: TextStyle(
                            fontSize: 10,
                            height: 1.1,
                            fontWeight: FontWeight.w900,
                            color: rare,
                          ),
                        ),
                      ],
                    ),
                    Expanded(
                      child: Center(
                        child: LayoutBuilder(
                          builder: (context, c) {
                            final d = (c.biggest.shortestSide * 0.92).clamp(
                              10.0,
                              44.0,
                            );
                            return _Emblem(
                              size: d,
                              ring: rare,
                              fill: body,
                              glyph: chipGlyph(type.category),
                            );
                          },
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            type.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: Fs.caption,
                              height: 1.25,
                              fontWeight: FontWeight.bold,
                              color: white,
                            ),
                          ),
                        ),
                        if (level > 0)
                          Text(
                            '+$level',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: rare,
                            ),
                          ),
                      ],
                    ),
                    Text(
                      blockRange(type),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9.5,
                        height: 1.2,
                        color: white.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 3),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: _plate,
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Text(
                    '${gb(type.costGb)}GB',
                    style: const TextStyle(
                      fontSize: 10,
                      height: 1.3,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFE7D9A8),
                    ),
                  ),
                ),
                const Spacer(),
                if (count != null)
                  Text(
                    'x$count',
                    style: const TextStyle(
                      fontSize: 10,
                      height: 1.3,
                      fontWeight: FontWeight.bold,
                      color: white,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 3),
            const SizedBox(
              height: 12,
              child: CustomPaint(painter: ChipContactsPainter()),
            ),
          ],
        ),
      ),
    );
  }
}

/// Round emblem in the chip window: a ring in the rarity colour around the
/// category colour, with the category glyph.
class _Emblem extends StatelessWidget {
  const _Emblem({
    required this.size,
    required this.ring,
    required this.fill,
    required this.glyph,
  });
  final double size;
  final Color ring;
  final Color fill;
  final IconData glyph;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: ring, width: size * 0.09),
      gradient: RadialGradient(
        center: const Alignment(-0.3, -0.3),
        colors: [Color.lerp(fill, Colors.white, 0.35)!, fill],
      ),
    ),
    child: Icon(glyph, size: size * 0.55, color: Colors.white),
  );
}

/// Gold edge connector of a chip: a row of contacts.
class ChipContactsPainter extends CustomPainter {
  const ChipContactsPainter();

  static const Color _gold = Color(0xFFD9B45A);
  static const Color _goldDark = Color(0xFF9C7A2B);

  @override
  void paint(Canvas canvas, Size size) {
    const n = 8;
    final gap = size.width * 0.03;
    final w = (size.width - gap * (n + 1)) / n;
    final paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [_gold, _goldDark],
      ).createShader(Offset.zero & size);
    for (var i = 0; i < n; i++) {
      final x = gap + i * (w + gap);
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(x, 0, w, size.height),
          topLeft: const Radius.circular(1),
          topRight: const Radius.circular(1),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(ChipContactsPainter oldDelegate) => false;
}
