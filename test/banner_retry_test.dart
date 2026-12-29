import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
// The plugin's own channel, to stand in for the native SDK.
// ignore: implementation_imports
import 'package:google_mobile_ads/src/ad_instance_manager.dart';
import 'package:programmable/services/admob_ad_service.dart';

class _GrantedAdService extends AdMobAdService {
  _GrantedAdService()
    : super(AdMobConfig.forPlatform(platform: TargetPlatform.iOS)!);

  @override
  Future<bool> start() async => true;
}

void main() {
  test('the wait doubles up to 5 minutes', () {
    expect(
      [for (var n = 1; n <= 6; n++) bannerRetryDelay(n).inSeconds],
      [30, 60, 120, 240, 300, 300],
    );
    expect(bannerRetryDelay(1000).inSeconds, 300);
  });

  testWidgets('a banner that failed to load is loaded again', (tester) async {
    final loads = <int>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(instanceManager.channel, (call) async {
      if (call.method == 'loadBannerAd') {
        loads.add((call.arguments as Map)['adId'] as int);
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(instanceManager.channel, null),
    );

    Future<void> fail() async {
      final channel = instanceManager.channel;
      await messenger.handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(
          MethodCall('onAdEvent', {
            'adId': loads.last,
            'eventName': 'onAdFailedToLoad',
            'loadAdError': LoadAdError(1, 'domain', 'no fill', null),
          }),
        ),
        (_) {},
      );
      await tester.pump();
    }

    final service = _GrantedAdService();
    await tester.pumpWidget(
      MaterialApp(home: Builder(builder: (c) => service.banner(c))),
    );
    await tester.pump();
    expect(loads, hasLength(1));

    await fail();
    await tester.pump(const Duration(seconds: 29));
    expect(loads, hasLength(1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(loads, hasLength(2));

    // The second failure in a row waits longer.
    await fail();
    await tester.pump(const Duration(seconds: 59));
    expect(loads, hasLength(2));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(loads, hasLength(3));

    // Nothing is left running once the banner is gone.
    await fail();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 10));
    expect(loads, hasLength(3));
  });
}
