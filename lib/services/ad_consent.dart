import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The consent calls this app makes, so tests can stand in for the SDKs.
abstract class ConsentApi {
  /// Asks Google whether this user needs a consent message. Throws when the
  /// answer cannot be had (offline, or no message set up in AdMob).
  Future<void> update();

  /// Shows the consent message if one is needed and not answered yet.
  Future<void> showFormIfRequired();
  Future<bool> canRequestAds();
  Future<bool> privacyOptionsRequired();
  Future<void> showPrivacyOptions();

  /// Whether GDPR applies, and the user's answers per purpose as a string of
  /// 0 and 1 (IAB TCF, written to the device by the consent message).
  Future<(bool, String)> tcf();

  /// Shows the iOS tracking permission dialog (once per install; iOS
  /// ignores later calls).
  Future<void> requestTracking();
}

/// Google's UMP SDK (part of `google_mobile_ads`) and the iOS App Tracking
/// Transparency dialog (ios/Runner/AppDelegate.swift).
///
/// The messages themselves are written and published in AdMob, under
/// "Privacy & messaging".
class UmpConsentApi implements ConsentApi {
  static const _tracking = MethodChannel('programmable/tracking');

  @override
  Future<void> update() {
    final done = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      done.complete,
      (error) => done.completeError(StateError(error.message)),
    );
    return done.future;
  }

  @override
  Future<void> showFormIfRequired() =>
      ConsentForm.loadAndShowConsentFormIfRequired((error) {
        if (error != null) debugPrint('Consent message: ${error.message}');
      });

  @override
  Future<bool> canRequestAds() => ConsentInformation.instance.canRequestAds();

  @override
  Future<bool> privacyOptionsRequired() async =>
      await ConsentInformation.instance.getPrivacyOptionsRequirementStatus() ==
      PrivacyOptionsRequirementStatus.required;

  @override
  Future<void> showPrivacyOptions() =>
      ConsentForm.showPrivacyOptionsForm((error) {
        if (error != null) debugPrint('Privacy options: ${error.message}');
      });

  @override
  Future<(bool, String)> tcf() async {
    final prefs = SharedPreferencesAsync();
    return (
      await prefs.getInt('IABTCF_gdprApplies') == 1,
      await prefs.getString('IABTCF_PurposeConsents') ?? '',
    );
  }

  @override
  Future<void> requestTracking() => _tracking.invokeMethod<void>('request');
}

/// Gathers what is needed before the first ad: the consent message in the
/// EU/EEA, the UK and Switzerland, then the tracking dialog on iOS.
class AdConsent {
  AdConsent({ConsentApi? api, this.countryCode, TargetPlatform? platform})
    : _api = api ?? UmpConsentApi(),
      _platform = platform ?? defaultTargetPlatform;

  final ConsentApi _api;
  final TargetPlatform _platform;

  /// Region of the device; read from the system when null.
  final String? countryCode;

  /// Countries where ads need consent first: EU, EEA, UK and Switzerland.
  static const consentCountries = {
    'AT', 'BE', 'BG', 'HR', 'CY', 'CZ', 'DK', 'EE', 'FI', 'FR', 'DE', 'GR', //
    'HU', 'IE', 'IT', 'LV', 'LT', 'LU', 'MT', 'NL', 'PL', 'PT', 'RO', 'SK',
    'SI', 'ES', 'SE', 'IS', 'LI', 'NO', 'GB', 'CH',
  };

  /// Shows the messages that apply. Completes with whether ads may load.
  Future<bool> gather() async {
    var updated = false;
    try {
      await _api.update();
      updated = true;
      await _api.showFormIfRequired();
    } catch (e) {
      debugPrint('Consent status is not available: $e');
    }
    // After a failed update this is the answer from an earlier launch.
    var allowed = await _try(_api.canRequestAds) ?? false;
    if (!allowed && !updated) {
      // Unknown: only hold ads back where consent is needed.
      final country =
          countryCode ?? PlatformDispatcher.instance.locale.countryCode;
      allowed = !consentCountries.contains(country?.toUpperCase());
    }
    if (allowed && _platform == TargetPlatform.iOS) await _askTracking();
    return allowed;
  }

  /// Someone who refused in the consent message must not be asked again by
  /// the tracking dialog (App Review rejects that). Purpose 1 is storing and
  /// reading identifiers on the device.
  Future<void> _askTracking() async {
    final answers = await _try(_api.tcf);
    if (answers == null) return;
    final (gdprApplies, purposes) = answers;
    if (gdprApplies && !purposes.startsWith('1')) return;
    await _try(_api.requestTracking);
  }

  /// Whether the settings screen must offer a way to change the answer.
  Future<bool> optionsRequired() async =>
      await _try(_api.privacyOptionsRequired) ?? false;

  Future<void> showOptions() => _try(_api.showPrivacyOptions);

  static Future<T?> _try<T>(Future<T> Function() call) async {
    try {
      return await call();
    } catch (e) {
      debugPrint('Consent call failed: $e');
      return null;
    }
  }
}
