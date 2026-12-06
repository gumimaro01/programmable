import 'package:flutter/material.dart';

import '../game/catalog.dart';
import '../game/game_state.dart';
import 'parts_shop_screen.dart';
import 'widgets.dart';

/// 05 カスタマイズ (minimal): spec summary, which file each RAM runs,
/// and the way into the parts shop.
class CustomizeScreen extends StatelessWidget {
  const CustomizeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final game = GameScope.of(context);
    final hw = game.hardware;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScreenHeader(title: 'カスタマイズ', trailing: goldText(game.gold)),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Meter(
                      label: 'SPEC 構成コスト',
                      valueText: '${game.hardCost} / ${game.hardCostLimit}',
                      value: game.hardCost / game.hardCostLimit,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _spec('CPU', '${hw.cpuSpeed.toStringAsFixed(1)}x'),
                        _spec(
                          'RAM',
                          '${gb(hw.ramGb.fold(0.0, (a, b) => a + b))}GB',
                        ),
                        _spec('SSD', '${hw.ssdSlots}個'),
                        _spec('GPU', '—'),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'RAMで実行するファイル',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              for (var i = 0; i < hw.ramCount; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 96,
                        child: Text(
                          'RAM${i + 1} ${gb(hw.ramGb[i])}GB',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      Expanded(
                        child: DropdownButton<SavedFile?>(
                          isExpanded: true,
                          value: game.ramAssignment[i],
                          items: [
                            const DropdownMenuItem(
                              value: null,
                              child: Text('（空き）'),
                            ),
                            for (final f in game.files)
                              DropdownMenuItem(value: f, child: Text(f.name)),
                          ],
                          onChanged: (f) {
                            final err = game.assignRam(i, f);
                            if (err != null) {
                              ScaffoldMessenger.of(context)
                                ..hideCurrentSnackBar()
                                ..showSnackBar(SnackBar(content: Text(err)));
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              OutlinedButton(
                style: secondaryButton(),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const PartsShopScreen()),
                ),
                child: const Text('パーツショップへ'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static Widget _spec(String label, String value) => Column(
    children: [
      Text(label, style: const TextStyle(fontSize: 10, color: muted)),
      Text(
        value,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
      ),
    ],
  );
}
