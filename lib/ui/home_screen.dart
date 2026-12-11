import 'package:flutter/material.dart';

import '../battle/balance.dart';
import '../game/catalog.dart';
import '../game/game_state.dart';
import 'ad_reward.dart';
import 'battle_screen.dart';
import 'settings_screen.dart';
import 'setup_screen.dart';
import 'widgets.dart';

/// 01 ホーム: best floor, current build and the dive button.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final game = GameScope.of(context);
    final hw = game.hardware;
    final runFiles = game.runFiles;
    final startFloor = game.startFloor;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScreenHeader(
          title: 'PROGRAMMABLE',
          trailing: '${goldText(game.gold)}  ${chipText(game.chips)}',
          action: IconButton(
            tooltip: '設定',
            icon: const Icon(Icons.settings_outlined),
            visualDensity: VisualDensity.compact,
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Center(
                child: Text(
                  'PROGRAMMABLE',
                  style: TextStyle(
                    fontSize: Fs.heading,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Center(
                child: Text(
                  '最高到達 ${game.bestFloor}F / ${maxFloor}F',
                  style: TextStyle(fontSize: Fs.body, color: p.muted),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                key: const Key('dailyBonus'),
                style: secondaryButton(),
                onPressed: game.dailyBonusAvailable
                    ? () async {
                        if (await earnAdReward(context, game)) {
                          game.claimDailyBonus();
                        }
                      }
                    : null,
                child: Text(
                  game.dailyBonusAvailable
                      ? '${adPrefix(game)}デイリーボーナス ${withCommas(dailyBonusGold)}G'
                      : 'デイリーボーナス受け取り済み（0時に回復）',
                  style: const TextStyle(fontSize: Fs.body),
                ),
              ),
              const SizedBox(height: 16),
              Meter(
                label: '踏破率',
                valueText:
                    '${(game.bestFloor / maxFloor * 100).toStringAsFixed(1)}%',
                value: game.bestFloor / maxFloor,
              ),
              const SizedBox(height: 16),
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'カスタマイズ構成',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Meter(
                      label: '消費電力',
                      valueText: '${game.powerUsed}W / ${game.powerLimit}W',
                      value: game.powerUsed / game.powerLimit,
                    ),
                    const SizedBox(height: 8),
                    _row('CPU', '${hw.cpuSpeed.toStringAsFixed(1)}x'),
                    _row('RAM', hw.ramGb.map((g) => '${gb(g)}GB').join(' + ')),
                    _row('SSD容量', '${hw.ssdBlocks}ブロック'),
                    _row('GPU', '未搭載'),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      '実行するファイル',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    for (var i = 0; i < game.ramAssignment.length; i++)
                      _row(
                        'RAM ${i + 1}',
                        game.ramAssignment[i]?.name ?? '（空き）',
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: TextButton(
                  onPressed: () => _confirmReset(context, game),
                  child: Text(
                    'セーブデータを消去（テスト用）',
                    style: TextStyle(fontSize: Fs.caption, color: p.muted),
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (runFiles.isEmpty)
                Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    '実行できるファイルがありません。カスタマイズでRAMにファイルを割り当ててください',
                    style: TextStyle(fontSize: Fs.caption, color: p.danger),
                  ),
                ),
              _StartFloorPicker(game: game),
              const SizedBox(height: 8),
              FilledButton(
                style: primaryButton(),
                onPressed: runFiles.isEmpty
                    ? null
                    : () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => BattleScreen(
                            hardware: game.runHardware,
                            files: runFiles,
                            startFloor: startFloor,
                            onRunEnd: game.recordRun,
                          ),
                        ),
                      ),
                child: Text('ダイブ開始（${startFloor}Fから）'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                style: secondaryButton(),
                onPressed: () => Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const SetupScreen())),
                child: const Text('デバッグ実行'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static Future<void> _confirmReset(
    BuildContext context,
    GameState game,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('セーブデータを消去'),
        content: const Text('所持品・ゴールド・到達階・ファイルがすべて初期状態に戻ります。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('キャンセル'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('消去する'),
          ),
        ],
      ),
    );
    if (ok == true) game.reset();
  }

  static Widget _row(String label, String value) => Builder(
    builder: (context) {
      final p = context.pal;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Text(label, style: const TextStyle(fontSize: Fs.body)),
            const Spacer(),
            Text(
              value,
              style: TextStyle(fontSize: Fs.body, color: p.muted),
            ),
          ],
        ),
      );
    },
  );
}

/// Row of start floors: 1F, then every 10F the player has gone past.
class _StartFloorPicker extends StatelessWidget {
  const _StartFloorPicker({required this.game});

  final GameState game;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final options = game.startFloorOptions;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          options.length > 1
              ? 'スタート階層'
              : 'スタート階層（${startFloorStep}Fを越えると${startFloorStep}F単位で選べます）',
          style: TextStyle(fontSize: Fs.caption, color: p.muted),
        ),
        const SizedBox(height: 4),
        SingleChildScrollView(
          key: const Key('startFloorPicker'),
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final f in options)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(
                      '${f}F',
                      style: TextStyle(
                        color: f == game.startFloor
                            ? context.pal.onAccent
                            : context.pal.ink,
                      ),
                    ),
                    selected: f == game.startFloor,
                    onSelected: (_) => game.setStartFloor(f),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
