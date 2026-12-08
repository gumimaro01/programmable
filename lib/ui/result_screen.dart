import 'package:flutter/material.dart';

import '../battle/battle_engine.dart';
import '../battle/hardware.dart';
import '../battle/program.dart';
import 'battle_screen.dart';
import 'widgets.dart';

/// 08 リザルト screen. Debug runs show no reward.
class ResultScreen extends StatelessWidget {
  const ResultScreen({
    super.key,
    required this.floorReached,
    required this.state,
    required this.hardware,
    required this.files,
    this.startFloor = 1,
    this.goldEarned,
    this.energyEarned,
    this.onRunEnd,
    this.onFloorsCleared,
  });

  final int floorReached;
  final BattleState state;
  final Hardware hardware;
  final List<ProgramFile> files;

  /// Floor the run started on; もう一度 starts there again.
  final int startFloor;
  final int? goldEarned;

  /// Energy from first big boss clears; shown only when above zero.
  final int? energyEarned;
  final int Function(int floorReached)? onRunEnd;
  final int Function(int floorsCleared)? onFloorsCleared;

  @override
  Widget build(BuildContext context) {
    final reason = switch (state) {
      BattleState.timeOver => 'タイムオーバー',
      BattleState.retreated => '帰還',
      BattleState.cleared => '全階層踏破',
      BattleState.running => '',
    };
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 40),
              const Center(
                child: Text(
                  'RUN COMPLETE',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
              Center(
                child: Text(
                  reason,
                  style: const TextStyle(fontSize: 13, color: muted),
                ),
              ),
              Center(
                child: Text(
                  '${floorReached}F',
                  style: const TextStyle(
                    fontSize: 72,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const Center(
                child: Text(
                  '到達階層',
                  style: TextStyle(fontSize: 13, color: muted),
                ),
              ),
              if (goldEarned != null) ...[
                const SizedBox(height: 24),
                Panel(
                  child: Row(
                    children: [
                      const Text(
                        '獲得ゴールド',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const Spacer(),
                      Text('+${goldText(goldEarned!)}'),
                    ],
                  ),
                ),
              ],
              if ((energyEarned ?? 0) > 0) ...[
                const SizedBox(height: 8),
                Panel(
                  child: Row(
                    children: [
                      const Text(
                        '大ボス初回撃破',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const Spacer(),
                      Text('+${energyText(energyEarned!)}'),
                    ],
                  ),
                ),
              ],
              const Spacer(),
              FilledButton(
                style: primaryButton(),
                onPressed: () => Navigator.of(context).pushReplacement(
                  MaterialPageRoute(
                    builder: (_) => BattleScreen(
                      hardware: hardware,
                      files: files,
                      startFloor: startFloor,
                      onRunEnd: onRunEnd,
                      onFloorsCleared: onFloorsCleared,
                    ),
                  ),
                ),
                child: const Text('もう一度'),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                style: secondaryButton(),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(onRunEnd != null ? 'ホームへ' : 'ファイル選択に戻る'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
