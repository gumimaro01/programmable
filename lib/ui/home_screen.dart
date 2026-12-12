import 'package:flutter/material.dart';

import '../battle/balance.dart';
import '../game/catalog.dart';
import '../game/game_state.dart';
import 'ad_reward.dart';
import 'battle_screen.dart';
import 'cyber_space.dart';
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

    final runFiles = game.runFiles;
    final startFloor = game.startFloor;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScreenHeader(
          title: 'PROGRAMMABLE',
          gold: game.gold,
          chips: game.chips,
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
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            children: [
              DiveGate(
                floor: startFloor,
                best: game.bestFloor,
                height: MediaQuery.sizeOf(context).height < 700
                    ? 100
                    : (MediaQuery.sizeOf(context).height * .33).clamp(
                        130.0,
                        330.0,
                      ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: MediaQuery.sizeOf(context).height < 700 ? 5 : 13,
                ),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: p.br,
                  border: Border.all(color: p.line),
                ),
                child: Row(
                  children: [
                    Icon(Icons.terminal, color: p.accent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '実行プログラム',
                            style: TextStyle(color: p.muted, fontSize: 11),
                          ),
                          Text(
                            game.selectedProgram?.name ?? '未セット',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 17,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (game.selectedProgram != null)
                      Text(
                        '${gb(game.ramUsedGb())}GB',
                        style: TextStyle(
                          color: p.accent,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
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
                    '実行できるファイルがありません。カスタマイズでプログラムをセットしてください',
                    style: TextStyle(fontSize: Fs.caption, color: p.danger),
                  ),
                ),
              _StartFloorPicker(game: game),
              const SizedBox(height: 8),
              FilledButton.icon(
                icon: const Icon(Icons.keyboard_double_arrow_down),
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
                label: Text('ダイブ開始（${startFloor}Fから）'),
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
