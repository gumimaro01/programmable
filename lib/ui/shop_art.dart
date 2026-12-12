import 'package:flutter/material.dart';

/// Four sprites in reading order, sharing one transparent texture.
enum ShopArt {
  normal(Color(0xff4aecc6)),
  rare(Color(0xffc491ff)),
  parts(Color(0xffffb455)),
  adFree(Color(0xff6abbff));

  const ShopArt(this.tint);
  final Color tint;
}

class ShopPicture extends StatelessWidget {
  const ShopPicture(this.item, this.size, {super.key});
  final ShopArt item;
  final double size;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: size,
      child: ClipRect(
        child: OverflowBox(
          minWidth: size * 2,
          maxWidth: size * 2,
          minHeight: size * 2,
          maxHeight: size * 2,
          alignment: Alignment(
            item.index.isEven ? -1 : 1,
            item.index < 2 ? -1 : 1,
          ),
          child: Image.asset(
            'assets/shop/items.webp',
            key: Key('shop-art-${item.name}'),
            filterQuality: FilterQuality.medium,
          ),
        ),
      ),
    ),
  );
}
