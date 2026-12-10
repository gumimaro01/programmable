import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/services/ad_service.dart';
import 'package:programmable/services/admob_ad_service.dart';
import 'package:programmable/services/services.dart';

void main() {
  test('test ads are the default on both platforms', () {
    final android = AdMobConfig.forPlatform(platform: TargetPlatform.android)!;
    expect(android.isProduction, isFalse);
    expect(android.units.banner, AdMobConfig.testAndroid.banner);
    expect(android.units.rewarded, AdMobConfig.testAndroid.rewarded);
    final ios = AdMobConfig.forPlatform(platform: TargetPlatform.iOS)!;
    expect(ios.units.banner, AdMobConfig.testIos.banner);
  });

  test('production units only with the production switch', () {
    final android = AdMobConfig.forPlatform(
      platform: TargetPlatform.android,
      production: true,
    )!;
    expect(android.isProduction, isTrue);
    expect(android.units.banner, 'ca-app-pub-1928364241714895/3818113937');
    expect(android.units.rewarded, 'ca-app-pub-1928364241714895/3626542240');
    final ios = AdMobConfig.forPlatform(
      platform: TargetPlatform.iOS,
      production: true,
    )!;
    expect(ios.isProduction, isTrue);
    expect(ios.units.banner, 'ca-app-pub-1928364241714895/5256860677');
    expect(ios.units.rewarded, 'ca-app-pub-1928364241714895/1780650093');
  });

  test('a platform without production units stays on test ads', () {
    const empty = AdMobUnits(banner: '', rewarded: '');
    expect(empty.isComplete, isFalse);
  });

  test('no AdMob on desktop; the stub is used', () {
    expect(AdMobConfig.forPlatform(platform: TargetPlatform.linux), isNull);
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    expect(AppServices.fromEnvironment().ads, isA<StubAdService>());
  });
}
