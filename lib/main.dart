import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'audio/sound.dart';
import 'audio/sound_backend.dart';
import 'game/game_state.dart';
import 'game/save_store.dart';
import 'services/admob_ad_service.dart';
import 'services/purchase_service.dart';
import 'services/services.dart';
import 'ui/home_shell.dart';
import 'ui/opening_screen.dart';
import 'ui/practice.dart';
import 'ui/theme.dart';
import 'ui/transfer_screens.dart';
import 'l10n/l10n.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Until the player picks a language in 設定, follow the device.
  deviceLanguage = languageForCode(
    PlatformDispatcher.instance.locale.languageCode,
  );
  appLanguage = deviceLanguage; // a saved choice replaces it in openGame
  final (state, store) = await openGame(PrefsSaveStore());
  GameAutosave(state, store);
  final services = AppServices.fromEnvironment();
  // Sounds are made on the device (audio/sounds.dart). Phones play them
  // from launch, so the opening has its music; browsers allow no sound
  // before the first touch, which starts it there (SoundBridge).
  Sound.instance.backend = SoLoudSoundBackend();
  if (!kIsWeb) unawaited(Sound.instance.unlock());
  runApp(ProgrammableApp(state: state, services: services, opening: true));
  // After runApp, so the consent and tracking dialogs show over the opening
  // screen. Players without ads are not asked.
  final ads = services.ads;
  if (ads is AdMobAdService && !state.adsRemoved) unawaited(ads.start());
  // Purchases follow the store (refunds, purchases on another device with
  // the same store account). Unknown keeps the saved values.
  final owned = await services.purchases.active();
  if (owned != null) {
    state
      ..setAdsRemoved(owned.contains(StoreItem.removeAds))
      ..setDoubleGold(owned.contains(StoreItem.doubleGold));
  }
}

class ProgrammableApp extends StatelessWidget {
  ProgrammableApp({
    super.key,
    GameState? state,
    AppServices? services,
    this.opening = false,
  }) : state = state ?? GameState(),
       services = services ?? AppServices();

  /// Starts on the opening screen ("TAP TO START"). On in the app; tests
  /// usually go straight to ホーム.
  final bool opening;

  final GameState state;

  /// Ads, store and data transfer. Stubs unless set up (see services.dart).
  final AppServices services;

  @override
  Widget build(BuildContext context) {
    return ServicesScope(
      services: services,
      child: GameScope(
        state: state,
        // The design (設定 → デザイン) is part of the game state, so the
        // app rebuilds with the new theme as soon as it changes.
        child: Builder(
          builder: (context) {
            final game = GameScope.of(context);
            final palette = AppPalette.of(game.design, game.accent);
            _LanguageRefresh.check(context, game.language);
            return MaterialApp(
              title: tr('プログラマブル', 'Programmable'),
              debugShowCheckedModeBanner: false,
              theme: palette.toTheme(),
              navigatorObservers: [SoundNavigatorObserver()],
              // While a transfer upload waits, the whole app is locked on
              // the ID screen (spec on Notion, 5.7).
              builder: (context, child) =>
                  AnnotatedRegion<SystemUiOverlayStyle>(
                    value: palette.dark
                        ? SystemUiOverlayStyle.light
                        : SystemUiOverlayStyle.dark,
                    child: SoundBridge(
                      bgmOn: game.bgmOn,
                      seOn: game.seOn,
                      bgmVolume: game.bgmVolume,
                      seVolume: game.seVolume,
                      child: BannerFrame(child: TransferGate(child: child!)),
                    ),
                  ),
              // The practice ends on black (see Practice), and the home
              // screen fades in from it.
              home: _maybeOpening(
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 700),
                  child: game.needsTutorial
                      ? Practice(onFinish: game.finishTutorial, keepPrize: true)
                      : const HomeShell(),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _maybeOpening(Widget first) =>
      opening ? OpeningGate(child: first) : first;
}

/// Texts are picked when a widget builds (see l10n.dart), and many widgets
/// are const or cached, so a new language only shows once every widget
/// builds again. This marks the whole tree dirty after a change; screens
/// keep their state (the settings screen stays open).
abstract final class _LanguageRefresh {
  static AppLanguage? _last;

  static void check(BuildContext context, AppLanguage language) {
    final changed = _last != null && _last != language;
    _last = language;
    if (!changed) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) return;
      void rebuild(Element e) {
        e.markNeedsBuild();
        e.visitChildren(rebuild);
      }

      (context as Element).visitChildren(rebuild);
    });
  }
}
