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
    this.raised = false,
    this.onTap,
  });

  final BlockType type;
  final int level;

  /// "x3" on the plate; hidden when null.
  final int? count;

  /// Picked in a list (thicker frame and a ring around the cartridge).
  final bool selected;

  /// Use the textured inventory finish, leaving the reveal animation unchanged.
  final bool raised;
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
          gradient: raised
              ? _shell(body)
              : LinearGradient(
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
            if (raised)
              const BoxShadow(
                color: Colors.black45,
                offset: Offset(0, 2),
                blurRadius: 3,
              ),
            if (selected)
              BoxShadow(color: rare.withValues(alpha: 0.6), blurRadius: 10),
          ],
        ),
        padding: const EdgeInsets.fromLTRB(5, 5, 5, 0),
        foregroundDecoration: raised
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.white30, width: 0.7),
              )
            : null,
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
                  boxShadow: raised ? _inset : null,
                  gradient: raised
                      ? _glass(shiny ? rare : _window)
                      : shiny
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
                              raised: raised,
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
                    boxShadow: raised ? _inset : null,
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
            SizedBox(
              height: 12,
              child: CustomPaint(painter: ChipContactsPainter(raised: raised)),
            ),
          ],
        ),
      ),
    );
  }
}

// A dark upper lip and a reflected lower edge seat the glass and GB plate.
const _inset = [
  BoxShadow(color: Colors.black54, offset: Offset(0, -1), blurRadius: 1),
  BoxShadow(color: Colors.white38, offset: Offset(0, 1)),
];

LinearGradient _shell(Color body) => LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  stops: const [0, .012, .03, .79, .97, .975, 1],
  colors: [
    Color.lerp(body, Colors.white, .7)!,
    Color.lerp(body, Colors.white, .32)!,
    body,
    Color.lerp(body, Colors.black, .12)!,
    Color.lerp(body, Colors.black, .26)!,
    Color.lerp(body, Colors.black, .54)!,
    Color.lerp(body, Colors.black, .65)!,
  ],
);

LinearGradient _glass(Color tint) => LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  stops: const [0, .24, .245, .32, .33, .76, 1],
  colors: [
    const Color(0xFF161923),
    const Color(0xFF343945),
    const Color(0xFF1F242E),
    const Color(0xFF272C36),
    const Color(0xFF0B1016),
    Color.lerp(const Color(0xFF090D13), tint, .17)!,
    const Color(0xFF202530),
  ],
);

/// Round emblem in the chip window: a ring in the rarity colour around the
/// category colour, with the category glyph.
class _Emblem extends StatelessWidget {
  const _Emblem({
    required this.size,
    required this.ring,
    required this.raised,
    required this.fill,
    required this.glyph,
  });
  final double size;
  final Color ring;
  final bool raised;
  final Color fill;
  final IconData glyph;

  @override
  Widget build(BuildContext context) {
    if (raised) {
      return Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(size * .075),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: const [
            BoxShadow(
              color: Colors.black87,
              blurRadius: 3,
              offset: Offset(0, 2),
            ),
          ],
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white,
              ring,
              Color.lerp(ring, Colors.black, .68)!,
              ring,
              Colors.white,
            ],
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.black54, width: .8),
            gradient: RadialGradient(
              center: const Alignment(-.48, -.55),
              radius: .88,
              stops: const [0, .18, .38, .8, 1],
              colors: [
                Color.lerp(fill, Colors.white, .78)!,
                Color.lerp(fill, Colors.white, .18)!,
                fill,
                Color.lerp(fill, Colors.black, .47)!,
                fill,
              ],
            ),
          ),
          child: Icon(
            glyph,
            size: size * .56,
            color: Colors.white,
            shadows: const [
              Shadow(
                offset: Offset(0, 1),
                color: Colors.black54,
                blurRadius: 2,
              ),
            ],
          ),
        ),
      );
    }
    return Container(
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
}

/// Gold edge connector of a chip: a row of contacts.
class ChipContactsPainter extends CustomPainter {
  const ChipContactsPainter({this.raised = false});
  final bool raised;

  static const Color _gold = Color(0xFFD9B45A);
  static const Color _goldDark = Color(0xFF9C7A2B);

  @override
  void paint(Canvas canvas, Size size) {
    if (raised) {
      final slot = Rect.fromLTWH(0, 0, size.width, size.height * .78);
      canvas.drawRRect(
        RRect.fromRectAndRadius(slot, const Radius.circular(2)),
        Paint()..color = const Color(0xFF160F0D),
      );
      final pitch = size.width / 9;
      final pin = RRect.fromRectAndRadius(
        Rect.fromLTWH(pitch * .15, 1, pitch * .7, slot.height - 2),
        const Radius.circular(.9),
      );
      final gold = Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            _goldDark,
            _gold,
            Color(0xFFFFF6BF),
            Color(0xFFE9AE39),
            _goldDark,
          ],
        ).createShader(pin.outerRect);
      canvas.save();
      for (var i = 0; i < 9; i++) {
        canvas.drawRRect(pin, gold);
        canvas.translate(pitch, 0);
      }
      canvas.restore();
      return;
    }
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
  bool shouldRepaint(ChipContactsPainter oldDelegate) =>
      raised != oldDelegate.raised;
}
