import 'package:flutter/material.dart';

import '../audio/sound.dart';
import '../battle/blocks.dart';
import '../game/catalog.dart';
import '../game/game_state.dart';
import 'ad_reward.dart';
import 'guide.dart';
import 'hacking_screen.dart';
import 'widgets.dart';
import 'shop_art.dart';
import '../l10n/l10n.dart';

/// 06 データマイニング (gacha), opened from the shop. The normal gacha takes
/// gold or an ad; the rare gacha takes gold or chips (spec on Notion, 5.3).
class MiningScreen extends StatefulWidget {
  const MiningScreen({super.key, this.kind = GachaKind.normal});

  final GachaKind kind;

  @override
  State<MiningScreen> createState() => _MiningScreenState();
}

/// Label of a gacha button, e.g. "10連 18,000G", "1回 メタル1" or
/// "広告で1回（あと3回）".
String miningButtonLabel(
  GachaKind kind,
  int count,
  GachaCurrency currency, {
  GameState? game,
}) {
  final times = count >= 10 ? tr('10連', '10-pull') : tr('1回', '1 pull');
  final price = kind.price(count, currency);
  return switch (currency) {
    GachaCurrency.gold => '$times ${withCommas(price)}G',
    GachaCurrency.chip => tr('$times メタル$price', '$times  Metal $price'),
    GachaCurrency.ad => () {
      final left = game?.adPullsLeft(count);
      final via = game?.adsRemoved ?? false
          ? tr('無料で', 'Free ')
          : tr('広告で', 'Ad ');
      final per = count >= 10 ? tr('今週', 'this week') : tr('今日', 'today');
      return '$via$times${left == null ? '' : tr('（$perあと$left回）', '($left left $per)')}';
    }(),
  };
}

class _MiningScreenState extends State<MiningScreen> with MusicZone {
  @override
  Bgm get music => Bgm.deepScan;

  final _log = <String>[];
  ShopArt get art => switch (_kind) {
    GachaKind.normal => ShopArt.normal,
    GachaKind.rare => ShopArt.rare,
    GachaKind.ultimate => ShopArt.ultimate,
  };
  bool _busy = false;

  GachaKind get _kind => widget.kind;

  Future<void> _mine(GameState game, int count, GachaCurrency currency) async {
    var error = game.mineError(count, kind: _kind, currency: currency);
    if (error == null && currency == GachaCurrency.ad) {
      setState(() => _busy = true);
      final ok = await earnAdReward(context, game);
      if (!mounted) return;
      setState(() => _busy = false);
      if (!ok) return;
      error = game.mineError(count, kind: _kind, currency: currency);
    }
    final known = BlockType.values.where(game.discovered).toSet();
    final got = error == null
        ? game.mine(count, kind: _kind, currency: currency)
        : null;
    final fresh = {...?got}.difference(known);
    Sound.fx(got == null ? Sfx.error : Sfx.gachaStart);
    setState(() {
      if (got == null) {
        _log
          ..clear()
          ..add('> error: ${error ?? tr('回せません', 'Cannot pull')}');
        return;
      }
      _log.clear();
      for (final (i, t) in got.indexed) {
        final tag = fresh.contains(t) && got.indexOf(t) == i ? ' new' : '';
        _log.add(
          tr(
            '取得: [${rarityOf(t).label}] ${t.label}$tag',
            'Got: [${rarityOf(t).label}] ${t.label}$tag',
          ),
        );
      }
    });
    if (got != null) {
      PracticeScope.reportPull(context, got);
      PracticeScope.done(context, 'pull-${currency.name}-$count');
    }
    // The hacking animation, then back here with the log above.
    if (got != null && got.isNotEmpty && mounted) {
      setState(() => _busy = true);
      await showHacking(context, got, fresh: fresh);
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _pullButton(GameState game, int count, GachaCurrency currency) {
    final label = currency != GachaCurrency.ad
        ? PriceLabel(
            _kind.price(count, currency),
            prefix: count >= 10 ? tr('10連', '10-pull') : tr('1回', '1 pull'),
            metal: currency == GachaCurrency.chip,
          )
        : Text(
            miningButtonLabel(_kind, count, currency, game: game),
            style: const TextStyle(fontSize: Fs.body),
          );
    final enabled =
        !_busy &&
        game.isGachaUnlocked(_kind) &&
        (currency != GachaCurrency.ad || game.adPullsLeft(count) > 0);
    void pull() => _mine(game, count, currency);
    final ten = count >= 10;
    final tint = art.tint;
    return Expanded(
      child: FilledButton(
        key: Key('pull-${currency.name}-$count'),
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          minimumSize: const Size(0, 49),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: enabled ? tint : Colors.transparent),
          ),
          backgroundColor: ten ? tint : const Color(0xff10192c),
          foregroundColor: ten ? const Color(0xff11182b) : tint,
        ),
        onPressed: enabled ? pull : null,
        child: FittedBox(fit: BoxFit.scaleDown, child: label),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final game = GameScope.of(context);
    final rates = _kind.effectiveRates;
    final locked = !game.isGachaUnlocked(_kind);
    final second = _kind.currencies.firstWhere(
      (c) => c != GachaCurrency.gold,
      orElse: () => GachaCurrency.gold,
    );
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ScreenHeader(
              leading: IconButton(
                key: const Key('mining-back'),
                tooltip: tr('戻る', 'Back'),
                icon: const Icon(Icons.arrow_back),
                onPressed: () {
                  PracticeScope.done(context, 'mining-back');
                  Navigator.of(context).pop();
                },
              ),
              title: tr('${_kind.label}ガチャ', '${_kind.label} Gacha'),
              gold: game.gold,
              chips: game.chips,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _Showcase(art: art, kind: _kind),
                  if (_log.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: p.consoleBg,
                        borderRadius: p.br,
                        border: p.dark ? Border.all(color: p.line) : null,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final line in _log)
                            Text(
                              line,
                              style: TextStyle(
                                color: p.consoleFg,
                                fontSize: Fs.body,
                                height: 1.5,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  if (locked) ...[
                    const SizedBox(height: 12),
                    Text(
                      game.gachaLockedText(_kind),
                      style: TextStyle(fontSize: Fs.body, color: p.danger),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          tr(
                            '${_kind.label}ガチャの排出率',
                            '${_kind.label} Gacha rates',
                          ),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        for (final e in rates.entries)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 42,
                                  child: Text(
                                    e.key.label,
                                    style: TextStyle(
                                      color: Color.lerp(
                                        p.ink,
                                        p.rarity(e.key),
                                        p.dark ? 0.88 : .48,
                                      ),
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: LinearProgressIndicator(
                                    value: e.value,
                                    backgroundColor: p.line,
                                    color: p.rarity(e.key),
                                    minHeight: 6,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                                SizedBox(
                                  width: 62,
                                  child: Text(
                                    '${(e.value * 100).toStringAsFixed(1)}%',
                                    textAlign: TextAlign.end,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _kind.allowsAd
                        ? tr(
                            '広告で回せるのは1回が1日$adSinglePullsPerDay回、'
                                '10連が週$adTenPullsPerWeek回まで（日本時間0時、週は月曜0時に回復）',
                            'With ads: up to $adSinglePullsPerDay single pulls a day and '
                                '$adTenPullsPerWeek 10-pulls a week (resets at 0:00 JST, weekly on Monday)',
                          )
                        : _kind == GachaKind.ultimate
                        ? tr(
                            '裏の後に加わった50種類のチップが出るのは、このガチャと合成、裏でのドロップだけです。'
                                'URは出ません（ZRの欠片5個で合成）',
                            'The 50 chips added after Reverse only come from this gacha, synthesis and Reverse drops. '
                                'UR is not in it (synthesize it from 5 ZR fragments)',
                          )
                        : tr(
                            'メタルはボスを倒すとまれ（約${(bossMetalDropChance * 100).round()}%）に落とします',
                            'Bosses rarely drop metal (about ${(bossMetalDropChance * 100).round()}%)',
                          ),
                    style: TextStyle(fontSize: Fs.caption, color: p.muted),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Column(
                children: [
                  Row(
                    children: [
                      _pullButton(game, 1, GachaCurrency.gold),
                      const SizedBox(width: 8),
                      _pullButton(game, 10, GachaCurrency.gold),
                    ],
                  ),
                  if (second != GachaCurrency.gold) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _pullButton(game, 1, second),
                        const SizedBox(width: 8),
                        _pullButton(game, 10, second),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Showcase extends StatelessWidget {
  const _Showcase({required this.art, required this.kind});
  final ShopArt art;
  final GachaKind kind;
  @override
  Widget build(BuildContext context) {
    final tint = art.tint;
    final size = (MediaQuery.sizeOf(context).height * .25).clamp(128.0, 228.0);
    return Container(
      height: size + 82,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: tint.withValues(alpha: .65)),
        gradient: RadialGradient(
          radius: .74,
          colors: [
            tint,
            Color.lerp(const Color(0xff10172d), tint, .28)!,
            const Color(0xff090f20),
          ],
          stops: const [0, .53, 1],
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          for (final d in [size * 1.07, size * 1.31, size * 1.62])
            OverflowBox(
              maxWidth: d,
              maxHeight: d,
              minWidth: d,
              minHeight: d,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: tint.withValues(alpha: .22)),
                ),
              ),
            ),
          for (var i = 0; i < 22; i++)
            Align(
              alignment: Alignment(
                ((i * 37) % 21 - 10) * .095,
                ((i * 13) % 19 - 9) * .088,
              ),
              child: Icon(
                i % 4 == 0 ? Icons.auto_awesome : Icons.diamond,
                size: i % 4 == 0 ? 16 : 4,
                color: tint.withValues(alpha: .76),
              ),
            ),
          Positioned(
            top: 12,
            child: Text(
              '${kind.name.toUpperCase()}  /  CHIP DRAW',
              style: TextStyle(
                color: tint,
                fontSize: 12,
                letterSpacing: 3,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Positioned(
            bottom: 38,
            child: Container(
              width: size * .95,
              height: 22,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(80),
                border: Border.all(color: tint, width: 2),
                boxShadow: [
                  BoxShadow(color: tint.withValues(alpha: .68), blurRadius: 15),
                ],
              ),
            ),
          ),
          Positioned(bottom: 43, child: ShopPicture(art, size)),
          Positioned(
            bottom: 9,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              decoration: BoxDecoration(
                color: tint,
                borderRadius: BorderRadius.circular(30),
              ),
              child: Text(
                tr(
                  '10連は${kind.tenGuarantee.label}以上が1枚以上確定',
                  '10-pulls guarantee at least one ${kind.tenGuarantee.label} or better',
                ),
                style: const TextStyle(
                  color: Color(0xff101629),
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
