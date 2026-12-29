import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ad_consent.dart';
import 'ad_service.dart';

/// AdMob ad unit IDs for one platform.
class AdMobUnits {
  const AdMobUnits({required this.banner, required this.rewarded});
  final String banner;
  final String rewarded;
}

/// Which ad units the app uses.
///
/// Release builds (App Store, Google Play, TestFlight) always use the
/// production ad units. Debug and profile builds, which run only on
/// development devices, use Google's sample units instead, so tapping your
/// own ads during development can never happen by accident (AdMob may
/// suspend the account for that).
///
/// The AdMob app ID is not set here: it lives in the native config,
/// android/gradle.properties (`admobAppId`) and ios/Flutter/AdMob.xcconfig
/// (`ADMOB_APP_ID`), because the SDK reads it before Dart starts.
class AdMobConfig {
  const AdMobConfig({required this.units, required this.isProduction});

  final AdMobUnits units;
  final bool isProduction;

  /// Google's sample ad units for debug builds, always safe to show and
  /// tap. Never used by a release build.
  static const testAndroid = AdMobUnits(
    banner: 'ca-app-pub-3940256099942544/9214589741',
    rewarded: 'ca-app-pub-3940256099942544/5224354917',
  );
  static const testIos = AdMobUnits(
    banner: 'ca-app-pub-3940256099942544/2435281174',
    rewarded: 'ca-app-pub-3940256099942544/1712485313',
  );

  /// The owner's production ad units for Android (AdMob app
  /// ca-app-pub-1928364241714895~9537344474).
  static const productionAndroid = AdMobUnits(
    banner: 'ca-app-pub-1928364241714895/3818113937',
    rewarded: 'ca-app-pub-1928364241714895/3626542240',
  );

  /// The owner's production ad units for iOS (AdMob app
  /// ca-app-pub-1928364241714895~6953085725).
  static const productionIos = AdMobUnits(
    banner: 'ca-app-pub-1928364241714895/5256860677',
    rewarded: 'ca-app-pub-1928364241714895/1780650093',
  );

  /// The config for [platform] (default: this device), or null where
  /// AdMob does not run (web, desktop).
  static AdMobConfig? forPlatform({
    TargetPlatform? platform,
    bool production = kReleaseMode,
  }) {
    if (kIsWeb) return null;
    final (test, prod) = switch (platform ?? defaultTargetPlatform) {
      TargetPlatform.android => (testAndroid, productionAndroid),
      TargetPlatform.iOS => (testIos, productionIos),
      _ => (null, null),
    };
    if (test == null || prod == null) return null;
    if (production) return AdMobConfig(units: prod, isProduction: true);
    return AdMobConfig(units: test, isProduction: false);
  }
}

/// Ads through Google AdMob (`google_mobile_ads`).
///
/// No ad loads before [AdConsent] is done (consent message in the EU/UK and
/// the iOS tracking dialog).
///
/// TODO(owner): before release, publish the European regulations message in
/// AdMob (Privacy & messaging) for both apps, add app-ads.txt, and fill in
/// the store privacy declarations.
class AdMobAdService implements AdService {
  AdMobAdService(this.config, {AdConsent? consent})
    : _consent = consent ?? AdConsent();

  final AdMobConfig config;
  final AdConsent _consent;
  Future<bool>? _started;

  /// Asks for consent where needed and starts the SDK. Completes with
  /// whether ads may load. Safe to call more than once; tries again after a
  /// call that ended without consent.
  Future<bool> start() => _started ??= _start();

  Future<bool> _start() async {
    if (!await _consent.gather()) {
      _started = null;
      return false;
    }
    await MobileAds.instance.initialize();
    return true;
  }

  @override
  Future<bool> privacyOptionsRequired() => _consent.optionsRequired();

  @override
  Future<void> showPrivacyOptions() => _consent.showOptions();

  @override
  Future<bool> showRewarded(BuildContext context) async {
    if (!await start()) return false;
    final loaded = Completer<RewardedAd?>();
    await RewardedAd.load(
      adUnitId: config.units.rewarded,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: loaded.complete,
        onAdFailedToLoad: (error) {
          debugPrint('AdMob rewarded failed to load: $error');
          loaded.complete(null);
        },
      ),
    );
    final ad = await loaded.future.timeout(
      const Duration(seconds: 15),
      onTimeout: () => null,
    );
    if (ad == null) return false;

    var earned = false;
    final closed = Completer<void>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        if (!closed.isCompleted) closed.complete();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        debugPrint('AdMob rewarded failed to show: $error');
        ad.dispose();
        if (!closed.isCompleted) closed.complete();
      },
    );
    await ad.show(onUserEarnedReward: (_, _) => earned = true);
    await closed.future;
    // The reward is paid only for an ad watched to the end.
    return earned;
  }

  @override
  Widget banner(BuildContext context) =>
      _AdMobBanner(key: const Key('adBanner'), service: this);
}

/// How long to wait before loading the banner again after [failures] failed
/// loads in a row: 30 seconds, doubling up to 5 minutes. The wait keeps the
/// app from flooding AdMob with requests while offline or without an ad to
/// serve.
@visibleForTesting
Duration bannerRetryDelay(int failures) =>
    Duration(seconds: math.min(30 << math.min(failures - 1, 4), 300));

/// Adaptive banner as wide as the screen and at most [adSlotHeight] tall.
/// Takes no space until an ad loads. After a failed load it tries again by
/// itself, see [bannerRetryDelay].
class _AdMobBanner extends StatefulWidget {
  const _AdMobBanner({super.key, required this.service});
  final AdMobAdService service;

  @override
  State<_AdMobBanner> createState() => _AdMobBannerState();
}

class _AdMobBannerState extends State<_AdMobBanner> {
  BannerAd? _ad;
  bool _loaded = false;
  AdSize? _served;
  int? _width;
  Timer? _retry;
  int _failures = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final width = MediaQuery.sizeOf(context).width.truncate();
    if (width != _width) {
      _width = width;
      _load(width);
    }
  }

  Future<void> _load(int width) async {
    _retry?.cancel();
    if (!await widget.service.start()) return;
    // An adaptive banner capped at the slot height. The large anchored
    // adaptive size lets Google serve banners about twice as tall, which
    // left little room for the screen above it.
    final size = AdSize.getInlineAdaptiveBannerAdSize(
      width,
      adSlotHeight.toInt(),
    );
    if (!mounted) return;
    await _ad?.dispose();
    final ad = BannerAd(
      adUnitId: widget.service.config.units.banner,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (loaded) async {
          _failures = 0;
          // Size the view to the ad actually served, so no empty (white)
          // part of the native view shows around it.
          final served = await (loaded as BannerAd).getPlatformAdSize();
          if (mounted) {
            setState(() {
              _served = served;
              _loaded = true;
            });
          }
        },
        onAdFailedToLoad: (ad, error) {
          debugPrint('AdMob banner failed to load: $error');
          ad.dispose();
          // An ad replaced since (the screen width changed) is not retried.
          if (!mounted || !identical(ad, _ad)) return;
          setState(() {
            _ad = null;
            _loaded = false;
          });
          _failures++;
          _retry?.cancel();
          _retry = Timer(bannerRetryDelay(_failures), () => _load(width));
        },
      ),
    );
    setState(() {
      _ad = ad;
      _loaded = false;
      _served = null;
    });
    await ad.load();
  }

  @override
  void dispose() {
    _retry?.cancel();
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (ad == null || !_loaded) return const SizedBox.shrink();
    final size = _served ?? ad.size;
    return SizedBox(
      width: size.width.toDouble(),
      height: size.height.toDouble(),
      child: AdWidget(ad: ad),
    );
  }
}
