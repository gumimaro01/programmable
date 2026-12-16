import 'package:flutter/material.dart';

import '../audio/sound.dart';
import '../battle/blocks.dart';
import '../game/game_state.dart';
import '../services/ad_service.dart';
import 'opening_story.dart';
import 'shop_screen.dart';
import 'story_player.dart';
import 'practice.dart';
import 'setup_screen.dart';
import 'guide.dart';
import 'transfer_screens.dart';
import 'widgets.dart';

/// 設定 (spec on Notion, 6.1): sound, design, data.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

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

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final game = GameScope.of(context);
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
              title: '設定',
              help: const [
                Tip(
                  'design-terminal',
                  'デザイン',
                  '端末の見た目とアクセント色を変更できます。プレイ記録は変わりません。',
                ),
                Tip(
                  'transfer-start',
                  'データの引き継ぎ',
                  '機種変更の前にここから引き継ぎIDを発行してください。',
                ),
              ],
            ),
            Expanded(
              child: ListView(
                children: [
                  _SectionTitle('サウンド'),
                  SwitchListTile(
                    key: const Key('bgmSwitch'),
                    secondary: const Icon(Icons.music_note_outlined),
                    title: const Text('BGM'),
                    subtitle: const Text('画面ごとの電子音楽'),
                    value: game.bgmOn,
                    onChanged: (v) {
                      Sound.fx(Sfx.toggle);
                      game.setBgmOn(v);
                    },
                  ),
                  _VolumeSlider(
                    key: const Key('bgmVolume'),
                    label: 'BGM 音量',
                    value: game.bgmVolume,
                    enabled: game.bgmOn,
                    onChanged: game.setBgmVolume,
                  ),
                  SwitchListTile(
                    key: const Key('seSwitch'),
                    secondary: const Icon(Icons.graphic_eq),
                    title: const Text('効果音'),
                    subtitle: const Text('ボタン、ガチャ、バトルなどの音'),
                    value: game.seOn,
                    onChanged: (v) {
                      // Heard when turning on, so the player knows it works.
                      game.setSeOn(v);
                      Sound.instance.seOn = v;
                      Sound.fx(Sfx.toggle);
                    },
                  ),
                  _VolumeSlider(
                    key: const Key('seVolume'),
                    label: '効果音 音量',
                    value: game.seVolume,
                    enabled: game.seOn,
                    onChanged: (v) {
                      game.setSeVolume(v);
                      Sound.instance.setVolumes(bgm: game.bgmVolume, se: v);
                    },
                    // A sample at the new level when the thumb is let go.
                    onChangeEnd: (_) => Sound.fx(Sfx.drop),
                  ),
                  const Divider(),
                  _SectionTitle('デザイン'),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      children: [
                        for (final d in DesignTheme.values)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _DesignOption(
                              design: d,
                              accent: game.accent,
                              selected: game.design == d,
                              onTap: () {
                                Sound.fx(Sfx.toggle);
                                game.setDesign(d);
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                  _SectionTitle('アクセント色'),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                    child: Text(
                      'ボタン、タイマー、実行中のチップなどの色です',
                      style: TextStyle(fontSize: Fs.caption, color: p.muted),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final a in AccentChoice.values)
                          _AccentOption(
                            accent: a,
                            design: game.design,
                            selected: game.accent == a,
                            onTap: () {
                              Sound.fx(Sfx.toggle);
                              game.setAccent(a);
                            },
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Divider(),
                  _SectionTitle('ストーリー'),
                  ListTile(
                    key: const Key('replay-opening'),
                    leading: const Icon(Icons.menu_book_outlined),
                    title: const Text('オープニングを見る'),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const StoryScreen(pages: storyPages),
                      ),
                    ),
                  ),
                  if (game.endingSeen)
                    ListTile(
                      key: const Key('replay-ending'),
                      leading: const Icon(Icons.auto_stories_outlined),
                      title: const Text('エンディングを見る'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const StoryScreen.ending(),
                        ),
                      ),
                    ),
                  const Divider(),
                  _SectionTitle('データ'),
                  ListTile(
                    key: const Key('transfer-start'),
                    title: const Text('引き継ぎ'),
                    subtitle: const Text('この端末のデータを別の端末へ移す'),
                    onTap: () async {
                      await startTransfer(context, game);
                      if (game.pendingTransferId != null && context.mounted) {
                        Navigator.of(context).popUntil((r) => r.isFirst);
                      }
                    },
                  ),
                  ListTile(
                    title: const Text('ID を入力して引き継ぐ'),
                    subtitle: const Text('前の端末のデータをこの端末に移す'),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const TransferRestoreScreen(),
                      ),
                    ),
                  ),
                  ListTile(
                    title: const Text('購入を復元'),
                    subtitle: const Text('広告除去を同じストアアカウントから戻す'),
                    onTap: () => ShopScreen.restorePurchases(context, game),
                  ),
                  if (adDevTools) ...[
                    const Divider(),
                    _SectionTitle('デバッグモード（テスト版のみ）'),
                    ListTile(
                      leading: const Icon(Icons.school_outlined),
                      title: const Text('チュートリアルを始める'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const Practice()),
                      ),
                    ),
                    ListTile(
                      title: const Text('デバッグ実行'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const SetupScreen()),
                      ),
                    ),
                    ListTile(
                      title: const Text('セーブデータを消去（テスト用）'),
                      onTap: () => _confirmReset(context, game),
                    ),
                    SwitchListTile(
                      key: const Key('devAdsRemoved'),
                      title: const Text('広告除去'),
                      subtitle: const Text('オフで広告バーが戻ります。ストアの購入状態は変わりません'),
                      value: game.adsRemoved,
                      onChanged: game.setAdsRemoved,
                    ),
                    _DebugGold(game: game),
                    ListTile(
                      key: const Key('debugAllChips'),
                      leading: const Icon(Icons.inventory_2_outlined),
                      title: const Text('全チップを20個ずつ入手'),
                      subtitle: const Text('すべての種類のチップを20個ずつ追加します'),
                      onTap: () {
                        game.giveAllChipsForDebug();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('全チップを20個ずつ追加しました')),
                        );
                      },
                    ),
                    ListTile(
                      key: const Key('debugPlayEnding'),
                      leading: const Icon(Icons.movie_outlined),
                      title: const Text('エンディングを再生'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const StoryScreen.ending(),
                        ),
                      ),
                    ),
                  ],
                  const Divider(),
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'データについて',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        SizedBox(height: 8),
                        Text(dataNotice, style: TextStyle(fontSize: Fs.body)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
    child: Text(
      text,
      style: const TextStyle(fontSize: Fs.title, fontWeight: FontWeight.bold),
    ),
  );
}

/// One design with a small preview in its own colours.
class _DesignOption extends StatelessWidget {
  const _DesignOption({
    required this.design,
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  final DesignTheme design;
  final AccentChoice accent;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final preview = AppPalette.of(design, accent);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('design-${design.name}'),
        onTap: onTap,
        borderRadius: p.br,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: p.br,
            border: Border.all(
              color: selected ? p.accent : p.line,
              width: selected ? p.border + 1.5 : p.border,
            ),
          ),
          child: Row(
            children: [
              // Mini preview: background, a panel, the accent and a card.
              Container(
                width: 64,
                height: 44,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: preview.bg,
                  borderRadius: BorderRadius.circular(preview.radius / 2),
                  border: Border.all(color: preview.line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(height: 6, color: preview.accent),
                    const SizedBox(height: 4),
                    Expanded(
                      child: Row(
                        children: [
                          for (final r in [Rarity.r, Rarity.sr, Rarity.ssr])
                            Expanded(
                              child: Container(
                                margin: const EdgeInsets.only(right: 2),
                                decoration: BoxDecoration(
                                  color: preview.surface,
                                  border: Border.all(color: preview.rarity(r)),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      design.label +
                          (design == DesignTheme.terminal ? '（標準）' : ''),
                      style: const TextStyle(
                        fontSize: Fs.body,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      design.note,
                      style: TextStyle(fontSize: Fs.caption, color: p.muted),
                    ),
                  ],
                ),
              ),
              if (selected) Icon(Icons.check, color: p.accent),
            ],
          ),
        ),
      ),
    );
  }
}

/// Colour swatch for one accent choice.
class _AccentOption extends StatelessWidget {
  const _AccentOption({
    required this.accent,
    required this.design,
    required this.selected,
    required this.onTap,
  });

  final AccentChoice accent;
  final DesignTheme design;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final color = AppPalette.of(design, accent).accent;
    return InkWell(
      key: Key('accent-${accent.name}'),
      onTap: onTap,
      borderRadius: p.br,
      child: Container(
        width: 72,
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: p.br,
          border: Border.all(
            color: selected ? color : p.line,
            width: selected ? p.border + 1.5 : p.border,
          ),
        ),
        child: Column(
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                boxShadow: p.glowOf(color, blur: 8),
              ),
              child: selected
                  ? Icon(
                      Icons.check,
                      size: 16,
                      color: AppPalette.onColor(color),
                    )
                  : null,
            ),
            const SizedBox(height: 4),
            Text(accent.label, style: const TextStyle(fontSize: Fs.caption)),
          ],
        ),
      ),
    );
  }
}

/// Test builds only: shows the gold and changes it for debugging.
class _DebugGold extends StatelessWidget {
  const _DebugGold({required this.game});
  final GameState game;

  Future<void> _enter(BuildContext context) async {
    final controller = TextEditingController(text: '${game.gold}');
    final value = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('ゴールドを入力'),
        content: TextField(
          key: const Key('debugGoldField'),
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(suffixText: 'G'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('キャンセル'),
          ),
          TextButton(
            key: const Key('debugGoldOk'),
            onPressed: () => Navigator.pop(
              ctx,
              int.tryParse(controller.text.replaceAll(',', '').trim()),
            ),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    if (value != null) game.setGoldForDebug(value);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    Widget step(String label, int delta) => OutlinedButton(
      key: Key('debugGold$label'),
      style: OutlinedButton.styleFrom(
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 10),
      ),
      onPressed: () => game.setGoldForDebug(game.gold + delta),
      child: Text(label, style: const TextStyle(fontSize: Fs.caption)),
    );
    return Padding(
      key: const Key('debugGold'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text('ゴールド（デバッグ）'),
              const Spacer(),
              Text(
                goldText(game.gold),
                key: const Key('debugGoldValue'),
                style: TextStyle(color: p.accent, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              step('-10000', -10000),
              step('+10000', 10000),
              step('+100000', 100000),
              step('+1000000', 1000000),
              OutlinedButton(
                key: const Key('debugGoldZero'),
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                onPressed: () => game.setGoldForDebug(0),
                child: const Text(
                  '0にする',
                  style: TextStyle(fontSize: Fs.caption),
                ),
              ),
              OutlinedButton(
                key: const Key('debugGoldEnter'),
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                onPressed: () => _enter(context),
                child: const Text(
                  '数値を入力',
                  style: TextStyle(fontSize: Fs.caption),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A 0-100% loudness slider under a sound switch.
class _VolumeSlider extends StatelessWidget {
  const _VolumeSlider({
    super.key,
    required this.label,
    required this.value,
    required this.enabled,
    required this.onChanged,
    this.onChangeEnd,
  });
  final String label;
  final double value;
  final bool enabled;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeEnd;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final percent = (value * 100).round();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: Row(
        children: [
          Icon(
            value == 0 ? Icons.volume_off_outlined : Icons.volume_up_outlined,
            size: 20,
            color: enabled ? p.muted : p.muted.withValues(alpha: .4),
          ),
          Expanded(
            child: Slider(
              value: value,
              divisions: 20,
              label: '$percent%',
              semanticFormatterCallback: (v) => '$label ${(v * 100).round()}%',
              onChanged: enabled ? onChanged : null,
              onChangeEnd: enabled ? onChangeEnd : null,
            ),
          ),
          SizedBox(
            width: 44,
            child: Text(
              '$percent%',
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: Fs.caption,
                color: enabled ? p.muted : p.muted.withValues(alpha: .4),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
