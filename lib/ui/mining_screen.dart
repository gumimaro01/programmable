import 'package:flutter/material.dart';

import '../battle/blocks.dart';
import '../game/catalog.dart';
import '../game/game_state.dart';
import 'ad_reward.dart';
import 'hacking_screen.dart';
import 'widgets.dart';

/// 06 データマイニング (gacha), opened from the shop. The normal gacha takes
/// gold or an ad; the rare gacha takes gold or chips (spec on Notion, 5.3).
class MiningScreen extends StatefulWidget {
  const MiningScreen({super.key, this.kind = GachaKind.normal});

  final GachaKind kind;

  @override
  State<MiningScreen> createState() => _MiningScreenState();
}

/// Label of a gacha button, e.g. "10連 18,000G", "1回 チップ1" or
/// "広告で1回（あと3回）".
String miningButtonLabel(
  GachaKind kind,
  int count,
  GachaCurrency currency, {
  GameState? game,
}) {
  final times = count >= 10 ? '10連' : '1回';
  final price = kind.price(count, currency);
  return switch (currency) {
    GachaCurrency.gold => '$times ${withCommas(price)}G',
    GachaCurrency.chip => '$times チップ$price',
    GachaCurrency.ad => () {
      final left = game?.adPullsLeft(count);
      final via = game?.adsRemoved ?? false ? '無料で' : '広告で';
      final per = count >= 10 ? '今週' : '今日';
      return '$via$times${left == null ? '' : '（$perあと$left回）'}';
    }(),
  };
}

class _MiningScreenState extends State<MiningScreen> {
  final _log = <String>['> ready_'];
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
    final got = error == null
        ? game.mine(count, kind: _kind, currency: currency)
        : null;
    setState(() {
      if (got == null) {
        _log
          ..clear()
          ..add('> error: ${error ?? '回せません'}');
        return;
      }
      _log
        ..clear()
        ..add('> mining ${_kind.name} block data...')
        ..add('> [##########] 100%');
      for (final BlockType t in got) {
        _log.add('> 取得: [${rarityOf(t).label}] ${t.label}');
      }
    });
    // The hacking animation, then back here with the log above.
    if (got != null && got.isNotEmpty && mounted) {
      setState(() => _busy = true);
      await showHacking(context, got);
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _pullButton(GameState game, int count, GachaCurrency currency) {
    final label = Text(
      miningButtonLabel(_kind, count, currency, game: game),
      style: const TextStyle(fontSize: Fs.body),
    );
    final enabled =
        !_busy &&
        game.isGachaUnlocked(_kind) &&
        (currency != GachaCurrency.ad || game.adPullsLeft(count) > 0);
    void pull() => _mine(game, count, currency);
    return Expanded(
      child: count >= 10
          ? FilledButton(
              style: primaryButton(),
              onPressed: enabled ? pull : null,
              child: label,
            )
          : OutlinedButton(
              style: secondaryButton(),
              onPressed: enabled ? pull : null,
              child: label,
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
                tooltip: '戻る',
                icon: const Icon(Icons.arrow_back),
                onPressed: () => Navigator.of(context).pop(),
              ),
              title: '${_kind.label}ガチャ',
              trailing: '${goldText(game.gold)}  ${chipText(game.chips)}',
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Container(
                    constraints: const BoxConstraints(minHeight: 140),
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
                  if (locked) ...[
                    const SizedBox(height: 12),
                    Text(
                      '${_kind.label}ガチャは${_kind.unlockFloor}F到達で解放されます'
                      '（最高到達 ${game.bestFloor}F）',
                      style: TextStyle(fontSize: Fs.body, color: p.danger),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '${_kind.label}ガチャの排出率',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        for (final e in rates.entries)
                          Row(
                            children: [
                              Text(
                                e.key.label,
                                style: const TextStyle(fontSize: Fs.body),
                              ),
                              const Spacer(),
                              Text(
                                '${(e.value * 100).toStringAsFixed(1)}%',
                                style: const TextStyle(fontSize: Fs.body),
                              ),
                            ],
                          ),
                        const SizedBox(height: 4),
                        Text(
                          '10連は${_kind.tenGuarantee.label}以上が1枚以上確定',
                          style: TextStyle(fontSize: Fs.body, color: p.muted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _kind.allowsAd
                        ? '広告で回せるのは1回が1日$adSinglePullsPerDay回、'
                              '10連が週$adTenPullsPerWeek回まで（日本時間0時、週は月曜0時に回復）'
                        : 'チップは100Fごとの大ボスを初めて倒すと$bossFirstClearChips個もらえます',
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
