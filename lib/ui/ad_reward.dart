import 'package:flutter/material.dart';

import '../audio/sound.dart';
import '../game/game_state.dart';
import '../services/services.dart';

/// Gets the go-ahead for an ad reward: free with ad removal, otherwise a
/// rewarded ad watched to the end. On failure shows 今は広告がありません and
/// returns false; no limit is used up.
Future<bool> earnAdReward(BuildContext context, GameState game) async {
  if (game.adsRemoved) return true;
  final ads = ServicesScope.of(context).ads;
  final watched = await ads.showRewarded(context);
  if (!watched && context.mounted) {
    Sound.fx(Sfx.error);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('今は広告がありません。時間をおいてお試しください')));
  }
  return watched;
}

/// Label prefix for an ad reward button: 広告を見て, or nothing with ad
/// removal.
String adPrefix(GameState game) => game.adsRemoved ? '' : '広告を見て';
