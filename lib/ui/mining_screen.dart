import 'package:flutter/material.dart';

import '../battle/blocks.dart';
import '../game/catalog.dart';
import '../game/game_state.dart';
import 'widgets.dart';

/// 06 データマイニング (gacha): spend gold for random code blocks.
class MiningScreen extends StatefulWidget {
  const MiningScreen({super.key});

  @override
  State<MiningScreen> createState() => _MiningScreenState();
}

class _MiningScreenState extends State<MiningScreen> {
  final _log = <String>['> ready_'];

  void _mine(GameState game, int count) {
    final got = game.mine(count);
    setState(() {
      if (got == null) {
        _log
          ..clear()
          ..add('> error: ゴールドが足りません');
        return;
      }
      _log
        ..clear()
        ..add('> mining block data...')
        ..add('> [##########] 100%');
      for (final BlockType t in got) {
        _log.add('> 取得: [${rarityOf(t).label}] ${t.label}');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final game = GameScope.of(context);
    final rates = GameState.effectiveRates;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScreenHeader(title: 'データマイニング', trailing: goldText(game.gold)),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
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
              const SizedBox(height: 16),
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      '排出率',
                      style: TextStyle(fontWeight: FontWeight.bold),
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
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: secondaryButton(),
                  onPressed: () => _mine(game, 1),
                  child: Text('1回 ${gachaSinglePrice}G'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  style: primaryButton(),
                  onPressed: () => _mine(game, 10),
                  child: Text('10回 ${gachaTenPrice}G'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
