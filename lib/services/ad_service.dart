import 'package:flutter/material.dart';

import '../ui/widgets.dart';
import '../l10n/l10n.dart';

/// Height kept under the tab bar for the banner ad while ads show, and the
/// tallest banner requested, so a banner never takes more than this.
const double adSlotHeight = 60;

/// Shows ads: the banner below the bottom tab bar and rewarded ads
/// (spec on Notion, 5.5).
///
/// [AdMobAdService] (admob_ad_service.dart) runs on Android and iOS;
/// [StubAdService] stands in on the web build and in tests.
abstract class AdService {
  /// Shows a rewarded ad. Completes with true only if it was watched to
  /// the end; false if no ad could load or it was closed early.
  Future<bool> showRewarded(BuildContext context);

  /// The adaptive banner shown under the bottom tab bar.
  Widget banner(BuildContext context);

  /// Whether 設定 must offer a way to change the ad consent (EU/UK).
  Future<bool> privacyOptionsRequired();

  /// Opens the ad consent choices again.
  Future<void> showPrivacyOptions();
}

/// Placeholder ads for the web build and tests: a grey bar for the banner and a dialog standing in
/// for a rewarded video. No SDK, no network.
class StubAdService implements AdService {
  StubAdService({this.autoComplete = false, this.available = true});

  /// Skip the dialog and report every ad as watched (for tests).
  final bool autoComplete;

  /// When false, every rewarded ad fails to load.
  bool available;

  @override
  Future<bool> showRewarded(BuildContext context) async {
    if (!available) return false;
    if (autoComplete) return true;
    final watched = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text(tr('広告（仮）', 'Ad (placeholder)')),
        content: Text(
          tr(
            'ここにリワード広告が流れます。\n最後まで見ると報酬を受け取れます。',
            'A rewarded ad plays here.\\nWatch to the end to get the reward.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('閉じる', 'Close')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr('最後まで見た', 'Watched to the end')),
          ),
        ],
      ),
    );
    return watched ?? false;
  }

  @override
  Future<bool> privacyOptionsRequired() async => false;

  @override
  Future<void> showPrivacyOptions() async {}

  @override
  Widget banner(BuildContext context) => Container(
    key: const Key('adBanner'),
    height: 50,
    color: context.pal.track,
    alignment: Alignment.center,
    child: Text(
      tr('広告バー（仮）', 'Ad banner (placeholder)'),
      style: TextStyle(fontSize: Fs.caption, color: context.pal.muted),
    ),
  );
}
