import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../audio/sound.dart';
import 'guide.dart';

import '../battle/blocks.dart';
import '../game/catalog.dart';
import '../game/game_state.dart';
import 'theme.dart';
import 'chip_card.dart';
import '../l10n/l10n.dart';
import '../l10n/numbers.dart';

export '../l10n/numbers.dart';
export 'theme.dart';

/// Extra space kept below the system's bottom inset on phones with rounded
/// screen corners (iPhone 15 and other full-screen phones), so banners and
/// bottom sheets stay clear of the curve. Phones without a bottom inset get
/// none.
const double cornerCurveGap = 16;

/// Bottom padding for content that touches the bottom of the screen: the
/// system inset plus [cornerCurveGap], or 0 when there is no inset.
double bottomCurvePadding(BuildContext context) {
  final inset = MediaQuery.paddingOf(context).bottom;
  return inset > 0 ? inset + cornerCurveGap : 0;
}

/// [SafeArea] whose bottom also keeps [cornerCurveGap] clear of the rounded
/// screen corners. Used for the ad bar and the bottom sheets.
class CurveSafeArea extends StatelessWidget {
  const CurveSafeArea({super.key, this.top = true, required this.child});
  final bool top;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bottom = bottomCurvePadding(context);
    return SafeArea(
      top: top,
      bottom: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottom),
        child: MediaQuery.removePadding(
          context: context,
          removeBottom: true,
          child: child,
        ),
      ),
    );
  }
}

/// How many items about [itemWidth] wide fit side by side in [width], never
/// fewer than [min]. Phones get [min]; a tablet gets more columns instead of
/// bigger items, so a chip looks the same size on both.
int columnsFor(
  double width, {
  required double itemWidth,
  required double gap,
  required int min,
}) => math.max(min, ((width + gap) / (itemWidth + gap)).floor());

/// Labeled progress bar, matching the wireframe "Meter" component.
class Meter extends StatelessWidget {
  const Meter({
    super.key,
    required this.label,
    required this.valueText,
    required this.value,
    this.color,
    this.valueColor,
    this.valueKey,
  });

  final String label;
  final String valueText;
  final double value;

  /// Fill colour; the accent by default.
  final Color? color;

  /// Colour of [valueText]; muted by default.
  final Color? valueColor;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final fill = color ?? p.accent;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: Fs.caption,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 3),
            Text(
              valueText,
              key: valueKey,
              style: TextStyle(
                fontSize: Fs.caption,
                color: valueColor ?? p.muted,
                fontWeight: valueColor == null ? null : FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppPalette.radiusSm),
            boxShadow: value > 0 ? p.glowOf(fill, blur: 6) : null,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppPalette.radiusSm),
            child: LinearProgressIndicator(
              value: value.clamp(0, 1),
              minHeight: 8,
              backgroundColor: p.track,
              color: fill,
            ),
          ),
        ),
      ],
    );
  }
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = 12});
  final Widget child;
  final double padding;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: p.surface,
        border: Border.all(color: p.line, width: p.border),
        borderRadius: p.br,
      ),
      child: child,
    );
  }
}

/// Main action button (filled with the accent colour, from the theme).
ButtonStyle primaryButton() => FilledButton.styleFrom(
  minimumSize: const Size.fromHeight(48),
  textStyle: const TextStyle(
    fontFamily: appFont,
    fontSize: Fs.title,
    fontWeight: FontWeight.bold,
  ),
);

/// Secondary button (outlined, from the theme).
ButtonStyle secondaryButton() => OutlinedButton.styleFrom(
  minimumSize: const Size.fromHeight(48),
  textStyle: const TextStyle(
    fontFamily: appFont,
    fontSize: Fs.title,
    fontWeight: FontWeight.bold,
  ),
);

/// Screen title row with the gold counter, matching the wireframe header.
class ScreenHeader extends StatelessWidget {
  const ScreenHeader({
    super.key,
    required this.title,
    this.trailing,
    this.help = const [],
    this.gold,
    this.chips,
    this.leading,
    this.action,
  });

  final String title;
  final String? trailing;
  final List<Tip> help;

  /// Gold shown with the coin icon, after [trailing].
  final int? gold;

  /// Metal (saved as chips) shown with the metal icon, after [gold].
  final int? chips;
  final Widget? leading;

  /// Widget after [trailing], e.g. a settings button.
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: p.line, width: p.border),
        ),
      ),
      child: Row(
        children: [
          ?leading,
          Expanded(
            child: Text(
              title,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: Fs.title,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          if (trailing != null)
            Text(
              trailing!,
              style: TextStyle(fontSize: headerFontSize, color: p.headerInk),
            ),
          if (gold != null)
            CurrencyAmount(
              key: const Key('header-gold'),
              icon: const GoldIcon(),
              amount: gold!,
            ),
          if (chips != null) ...[
            if (gold != null) const SizedBox(width: 10),
            CurrencyAmount(
              key: const Key('header-metal'),
              icon: const MetalIcon(),
              amount: chips!,
            ),
          ],
          if (action != null) ...[const SizedBox(width: 4), action!],
          if (help.isNotEmpty) HelpButton(help),
        ],
      ),
    );
  }
}

/// Font size of the counters on the right of [ScreenHeader].
const double headerFontSize = 14;

extension HeaderInk on AppPalette {
  /// Colour of the header counters: white on dark designs, ink on light ones
  /// (white would vanish there).
  Color get headerInk => dark ? Colors.white : ink;
}

/// An amount with its currency icon in front, for the screen header.
class PriceLabel extends StatelessWidget {
  const PriceLabel(
    this.amount, {
    super.key,
    this.metal = false,
    this.prefix = '',
    this.reward = false,
  });
  final int amount;
  final bool metal, reward;
  final String prefix;
  @override
  Widget build(BuildContext context) => Semantics(
    label:
        '$prefix ${metal ? tr('メタル', 'Metal') : tr('ゴールド', 'Gold')} ${withCommas(amount)}',
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (prefix.isNotEmpty) ...[Text(prefix), const SizedBox(width: 6)],
        if (metal) const MetalIcon(size: 17) else const GoldIcon(size: 17),
        const SizedBox(width: 4),
        Text(
          "${reward ? '+' : ''}${withCommas(amount)}",
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
        ),
      ],
    ),
  );
}

class CurrencyAmount extends StatelessWidget {
  const CurrencyAmount({super.key, required this.icon, required this.amount});
  final Widget icon;
  final int amount;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      icon,
      const SizedBox(width: 4),
      Text(
        withCommas(amount),
        style: TextStyle(
          fontSize: headerFontSize,
          fontWeight: FontWeight.bold,
          color: context.pal.headerInk,
        ),
      ),
    ],
  );
}

/// Gold coin: a yellow disc with a "G" in it.
class GoldIcon extends StatelessWidget {
  const GoldIcon({super.key, this.size = 18});
  final double size;

  static const Color _face = Color(0xFFFFC928);
  static const Color _rim = Color(0xFFC58A00);
  static const Color _letter = Color(0xFF7A4E00);

  @override
  Widget build(BuildContext context) => Container(
    key: const Key('gold-icon'),
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: const RadialGradient(
        center: Alignment(-0.35, -0.35),
        colors: [Color(0xFFFFE787), _face],
      ),
      border: Border.all(color: _rim, width: size * 0.09),
    ),
    child: Text(
      'G',
      style: TextStyle(
        fontFamily: appFont,
        fontSize: size * 0.58,
        height: 1,
        fontWeight: FontWeight.w900,
        color: _letter,
      ),
    ),
  );
}

/// Metal (メタル, the rare gacha currency): a silver ingot seen from above
/// the front edge. The save data still calls it chips.
class MetalIcon extends StatelessWidget {
  const MetalIcon({super.key, this.size = 18});
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    key: const Key('metal-icon'),
    width: size,
    height: size,
    child: const CustomPaint(painter: _MetalPainter()),
  );
}

class _MetalPainter extends CustomPainter {
  const _MetalPainter();

  static const Color _light = Color(0xFFF4F7FA);
  static const Color _mid = Color(0xFFB9C3CE);
  static const Color _dark = Color(0xFF6B7785);
  static const Color _edge = Color(0xFF3E4752);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    // Top face (trapezoid) and front face of the ingot.
    final top = Path()
      ..moveTo(s * 0.28, s * 0.24)
      ..lineTo(s * 0.72, s * 0.24)
      ..lineTo(s * 0.92, s * 0.52)
      ..lineTo(s * 0.08, s * 0.52)
      ..close();
    final front = Path()
      ..moveTo(s * 0.08, s * 0.52)
      ..lineTo(s * 0.92, s * 0.52)
      ..lineTo(s * 0.92, s * 0.78)
      ..lineTo(s * 0.08, s * 0.78)
      ..close();
    canvas
      ..drawPath(
        top,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_light, _mid],
          ).createShader(Offset.zero & size),
      )
      ..drawPath(
        front,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_mid, _dark],
          ).createShader(Offset.zero & size),
      );
    final edge = Paint()
      ..color = _edge
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.06
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..drawPath(top, edge)
      ..drawPath(front, edge);
    // A glint on the top face.
    canvas.drawLine(
      Offset(s * 0.34, s * 0.31),
      Offset(s * 0.5, s * 0.31),
      Paint()
        ..color = Colors.white
        ..strokeWidth = s * 0.06
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_MetalPainter oldDelegate) => false;
}

String goldText(int gold) => 'G ${withCommas(gold)}';

/// Metal count (saved as chips), e.g. "メタル 5".
String chipText(int chips) =>
    tr('メタル ${withCommas(chips)}', 'Metal ${withCommas(chips)}');

/// Small bordered tag, e.g. "攻撃" or "SR". [color] defaults to the ink
/// colour; [inverted] draws it for use on the accent colour.
class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.inverted = false, this.color});
  final String text;
  final bool inverted;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final c = inverted ? p.onAccent : (color ?? p.ink);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      decoration: BoxDecoration(
        border: Border.all(color: c),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: Fs.caption,
          height: 1.2,
          fontWeight: FontWeight.bold,
          color: c,
        ),
      ),
    );
  }
}

/// Category tag of a block (攻撃 / 特殊 / 補助) in the category colour.
class BlockTag extends StatelessWidget {
  const BlockTag(this.type, {super.key, this.inverted = false});
  final BlockType type;
  final bool inverted;

  @override
  Widget build(BuildContext context) => Tag(
    blockTag(type),
    inverted: inverted,
    color: context.pal.category(type.category),
  );
}

/// Block card: the frame is the rarity colour, the tag the category.
class BlockCard extends StatelessWidget {
  const BlockCard({
    super.key,
    required this.type,
    this.level = 0,
    this.count,
    this.selected = false,
    this.active = false,
    this.dimmed = false,
    this.progress,
    this.onTap,
  });

  final BlockType type;
  final int level;

  /// "x3" in the corner; hidden when null.
  final int? count;

  /// Picked in a list (thicker frame, tinted).
  final bool selected;

  /// Running now in battle (filled with the accent colour).
  final bool active;

  /// Not usable now (used elsewhere, corrupted…).
  final bool dimmed;

  /// Progress of the running block, 0 to 1.
  final double? progress;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final rare = p.rarity(rarityOf(type));
    final fg = active ? p.onAccent : (dimmed ? p.muted : p.ink);
    return Opacity(
      opacity: dimmed ? 0.55 : 1,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: p.br,
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: active
                  ? p.accent
                  : selected
                  ? Color.alphaBlend(rare.withValues(alpha: 0.12), p.surface)
                  : p.surface,
              border: Border.all(
                color: rare,
                width: selected || active ? p.border + 1.5 : p.border + 0.5,
              ),
              borderRadius: p.br,
              boxShadow: active
                  ? p.glowOf(p.accent, blur: 12)
                  : p.glowOf(rare, blur: 6),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ChipBadge(type),
                    const Spacer(),
                    ChipBadge(type, rank: true),
                  ],
                ),
                Expanded(
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: ColoredBox(
                        color: type.secret ? Colors.white : Colors.transparent,
                        child: Icon(
                          chipGlyph(type),
                          size: 26,
                          color: type.secret ? Colors.black : fg,
                        ),
                      ),
                    ),
                  ),
                ),
                Text(
                  type.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: Fs.body,
                    fontWeight: FontWeight.bold,
                    color: fg,
                  ),
                ),
                if (progress != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: LinearProgressIndicator(
                      value: progress!.clamp(0, 1),
                      minHeight: 3,
                      backgroundColor: active
                          ? p.onAccent.withValues(alpha: 0.25)
                          : p.track,
                      color: active ? p.onAccent : p.accent,
                    ),
                  ),
                Row(
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (level > 0)
                              Text(
                                level < 1000
                                    ? tr('強化+$level ', 'Lv+$level ')
                                    : '${shortLevel(level)} ',
                                style: TextStyle(
                                  fontSize: Fs.caption,
                                  fontWeight: FontWeight.bold,
                                  color: fg,
                                ),
                              ),
                            Text(
                              '${gb(type.costGb)}GB',
                              style: TextStyle(
                                fontSize: Fs.caption,
                                color: active ? p.onAccent : p.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (count != null)
                      Text(
                        'x$count',
                        style: TextStyle(fontSize: Fs.caption, color: fg),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Name, rarity, cost and effect text of a block.
class BlockDetailBody extends StatelessWidget {
  const BlockDetailBody({
    super.key,
    required this.type,
    this.level = 0,
    this.note,
    this.footer,
    this.owned,
    this.favorite = false,
    this.onFavorite,
    this.onClose,
  });
  final BlockType type;
  final int level;
  final String? note;
  final Widget? footer;
  final int? owned;

  /// Whether the star is on; the star button shows only with [onFavorite].
  final bool favorite;
  final VoidCallback? onFavorite;
  final VoidCallback? onClose;

  Widget _line(String label, String value) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: const Color(0xff141f2b),
      borderRadius: BorderRadius.circular(5),
      border: Border.all(color: Colors.white24),
    ),
    child: Row(
      children: [
        Text(
          label,
          style: const TextStyle(color: Color(0xffb4c3d4), fontSize: 12),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) {
    final rare = context.pal.rarity(type.rarity);
    final body = Color.lerp(rare, const Color(0xff141c28), .52)!;
    return Container(
      padding: const EdgeInsets.fromLTRB(5, 5, 5, 0),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(body, Colors.white, .42)!,
            body,
            Color.lerp(body, Colors.black, .44)!,
          ],
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              border: Border.all(color: rare, width: 1.6),
              borderRadius: BorderRadius.circular(8),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xff263441),
                  Color(0xff0c111a),
                  Color(0xff0c111a),
                ],
                stops: [0, .45, 1],
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    ChipBadge(type, large: true),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        level > 0
                            ? tr(
                                '${type.label} 強化+${withCommas(level)}',
                                '${type.label} Lv+${withCommas(level)}',
                              )
                            : type.label,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    ChipBadge(type, rank: true, large: true),
                    if (onFavorite != null)
                      IconButton(
                        key: const Key('favorite'),
                        tooltip: favorite
                            ? tr('お気に入りを解除', 'Remove from favorites')
                            : tr('お気に入りに登録', 'Add to favorites'),
                        visualDensity: VisualDensity.compact,
                        onPressed: onFavorite,
                        icon: Icon(
                          favorite ? Icons.star : Icons.star_border,
                          color: favorite ? FavoriteMark.color : Colors.white,
                          size: 26,
                        ),
                      ),
                    if (onClose != null)
                      IconButton(
                        key: const Key('training-detail'),
                        tooltip: tr('詳細を閉じる', 'Close details'),
                        onPressed: onClose,
                        icon: const Icon(
                          Icons.close,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  blockDescription(type, level),
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.4,
                    color: Colors.white,
                  ),
                ),
                _FinerPoints(blockDetails(type, level)),
                const SizedBox(height: 9),
                _line(tr('コスト', 'Cost'), '${gb(type.costGb)}GB'),
                const SizedBox(height: 4),
                _line(tr('範囲', 'Range'), blockRange(type)),
                if (note != null)
                  Text(note!, style: const TextStyle(color: Color(0xffff9ba5))),
                if (footer != null) ...[const SizedBox(height: 6), footer!],
              ],
            ),
          ),
          SizedBox(
            height: 18,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (owned != null)
                  Text(
                    tr('所持 $owned枚', 'Owned $owned'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                const SizedBox(width: 10),
                const SizedBox(
                  width: 105,
                  height: 12,
                  child: CustomPaint(
                    painter: ChipContactsPainter(raised: true),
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

/// The 詳細説明 button of a chip and, once it is open, the examples and special
/// cases ([blockDetails]) under it. Nothing for a chip without any.
class _FinerPoints extends StatefulWidget {
  const _FinerPoints(this.points);
  final List<String> points;

  @override
  State<_FinerPoints> createState() => _FinerPointsState();
}

class _FinerPointsState extends State<_FinerPoints> {
  /// Only used outside a [GameScope], where there is nowhere to save it.
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    if (widget.points.isEmpty) return const SizedBox.shrink();
    final game = GameScope.maybeOf(context);
    final open = game?.chipDetailsOpen ?? _open;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        OutlinedButton.icon(
          key: const Key('chip-details'),
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            side: const BorderSide(color: Colors.white38),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            minimumSize: const Size(0, 34),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            textStyle: const TextStyle(fontFamily: appFont, fontSize: 13),
          ),
          onPressed: () {
            Sound.fx(Sfx.toggle);
            setState(() => _open = !open);
            game?.setChipDetailsOpen(!open);
          },
          icon: Icon(open ? Icons.expand_less : Icons.expand_more, size: 18),
          label: Text(
            open ? tr('詳細説明を閉じる', 'Hide details') : tr('詳細説明', 'Details'),
          ),
        ),
        if (open)
          for (final point in widget.points)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('・', style: _style),
                  Expanded(child: Text(point, style: _style)),
                ],
              ),
            ),
      ],
    );
  }

  static const _style = TextStyle(
    fontSize: 13,
    height: 1.4,
    color: Color(0xffd3dee9),
  );
}

/// Shows a block's detail card in the middle of the screen. Tapping
/// outside the card closes it. With [action], the card has a button for it
/// (e.g. 追加) that closes the card and runs it.
Future<void> showBlockPopup(
  BuildContext context,
  BlockType type, {
  int level = 0,
  String? actionLabel,
  VoidCallback? action,
}) {
  return showDialog<void>(
    useRootNavigator: false,
    context: context,
    builder: (ctx) => Dialog(
      key: const Key('block-detail'),
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(20),
      child: SingleChildScrollView(
        child: BlockDetailBody(
          type: type,
          level: level,
          footer: action == null
              ? null
              : FilledButton(
                  key: const Key('block-detail-action'),
                  style: primaryButton(),
                  onPressed: () {
                    PracticeScope.done(context, 'block-detail-action');
                    Navigator.of(ctx).pop();
                    action();
                  },
                  child: Text(actionLabel ?? 'OK'),
                ),
        ),
      ),
    ),
  );
}

/// Simple text chip for a category filter.
class FilterChips<T> extends StatelessWidget {
  const FilterChips({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final Map<T, String> options;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Wrap(
      spacing: 6,
      children: [
        for (final e in options.entries)
          ChoiceChip(
            label: Text(
              e.value,
              style: TextStyle(
                fontSize: Fs.body,
                color: e.key == selected ? p.onAccent : p.ink,
              ),
            ),
            showCheckmark: false,
            visualDensity: VisualDensity.compact,
            selected: e.key == selected,
            onSelected: (_) => onSelected(e.key),
          ),
      ],
    );
  }
}
