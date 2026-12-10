import 'dart:async';

import 'package:flutter/material.dart';

import 'game/game_state.dart';
import 'game/save_store.dart';
import 'services/admob_ad_service.dart';
import 'services/services.dart';
import 'ui/home_shell.dart';
import 'ui/transfer_screens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final (state, store) = await openGame(PrefsSaveStore());
  GameAutosave(state, store);
  final services = AppServices.fromEnvironment();
  final ads = services.ads;
  if (ads is AdMobAdService) unawaited(ads.start());
  runApp(ProgrammableApp(state: state, services: services));
  // Ad removal follows the store (refunds, purchases on another device
  // with the same store account). Unknown keeps the saved value.
  final removed = await services.purchases.removeAdsActive();
  if (removed != null) state.setAdsRemoved(removed);
}

class ProgrammableApp extends StatelessWidget {
  ProgrammableApp({super.key, GameState? state, AppServices? services})
    : state = state ?? GameState(),
      services = services ?? AppServices();

  final GameState state;

  /// Ads, store and data transfer. Stubs unless set up (see services.dart).
  final AppServices services;

  @override
  Widget build(BuildContext context) {
    return ServicesScope(
      services: services,
      child: GameScope(
        state: state,
        child: MaterialApp(
          title: 'PROGRAMMABLE',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: Colors.black,
              brightness: Brightness.light,
            ).copyWith(primary: const Color(0xFF222222)),
            scaffoldBackgroundColor: Colors.white,
            fontFamily: 'monospace',
            useMaterial3: true,
          ),
          // While a transfer upload waits, the whole app is locked on the ID
          // screen (spec on Notion, 5.7).
          builder: (context, child) => TransferGate(child: child!),
          home: const HomeShell(),
        ),
      ),
    );
  }
}
