import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';
import 'widgets.dart';

/// Four sprites in reading order, sharing one transparent texture.
/// [ultimate] is the rare capsule recoloured, with a crown of light, and
/// [doubleGold] is drawn: two gold coins with a x2 badge.
enum ShopArt {
  normal(Color(0xff4aecc6)),
  rare(Color(0xffc491ff)),
  parts(Color(0xffffb455)),
  adFree(Color(0xff6abbff)),
  ultimate(Color(0xffffc83d)),
  doubleGold(Color(0xffffd34d));

  const ShopArt(this.tint);
  final Color tint;
}

class ShopPicture extends StatelessWidget {
  const ShopPicture(this.item, this.size, {super.key});
  final ShopArt item;
  final double size;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: item == ShopArt.doubleGold
        ? _DoubleCoins(size)
        : item == ShopArt.ultimate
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

/// Two gold coins, one behind the other, and a ×2 badge.
class _DoubleCoins extends StatelessWidget {
  const _DoubleCoins(this.size);
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Stack(
      children: [
        Positioned(
          right: size * .06,
          top: size * .06,
          child: GoldIcon(size: size * .56),
        ),
        Positioned(
          left: size * .04,
          bottom: size * .08,
          child: GoldIcon(size: size * .66),
        ),
        Positioned(
          right: size * .02,
          bottom: size * .04,
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: size * .07,
              vertical: size * .035,
            ),
            decoration: BoxDecoration(
              color: const Color(0xffe5484d),
              borderRadius: BorderRadius.circular(size * .12),
              border: Border.all(color: Colors.white, width: size * .025),
            ),
            child: Text(
              '×2',
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontFamily: appFont,
                fontSize: size * .22,
                height: 1.1,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ],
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
