import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Four sprites in reading order, sharing one transparent texture.
/// [ultimate] is the rare capsule recoloured, with a crown of light.
enum ShopArt {
  normal(Color(0xff4aecc6)),
  rare(Color(0xffc491ff)),
  parts(Color(0xffffb455)),
  adFree(Color(0xff6abbff)),
  ultimate(Color(0xffffc83d));

  const ShopArt(this.tint);
  final Color tint;
}

class ShopPicture extends StatelessWidget {
  const ShopPicture(this.item, this.size, {super.key});
  final ShopArt item;
  final double size;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: item == ShopArt.ultimate
        ? CustomPaint(
            painter: const _Crown(),
            child: ColorFiltered(
              // Violet to gold: red up, blue down.
              colorFilter: const ColorFilter.matrix([
                1.05, .35, .1, 0, 0, //
                .35, .75, .1, 0, 0,
                0, .15, .25, 0, 0,
                0, 0, 0, 1, 0,
              ]),
              child: _sprite(ShopArt.rare),
            ),
          )
        : _sprite(item),
  );

  Widget _sprite(ShopArt sprite) => SizedBox.square(
    dimension: size,
    child: ClipRect(
      child: OverflowBox(
        minWidth: size * 2,
        maxWidth: size * 2,
        minHeight: size * 2,
        maxHeight: size * 2,
        alignment: Alignment(
          sprite.index.isEven ? -1 : 1,
          sprite.index < 2 ? -1 : 1,
        ),
        child: Image.asset(
          'assets/shop/items.webp',
          key: Key('shop-art-${item.name}'),
          filterQuality: FilterQuality.medium,
        ),
      ),
    ),
  );
}

/// The rays behind [ShopArt.ultimate], one hue after another.
class _Crown extends CustomPainter {
  const _Crown();
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    const rays = 16;
    for (var i = 0; i < rays; i++) {
      final a = i * math.pi * 2 / rays;
      final long = i.isEven ? 1.0 : .82;
      final hue = HSVColor.fromAHSV(1, i * 360 / rays, .45, 1).toColor();
      canvas.drawPath(
        Path()
          ..moveTo(center.dx, center.dy)
          ..lineTo(
            center.dx + math.cos(a - .09) * r * long,
            center.dy + math.sin(a - .09) * r * long,
          )
          ..lineTo(
            center.dx + math.cos(a + .09) * r * long,
            center.dy + math.sin(a + .09) * r * long,
          )
          ..close(),
        Paint()
          ..shader = RadialGradient(
            colors: [hue, hue.withValues(alpha: 0)],
            stops: const [.35, 1],
          ).createShader(Rect.fromCircle(center: center, radius: r)),
      );
    }
  }

  @override
  bool shouldRepaint(_Crown oldDelegate) => false;
}
