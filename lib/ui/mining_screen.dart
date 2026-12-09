import 'package:flutter/material.dart';

import '../battle/blocks.dart';
import '../game/catalog.dart';
import '../game/game_state.dart';
import 'widgets.dart';

/// 06 データマイニング (gacha): spend gold or energy for random code blocks.
/// Two gachas: ノーマル and レア (docs/game_spec.md 5.3).
class MiningScreen extends StatefulWidget {
  const MiningScreen({super.key});

  @override
  State<MiningScreen> createState() => _MiningScreenState();
}

/// Label of a gacha button, e.g. "10連 18,000G" or "1回 エネルギー1".
String miningButtonLabel(GachaKind kind, int count, GachaCurrency currency) {
  final times = count >= 10 ? '10連' : '1回';
  final price = kind.price(count, currency);
  return switch (currency) {
    GachaCurrency.gold => '$times ${withCommas(price)}G',
    GachaCurrency.energy => '$times エネルギー$price',
  };
}

class _MiningScreenState extends State<MiningScreen> {
  final _log = <String>['> ready_'];
  GachaKind _kind = GachaKind.normal;

  void _mine(GameState game, int count, GachaCurrency currency) {
    final error = game.mineError(count, kind: _kind, currency: currency);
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
  }

  Widget _kindTab(GameState game, GachaKind kind) {
    final selected = kind == _kind;
    final locked = !game.isGachaUnlocked(kind);
    final label = '${kind.label}ガチャ${locked ? '（未解放）' : ''}';
    void select() => setState(() => _kind = kind);
    return Expanded(
      child: selected
          ? FilledButton(
              style: primaryButton(),
              onPressed: select,
              child: Text(label),
            )
          : OutlinedButton(
              style: secondaryButton(),
              onPressed: select,
              child: Text(label),
            ),
    );
  }

  Widget _pullButton(GameState game, int count, GachaCurrency currency) {
    final label = Text(
      miningButtonLabel(_kind, count, currency),
      style: const TextStyle(fontSize: 14),
    );
    final enabled = game.isGachaUnlocked(_kind);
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
    final game = GameScope.of(context);
    final rates = _kind.effectiveRates;
    final locked = !game.isGachaUnlocked(_kind);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScreenHeader(
          title: 'データマイニング',
          trailing: '${goldText(game.gold)}  ${energyText(game.energy)}',
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  _kindTab(game, GachaKind.normal),
                  const SizedBox(width: 8),
                  _kindTab(game, GachaKind.rare),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                constraints: const BoxConstraints(minHeight: 140),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: ink,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final line in _log)
                      Text(
                        line,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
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
                  style: const TextStyle(fontSize: 12, color: Colors.red),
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
                            style: const TextStyle(fontSize: 12),
                          ),
                          const Spacer(),
                          Text(
                            '${(e.value * 100).toStringAsFixed(1)}%',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    const SizedBox(height: 4),
                    Text(
                      '10連は${_kind.tenGuarantee.label}以上が1枚以上確定',
                      style: const TextStyle(fontSize: 12, color: muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                '重複したコードブロックは別ファイルで同時に使えます',
                style: TextStyle(fontSize: 11, color: muted),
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
              const SizedBox(height: 8),
              Row(
                children: [
                  _pullButton(game, 1, GachaCurrency.energy),
                  const SizedBox(width: 8),
                  _pullButton(game, 10, GachaCurrency.energy),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
