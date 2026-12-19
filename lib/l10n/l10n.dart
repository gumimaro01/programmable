/// Language support (日本語 / English).
///
/// Every text the player sees is written in Japanese and English side by
/// side, either inline with [tr] or, for the names and descriptions of game
/// data (chips, parts, ...), in [dataEn] looked up by the Japanese text with
/// [trData].
///
/// The language in use is a global ([appLanguage]) so that game data and
/// plain functions can be translated without a BuildContext. GameState keeps
/// it in step with the player's setting (設定 → 言語), and the app rebuilds
/// every widget when it changes.
library;

import 'en_data.dart';

enum AppLanguage {
  ja('日本語'),
  en('English');

  const AppLanguage(this.label);

  /// Name of the language in that language, for the settings screen.
  final String label;
}

/// Language used for the texts now.
AppLanguage appLanguage = AppLanguage.ja;

/// Language picked when the player has not chosen one: Japanese on a
/// Japanese device, English everywhere else. Set from the device locale at
/// start (main.dart); Japanese until then, so tests stay in Japanese.
AppLanguage deviceLanguage = AppLanguage.ja;

/// The language for a device language code ("ja", "en", ...).
AppLanguage languageForCode(String code) =>
    code == 'ja' ? AppLanguage.ja : AppLanguage.en;

bool get isEnglish => appLanguage == AppLanguage.en;

/// [ja] or [en], whichever matches the language in use.
String tr(String ja, String en) => isEnglish ? en : ja;

/// English for a Japanese text from the game data, or the text itself in
/// Japanese (and when no English is listed).
String trData(String ja) => isEnglish ? (dataEn[ja] ?? ja) : ja;
