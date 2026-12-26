import 'package:flutter/material.dart';

import '../battle/blocks.dart';
import '../game/appearance.dart';

export '../game/appearance.dart';

/// Text sizes: five steps (plus the big display numbers). Nothing smaller
/// than [caption].
abstract final class Fs {
  static const double caption = 11;
  static const double body = 13;
  static const double title = 16;
  static const double heading = 22;
  static const double display = 44;
}

/// The bundled monospace font with Japanese (M PLUS 1 Code, SIL OFL).
const appFont = 'MPLUS1Code';

/// Colours and shapes of one design. Read it with `context.pal`.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.design,
    required this.dark,
    required this.bg,
    required this.surface,
    required this.stage,
    required this.ink,
    required this.muted,
    required this.line,
    required this.track,
    required this.accent,
    required this.onAccent,
    required this.danger,
    required this.enemy,
    required this.enemyEye,
    required this.radius,
    required this.border,
    required this.glow,
    required this.rarityColors,
    required this.categoryColors,
  });

  final DesignTheme design;
  final bool dark;

  /// Screen background.
  final Color bg;

  /// Cards and panels.
  final Color surface;

  /// The battle stage behind the enemy.
  final Color stage;

  /// Main text and strong lines.
  final Color ink;

  /// Secondary text.
  final Color muted;

  /// Borders of panels and cards.
  final Color line;

  /// Empty part of meters, selected tab background.
  final Color track;

  /// Primary buttons, the timer, the running block.
  final Color accent;

  /// Text on [accent].
  final Color onAccent;

  /// Errors and destructive actions.
  final Color danger;

  final Color enemy;
  final Color enemyEye;

  /// Corner radius of panels, cards and buttons. Small parts (tags,
  /// meters) use [radiusSm].
  final double radius;
  static const double radiusSm = 4;

  /// Width of panel and card borders.
  final double border;

  /// Neon glow around accents and the enemy (terminal only).
  final bool glow;

  final Map<Rarity, Color> rarityColors;
  final Map<BlockCategory, Color> categoryColors;

  /// Card frame colour: the rarity.
  Color rarity(Rarity r) => rarityColors[r]!;

  /// Tag colour: the category (攻撃 / 特殊 / 補助).
  Color category(BlockCategory c) => categoryColors[c]!;

  BorderRadius get br => BorderRadius.circular(radius);

  /// Bottom bars: the tab bar, the ad space under it and the battle
  /// controls.
  Color get navBar => dark ? const Color(0xFF0E141B) : surface;

  /// Console boxes (gacha log, code view): near-black with accent text on
  /// the dark design, ink with background-coloured text on the light ones.
  Color get consoleBg => dark ? const Color(0xFF05080C) : ink;
  Color get consoleFg => dark ? accent : bg;

  /// Soft glow for accents on the dark design; none elsewhere.
  List<BoxShadow> glowOf(Color c, {double blur = 10}) => glow
      ? [BoxShadow(color: c.withValues(alpha: 0.45), blurRadius: blur)]
      : const [];

  static AppPalette of(DesignTheme design, AccentChoice accent) {
    final base = switch (design) {
      DesignTheme.terminal => _terminal,
      DesignTheme.mono => _mono,
      DesignTheme.blueprint => _blueprint,
    };
    final a = accent.colorOn(dark: base.dark);
    if (a == null) return base;
    return base.copyWith(accent: a, onAccent: onColor(a));
  }

  /// Readable text colour on [c].
  static Color onColor(Color c) =>
      c.computeLuminance() > 0.35 ? const Color(0xFF0B0F14) : Colors.white;

  static const _terminal = AppPalette(
    design: DesignTheme.terminal,
    dark: true,
    bg: Color(0xFF0B0F14),
    surface: Color(0xFF121922),
    stage: Color(0xFF0F1620),
    ink: Color(0xFFE6EDF3),
    muted: Color(0xFF8B98A6),
    line: Color(0xFF2A3644),
    track: Color(0xFF1F2A36),
    accent: Color(0xFF39FF88),
    onAccent: Color(0xFF06210F),
    danger: Color(0xFFFF5C7A),
    enemy: Color(0xFFFF4D6D),
    enemyEye: Color(0xFFFF4D6D),
    radius: 6,
    border: 1,
    glow: true,
    rarityColors: {
      Rarity.c: Color(0xFF8B98A6),
      Rarity.uc: Color(0xFF4ADE80),
      Rarity.r: Color(0xFF38BDF8),
      Rarity.sr: Color(0xFFC084FC),
      Rarity.ssr: Color(0xFFFACC15),
      Rarity.lr: Color(0xFFFB923C),
      Rarity.xr: Color(0xFFFF5FA2),
      Rarity.zr: Color(0xFFD0FFFB),
      Rarity.ur: Color(0xFFFF3D3D),
    },
    categoryColors: {
      BlockCategory.attack: Color(0xFFFF8076),
      BlockCategory.special: Color(0xFF42EDDA),
      BlockCategory.mod: Color(0xFFEEF3FF),
    },
  );

  static const _mono = AppPalette(
    design: DesignTheme.mono,
    dark: false,
    bg: Colors.white,
    surface: Colors.white,
    stage: Color(0xFFF2F2F2),
    ink: Color(0xFF222222),
    muted: Color(0xFF767676),
    line: Color(0xFF222222),
    track: Color(0xFFE5E5E5),
    accent: Color(0xFF222222),
    onAccent: Colors.white,
    danger: Color(0xFFD32F2F),
    enemy: Color(0xFF333333),
    enemyEye: Colors.white,
    radius: 10,
    border: 1.5,
    glow: false,
    rarityColors: {
      Rarity.c: Color(0xFF9E9E9E),
      Rarity.uc: Color(0xFF16A34A),
      Rarity.r: Color(0xFF2563EB),
      Rarity.sr: Color(0xFF9333EA),
      Rarity.ssr: Color(0xFFCA8A04),
      Rarity.lr: Color(0xFFEA580C),
      Rarity.xr: Color(0xFFDB2777),
      Rarity.zr: Color(0xFF006A72),
      Rarity.ur: Color(0xFFB00020),
    },
    categoryColors: {
      BlockCategory.attack: Color(0xFF222222),
      BlockCategory.special: Color(0xFF222222),
      BlockCategory.mod: Color(0xFF222222),
    },
  );

  static const _blueprint = AppPalette(
    design: DesignTheme.blueprint,
    dark: false,
    bg: Color(0xFFF4F7FB),
    surface: Colors.white,
    stage: Color(0xFFE8F0FE),
    ink: Color(0xFF1B2440),
    muted: Color(0xFF5E6B88),
    line: Color(0xFFD3DCEB),
    track: Color(0xFFDCE4F2),
    accent: Color(0xFF2F6BFF),
    onAccent: Colors.white,
    danger: Color(0xFFE5484D),
    enemy: Color(0xFF2F6BFF),
    enemyEye: Colors.white,
    radius: 14,
    border: 1,
    glow: false,
    rarityColors: {
      Rarity.c: Color(0xFF94A3B8),
      Rarity.uc: Color(0xFF16A34A),
      Rarity.r: Color(0xFF3B82F6),
      Rarity.sr: Color(0xFFA855F7),
      Rarity.ssr: Color(0xFFF59E0B),
      Rarity.lr: Color(0xFFEA580C),
      Rarity.xr: Color(0xFFEC4899),
      Rarity.zr: Color(0xFF00787D),
      Rarity.ur: Color(0xFFC2001F),
    },
    categoryColors: {
      BlockCategory.attack: Color(0xFFE5484D),
      BlockCategory.special: Color(0xFF00776F),
      BlockCategory.mod: Color(0xFF354269),
    },
  );

  @override
  AppPalette copyWith({Color? accent, Color? onAccent}) => AppPalette(
    design: design,
    dark: dark,
    bg: bg,
    surface: surface,
    stage: stage,
    ink: ink,
    muted: muted,
    line: line,
    track: track,
    accent: accent ?? this.accent,
    onAccent: onAccent ?? this.onAccent,
    danger: danger,
    enemy: enemy,
    enemyEye: enemyEye,
    radius: radius,
    border: border,
    glow: glow,
    rarityColors: rarityColors,
    categoryColors: categoryColors,
  );

  @override
  AppPalette lerp(AppPalette? other, double t) =>
      other == null || t < 0.5 ? this : other;

  /// The Material theme for this palette, so stock widgets (dialogs, chips,
  /// the tab bar, snack bars…) match the rest.
  ThemeData toTheme() {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: accent,
          brightness: dark ? Brightness.dark : Brightness.light,
        ).copyWith(
          primary: accent,
          onPrimary: onAccent,
          secondary: accent,
          onSecondary: onAccent,
          surface: surface,
          onSurface: ink,
          onSurfaceVariant: muted,
          outline: line,
          outlineVariant: line,
          error: danger,
          surfaceContainerHighest: track,
        );
    final shape = RoundedRectangleBorder(borderRadius: br);
    final text =
        (dark ? Typography.whiteMountainView : Typography.blackMountainView)
            .apply(fontFamily: appFont, bodyColor: ink, displayColor: ink);
    return ThemeData(
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          for (final platform in TargetPlatform.values)
            platform: const _PageFade(),
        },
      ),
      useMaterial3: true,
      brightness: dark ? Brightness.dark : Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      canvasColor: bg,
      fontFamily: appFont,
      textTheme: text,
      dividerColor: line,
      dividerTheme: DividerThemeData(color: line, thickness: 1),
      iconTheme: IconThemeData(color: ink),
      extensions: [this],
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: accent,
        linearTrackColor: track,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: br,
          side: BorderSide(color: line, width: border),
        ),
        titleTextStyle: TextStyle(
          fontFamily: appFont,
          fontSize: Fs.title,
          fontWeight: FontWeight.bold,
          color: ink,
        ),
        contentTextStyle: TextStyle(
          fontFamily: appFont,
          fontSize: Fs.body,
          color: ink,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(radius)),
          side: BorderSide(color: line, width: border),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: dark ? surface : ink,
        contentTextStyle: TextStyle(
          fontFamily: appFont,
          fontSize: Fs.body,
          color: dark ? ink : bg,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: br,
          side: dark ? BorderSide(color: line) : BorderSide.none,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: navBar,
        surfaceTintColor: Colors.transparent,
        indicatorColor: track,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => TextStyle(
            fontFamily: appFont,
            fontSize: Fs.caption,
            fontWeight: s.contains(WidgetState.selected)
                ? FontWeight.bold
                : FontWeight.normal,
            color: s.contains(WidgetState.selected)
                ? (design == DesignTheme.mono ? ink : accent)
                : muted,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        selectedColor: accent,
        disabledColor: track,
        side: BorderSide(color: dark ? line : ink.withValues(alpha: 0.6)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusSm * 2),
        ),
        labelStyle: TextStyle(
          fontFamily: appFont,
          fontSize: Fs.body,
          color: ink,
        ),
        secondaryLabelStyle: TextStyle(
          fontFamily: appFont,
          fontSize: Fs.body,
          color: onAccent,
        ),
        checkmarkColor: onAccent,
        showCheckmark: false,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: ink,
        textColor: ink,
        subtitleTextStyle: TextStyle(
          fontFamily: appFont,
          fontSize: Fs.caption,
          color: muted,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: design == DesignTheme.mono ? ink : accent,
          shape: shape,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: onAccent,
          disabledBackgroundColor: track,
          disabledForegroundColor: muted,
          shape: shape,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ink,
          side: BorderSide(color: line, width: border),
          shape: shape,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: accent,
          selectedForegroundColor: onAccent,
          foregroundColor: ink,
          side: BorderSide(color: line, width: border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(
          borderRadius: br,
          borderSide: BorderSide(color: line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: br,
          borderSide: BorderSide(color: line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: br,
          borderSide: BorderSide(color: accent, width: 1.5),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(color: surface),
      dropdownMenuTheme: DropdownMenuThemeData(
        menuStyle: MenuStyle(backgroundColor: WidgetStatePropertyAll(surface)),
      ),
    );
  }
}

extension PaletteContext on BuildContext {
  /// The current design's colours and shapes.
  AppPalette get pal =>
      Theme.of(this).extension<AppPalette>() ??
      AppPalette.of(DesignTheme.terminal, AccentChoice.standard);
}

class _PageFade extends PageTransitionsBuilder {
  const _PageFade();
  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return FadeTransition(
      opacity: animation.drive(
        CurveTween(curve: const Interval(.5, 1, curve: Curves.easeOut)),
      ),
      child: FadeTransition(
        opacity: ReverseAnimation(
          secondaryAnimation.drive(
            CurveTween(curve: const Interval(0, .5, curve: Curves.easeIn)),
          ),
        ),
        child: child,
      ),
    );
  }
}
