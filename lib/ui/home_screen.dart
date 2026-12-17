import 'package:flutter/material.dart';

import '../audio/sound.dart';

import '../battle/balance.dart';
import '../game/catalog.dart';
import '../game/game_state.dart';
import 'ad_reward.dart';
import 'battle_screen.dart';

import 'cyber_space.dart';
import 'settings_screen.dart';
import 'guide.dart';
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
          help: const [
            Tip(
              'home-program',
              '実行プログラム',
              'ここでファイルを切り替えます。未セットならカスタマイズで装着しましょう。',
            ),
            Tip('startFloorPicker', '開始階層', '10階を越えると、通過した10階ごとの地点から再開できます。'),
            Tip('dive', 'ダイブ開始', 'セットした順にチップが自動実行されます。制限時間内に敵を倒しましょう。'),
            Tip('dailyBonus', 'デイリーボーナス', '1日1回、ゴールドを受け取れます。'),
          ],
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
          child: LayoutBuilder(
            builder: (context, box) {
              final compact = box.maxHeight < 510;
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, area) => DiveGate(
                          floor: startFloor,
                          best: game.bestFloor,
                          height: area.maxHeight,
                        ),
                      ),
                    ),
                    SizedBox(height: compact ? 4 : 10),
                    InkWell(
                      key: const Key('home-program'),
                      onTap: () => _pick(context, game),
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: compact ? 4 : 11,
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
                                    style: TextStyle(
                                      color: p.muted,
                                      fontSize: 11,
                                    ),
                                  ),
                                  Text(
                                    runFiles.isEmpty
                                        ? '未セット'
                                        : game.selectedProgram!.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: runFiles.isEmpty
                                          ? Colors.redAccent
                                          : null,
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
                            const SizedBox(width: 8),
                            Icon(Icons.unfold_more, color: p.accent),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(height: compact ? 3 : 8),
                    OutlinedButton(
                      key: const Key('dailyBonus'),
                      style: secondaryButton(),
                      onPressed: game.dailyBonusAvailable
                          ? () async {
                              if (await earnAdReward(context, game)) {
                                if (game.claimDailyBonus()) {
                                  Sound.fx(Sfx.reward);
                                }
                              }
                            }
                          : null,
                      child: game.dailyBonusAvailable
                          ? FittedBox(
                              fit: BoxFit.scaleDown,
                              child: PriceLabel(
                                dailyBonusGold,
                                prefix: '${adPrefix(game)}デイリーボーナス',
                                reward: true,
                              ),
                            )
                          : const Text(
                              'デイリーボーナス受け取り済み（0時に回復）',
                              style: TextStyle(fontSize: Fs.body),
                            ),
                    ),
                    SizedBox(height: compact ? 3 : 8),
                    _StartFloorPicker(game: game),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      key: const Key("dive"),
                      icon: const Icon(Icons.keyboard_double_arrow_down),
                      style: primaryButton(),
                      onPressed: runFiles.isEmpty
                          ? null
                          : () {
                              PracticeScope.done(context, 'dive');
                              Sound.fx(Sfx.dive);
                              Navigator.of(context).push(
                                diveRoute(
                                  context,
                                  floor: startFloor,
                                  builder: (_) => BattleScreen(
                                    hardware: game.runHardware,
                                    files: runFiles,
                                    startFloor: startFloor,
                                    onRunEnd: game.recordRun,
                                  ),
                                ),
                              );
                            },
                      label: Text('ダイブ開始（${floorLabel(startFloor)}から）'),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Future<void> _pick(BuildContext context, GameState game) async {
    final file = await showModalBottomSheet<SavedFile>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: const Text('実行プログラムを選択'),
              trailing: Text('RAM ${gb(game.maxRamGb)}GB'),
            ),
            if (game.files.isEmpty)
              const ListTile(title: Text('プログラム画面でファイルを作成してください')),
            for (final f in game.files)
              Builder(
                builder: (_) {
                  final errors = game
                      .toProgram(f)
                      .validate(
                        ssdBlocks: game.hardware.ssdBlocks,
                        ramGb: game.maxRamGb,
                      );
                  return ListTile(
                    key: Key('run-${game.files.indexOf(f)}'),
                    selected: f == game.selectedProgram,
                    enabled: errors.isEmpty,
                    leading: Icon(
                      game.selectedProgram == f
                          ? Icons.check_circle
                          : Icons.terminal,
                    ),
                    title: Text(f.name),
                    subtitle: errors.isEmpty ? null : Text(errors.join(' / ')),
                    trailing: Text('${gb(game.costOf(f))}GB'),
                    onTap: () => Navigator.pop(ctx, f),
                  );
                },
              ),
          ],
        ),
      ),
    );
    if (file == null || !context.mounted) return;
    final error = game.selectProgram(file);
    if (error == null) Sound.fx(Sfx.equip);
    if (error != null) {
      Sound.fx(Sfx.error);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
    }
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
              : 'スタート階層（${floorLabel(startFloorStep)}を越えると$startFloorStep階単位で選べます）',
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
                      floorLabel(f),
                      style: TextStyle(
                        color: f == game.startFloor
                            ? context.pal.onAccent
                            : context.pal.ink,
                      ),
                    ),
                    selected: f == game.startFloor,
                    onSelected: (_) {
                      Sound.fx(Sfx.toggle);
                      game.setStartFloor(f);
                    },
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
