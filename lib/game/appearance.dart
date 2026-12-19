import 'package:flutter/painting.dart';

import '../l10n/l10n.dart';

/// The three looks the player can pick in 設定 → デザイン. B (terminal) is
/// the default.
enum DesignTheme {
  terminal('ダーク・ハッカー端末', '黒地に発光色'),
  mono('モノクロ・ターミナル', '白地に黒の線画'),
  blueprint('設計図（ブループリント）', '明るい紙に青');

  const DesignTheme(this._label, this._note);
  final String _label;
  final String _note;
  String get label => trData(_label);
  String get note => trData(_note);
}

/// Accent colour (buttons, the timer, the running block…). [standard] is
/// the design's own accent: green for terminal, black for mono and blue
/// for blueprint.
enum AccentChoice {
  standard('標準'),
  green('グリーン'),
  cyan('シアン'),
  blue('ブルー'),
  purple('パープル'),
  pink('ピンク'),
  amber('アンバー');

  const AccentChoice(this._label);
  final String _label;
  String get label => trData(_label);

  /// The colour on a dark (true) or light (false) background. Null for
  /// [standard].
  Color? colorOn({required bool dark}) => switch (this) {
    standard => null,
    green => dark ? const Color(0xFF39FF88) : const Color(0xFF14A44D),
    cyan => dark ? const Color(0xFF22D3EE) : const Color(0xFF0891B2),
    blue => dark ? const Color(0xFF60A5FA) : const Color(0xFF2F6BFF),
    purple => dark ? const Color(0xFFC084FC) : const Color(0xFF7C3AED),
    pink => dark ? const Color(0xFFFF5FA2) : const Color(0xFFDB2777),
    amber => dark ? const Color(0xFFFFC53D) : const Color(0xFFD97706),
  };
}
