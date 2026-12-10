import 'package:flutter/material.dart';

import '../ui/widgets.dart';

/// Shows ads: the banner below the bottom tab bar and rewarded ads
/// (spec on Notion, 5.5).
///
/// TODO(owner): replace [StubAdService] with an AdMob implementation using
/// the `google_mobile_ads` plugin once the AdMob account exists:
///   - app IDs in android/app/src/main/AndroidManifest.xml
///     (com.google.android.gms.ads.APPLICATION_ID) and ios/Runner/Info.plist
///     (GADApplicationIdentifier)
///   - banner and rewarded ad unit IDs (use Google's test unit IDs while
///     developing)
///   - iOS ATT prompt, UMP consent for the EU/UK, app-ads.txt, store
///     privacy declarations.
abstract class AdService {
  /// Shows a rewarded ad. Completes with true only if it was watched to
  /// the end; false if no ad could load or it was closed early.
  Future<bool> showRewarded(BuildContext context);

  /// The adaptive banner shown under the bottom tab bar.
  Widget banner(BuildContext context);
}

/// Placeholder ads: a grey bar for the banner and a dialog standing in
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
    color: track,
    alignment: Alignment.center,
    child: const Text('広告バー（仮）', style: TextStyle(fontSize: 11, color: muted)),
  );
}
