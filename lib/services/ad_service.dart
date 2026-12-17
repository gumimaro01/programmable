import 'package:flutter/material.dart';

import '../ui/widgets.dart';

/// True in test builds (the default, test ad units), false in production
/// builds (`--dart-define=ADMOB_PRODUCTION=true`). Gates the developer
/// tools: the 設定 switch that turns ad removal off and on, and the 設定
/// gold adjuster for debugging. Players never see them.
const bool adDevTools = !bool.fromEnvironment('ADMOB_PRODUCTION');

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
        title: const Text('広告（仮）'),
        content: const Text('ここにリワード広告が流れます。\n最後まで見ると報酬を受け取れます。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('閉じる'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('最後まで見た'),
          ),
        ],
      ),
    );
    return watched ?? false;
  }

  @override
  Widget banner(BuildContext context) => Container(
    key: const Key('adBanner'),
    height: 50,
    color: context.pal.track,
    alignment: Alignment.center,
    child: Text(
      '広告バー（仮）',
      style: TextStyle(fontSize: Fs.caption, color: context.pal.muted),
    ),
  );
}
