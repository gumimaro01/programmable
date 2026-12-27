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
import '../l10n/l10n.dart';

/// 01 ホーム: best floor, current build and the dive button.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final game = GameScope.of(context);

    final runFiles = game.runFiles;
    final startFloor = game.startFloor;
    final tower = game.tower;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScreenHeader(
          title: 'PROGRAMMABLE',
          help: [
            Tip(
              'home-program',
              tr('実行プログラム', 'Program to run'),
              tr(
                'ここでファイルを切り替えます。未セットならカスタマイズで装着しましょう。',
                'Switch files here. If none is set, fit one in Customize.',
              ),
            ),
            if (game.reverseUnlocked)
              Tip(
                'towerPicker',
                tr('表と裏', 'Front and reverse'),
                tr(
                  '裏の敵のHPは表の${reverseHpMultiplier.round()}倍から始まり、潜るほど差が開きます。中ボスは妨害を2種類、大ボスは4種類使います。\nその代わり、ゴールドも表の$reverseGoldMultiplier倍から潜るほど増えます。チップとメタルも出やすく、チップはR以上だけが出ます。',
                  'On the reverse side enemies start at x${reverseHpMultiplier.round()} HP, and the gap widens as you dive. Mid-bosses use two disruptions and big bosses four.\nIn return, gold starts at x$reverseGoldMultiplier and grows as you dive, chips and metal drop more often, and every chip is R or better.',
                ),
              ),
            if (game.endlessUnlocked)
              Tip(
                'towerPicker',
                tr('無限', 'Endless'),
                tr(
                  '終わりのないダイブです。敵のHPは100階ごとに${endlessHpGrowth.round()}倍になり、中ボスと大ボスの妨害は裏と同じです。\n報酬も裏より良く、チップはSR以上だけが出ます。',
                  'A dive with no last floor. Enemy HP grows x${endlessHpGrowth.round()} every 100 floors, and bosses use the same disruptions as on the reverse side.\nRewards are better than there, and every chip is SR or better.',
                ),
              ),
            Tip(
              'startFloorPicker',
              tr('開始階層', 'Start floor'),
              tr(
                '10階を越えると、通過した10階ごとの地点から再開できます。',
                'Past B10, you can restart from every 10th floor you have passed.',
              ),
            ),
            Tip(
              'dive',
              tr('ダイブ開始', 'Start dive'),
              tr(
                'セットした順にチップが自動実行されます。制限時間内に敵を倒しましょう。',
                'Chips run automatically in order. Beat the enemy before time runs out.',
              ),
            ),
            Tip(
              'dailyBonus',
              tr('デイリーボーナス', 'Daily bonus'),
              tr('1日1回、ゴールドを受け取れます。', 'Get gold once a day.'),
            ),
          ],
          gold: game.gold,
          chips: game.chips,
          action: IconButton(
            tooltip: tr('設定', 'Settings'),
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
                          best: game.bestFloorOn(tower),
                          tower: tower,
                          height: area.maxHeight,
                        ),
                      ),
                    ),
                    SizedBox(height: compact ? 4 : 10),
                    if (game.reverseUnlocked) ...[
                      _TowerPicker(game: game),
                      SizedBox(height: compact ? 3 : 8),
                    ],
                    InkWell(
                      key: const Key('home-program'),
                      onTap: () {
                        PracticeScope.done(context, 'home-program');
                        _pick(context, game);
                      },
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
                                    tr('実行プログラム', 'Program to run'),
                                    style: TextStyle(
                                      color: p.muted,
                                      fontSize: 11,
                                    ),
                                  ),
                                  Text(
                                    runFiles.isEmpty
                                        ? tr('未セット', 'Not set')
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
                                game.dailyBonus,
                                prefix: tr(
                                  '${adPrefix(game)}デイリーボーナス',
                                  '${adPrefix(game)}Daily bonus',
                                ),
                                reward: true,
                              ),
                            )
                          : Text(
                              tr(
                                'デイリーボーナス受け取り済み（0時に回復）',
                                'Daily bonus claimed (resets at midnight)',
                              ),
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
                                  tower: tower,
                                  builder: (_) => BattleScreen(
                                    hardware: game.runHardware,
                                    files: runFiles,
                                    startFloor: startFloor,
                                    tower: tower,
                                    onRunEnd: game.recordRun,
                                  ),
                                ),
                              );
                            },
                      label: Text(
                        tr(
                          'ダイブ開始（${floorLabel(startFloor, tower)}から）',
                          'Start dive (from ${floorLabel(startFloor, tower)})',
                        ),
                      ),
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
              title: Text(tr('実行プログラムを選択', 'Select a program to run')),
              trailing: Text('RAM ${gb(game.maxRamGb)}GB'),
            ),
            if (game.files.isEmpty)
              ListTile(
                title: Text(
                  tr(
                    'プログラム画面でファイルを作成してください',
                    'Create a file on the Program screen',
                  ),
                ),
              ),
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
                    onTap: () {
                      PracticeScope.done(
                        context,
                        'run-${game.files.indexOf(f)}',
                      );
                      Navigator.pop(ctx, f);
                    },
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

/// 表 / 裏, shown once B1000 has been cleared, and 無限 once 裏B1000 has.
class _TowerPicker extends StatelessWidget {
  const _TowerPicker({required this.game});

  final GameState game;

  @override
  Widget build(BuildContext context) => SegmentedButton<Tower>(
    key: const Key('towerPicker'),
    showSelectedIcon: false,
    style: const ButtonStyle(visualDensity: VisualDensity.compact),
    segments: [
      for (final t in game.openTowers)
        ButtonSegment(
          value: t,
          label: Text(t.label, key: Key('tower-${t.name}')),
        ),
    ],
    selected: {game.tower},
    onSelectionChanged: (s) {
      Sound.fx(Sfx.toggle);
      game.setTower(s.single);
    },
  );
}

/// Row of start floors: 1F, then the 10F steps the player has gone past
/// ([GameState.startFloorChoices]).
class _StartFloorPicker extends StatelessWidget {
  const _StartFloorPicker({required this.game});

  final GameState game;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final options = game.startFloorChoices;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          options.length > 1
              ? tr('スタート階層', 'Start floor')
              : tr(
                  'スタート階層（${floorLabel(startFloorStep)}を越えると$startFloorStep階単位で選べます）',
                  'Start floor (past ${floorLabel(startFloorStep)}, pick in steps of $startFloorStep)',
                ),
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
                      floorLabel(f, game.tower),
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
