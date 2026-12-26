import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/services/ad_consent.dart';

class FakeConsentApi implements ConsentApi {
  FakeConsentApi({
    this.updateFails = false,
    this.allowed = true,
    this.answers = (false, ''),
  });

  final bool updateFails, allowed;
  final (bool, String) answers;
  final calls = <String>[];

  @override
  Future<void> update() async {
    calls.add('update');
    if (updateFails) throw StateError('no form configured');
  }

  @override
  Future<void> showFormIfRequired() async => calls.add('form');

  @override
  Future<bool> canRequestAds() async => allowed;

  @override
  Future<bool> privacyOptionsRequired() async => throw StateError('no plugin');

  @override
  Future<void> showPrivacyOptions() async => calls.add('options');

  @override
  Future<(bool, String)> tcf() async => answers;

  @override
  Future<void> requestTracking() async => calls.add('tracking');
}

void main() {
  Future<bool> gather(
    FakeConsentApi api, {
    String country = 'JP',
    TargetPlatform platform = TargetPlatform.iOS,
  }) => AdConsent(api: api, countryCode: country, platform: platform).gather();

  test('the consent message comes before the tracking dialog', () async {
    final api = FakeConsentApi(answers: (true, '1111'));
    expect(await gather(api, country: 'DE'), isTrue);
    expect(api.calls, ['update', 'form', 'tracking']);
  });

  test('refusing in the consent message skips the tracking dialog', () async {
    for (final purposes in ['', '0000']) {
      final api = FakeConsentApi(answers: (true, purposes));
      expect(await gather(api, country: 'DE'), isTrue);
      expect(api.calls, ['update', 'form']);
    }
  });

  test('where GDPR does not apply iOS still asks for tracking', () async {
    final api = FakeConsentApi();
    expect(await gather(api), isTrue);
    expect(api.calls.last, 'tracking');
  });

  test('Android has no tracking dialog', () async {
    final api = FakeConsentApi();
    expect(await gather(api, platform: TargetPlatform.android), isTrue);
    expect(api.calls, ['update', 'form']);
  });

  test('unknown consent holds ads back only where it is needed', () async {
    FakeConsentApi unknown() =>
        FakeConsentApi(updateFails: true, allowed: false);
    expect(await gather(unknown()), isTrue);
    final uk = unknown();
    expect(await gather(uk, country: 'GB'), isFalse);
    expect(uk.calls, ['update']);
  });

  test('consent still missing after the message means no ads', () async {
    expect(await gather(FakeConsentApi(allowed: false)), isFalse);
  });

  test('a failing SDK call hides the settings entry', () async {
    expect(await AdConsent(api: FakeConsentApi()).optionsRequired(), isFalse);
  });
}
