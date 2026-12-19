import 'package:flutter/material.dart';

import '../audio/sound.dart';
import '../battle/blocks.dart';
import '../game/game_state.dart';
import 'opening_story.dart';
import 'shop_screen.dart';
import 'story_player.dart';
import 'guide.dart';
import 'transfer_screens.dart';
import 'widgets.dart';
import '../l10n/l10n.dart';

/// 設定 (spec on Notion, 6.1): sound, design, data.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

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
                tooltip: tr('戻る', 'Back'),
                icon: const Icon(Icons.arrow_back),
                onPressed: () => Navigator.of(context).pop(),
              ),
              title: tr('設定', 'Settings'),
              help: [
                Tip(
                  'design-terminal',
                  tr('デザイン', 'Design'),
                  tr(
                    '端末の見た目とアクセント色を変更できます。プレイ記録は変わりません。',
                    'Change the device look and accent color. Your progress stays the same.',
                  ),
                ),
                Tip(
                  'transfer-start',
                  tr('データの引き継ぎ', 'Data transfer'),
                  tr(
                    '機種変更の前にここから引き継ぎIDを発行してください。',
                    'Before you change devices, get a transfer ID here.',
                  ),
                ),
              ],
            ),
            Expanded(
              child: ListView(
                children: [
                  // Always in both languages, so a player who cannot read
                  // the current one still finds it.
                  const _SectionTitle('言語 / Language'),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: SegmentedButton<AppLanguage>(
                      key: const Key('languagePicker'),
                      segments: [
                        for (final l in AppLanguage.values)
                          ButtonSegment(
                            value: l,
                            label: Text(
                              l.label,
                              key: Key('language-${l.name}'),
                            ),
                          ),
                      ],
                      selected: {game.language},
                      showSelectedIcon: false,
                      onSelectionChanged: (v) {
                        Sound.fx(Sfx.toggle);
                        game.setLanguage(v.single);
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Divider(),
                  _SectionTitle(tr('サウンド', 'Sound')),
                  SwitchListTile(
                    key: const Key('bgmSwitch'),
                    secondary: const Icon(Icons.music_note_outlined),
                    title: const Text('BGM'),
                    subtitle: Text(
                      tr('画面ごとの電子音楽', 'Electronic music for each screen'),
                    ),
                    value: game.bgmOn,
                    onChanged: (v) {
                      Sound.fx(Sfx.toggle);
                      game.setBgmOn(v);
                    },
                  ),
                  _VolumeSlider(
                    key: const Key('bgmVolume'),
                    label: tr('BGM 音量', 'BGM volume'),
                    value: game.bgmVolume,
                    enabled: game.bgmOn,
                    onChanged: game.setBgmVolume,
                  ),
                  SwitchListTile(
                    key: const Key('seSwitch'),
                    secondary: const Icon(Icons.graphic_eq),
                    title: Text(tr('効果音', 'Sound effects')),
                    subtitle: Text(
                      tr('ボタン、ガチャ、バトルなどの音', 'Buttons, gacha, battles and more'),
                    ),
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
                    label: tr('効果音 音量', 'SE volume'),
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
                  _SectionTitle(tr('デザイン', 'Design')),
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
                  _SectionTitle(tr('アクセント色', 'Accent color')),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                    child: Text(
                      tr(
                        'ボタン、タイマー、実行中のチップなどの色です',
                        'Color of buttons, the timer, the running chip and more',
                      ),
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
                  _SectionTitle(tr('ストーリー', 'Story')),
                  ListTile(
                    key: const Key('replay-opening'),
                    leading: const Icon(Icons.menu_book_outlined),
                    title: Text(tr('オープニングを見る', 'Watch the opening')),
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
                      title: Text(tr('エンディングを見る', 'Watch the ending')),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const StoryScreen.ending(),
                        ),
                      ),
                    ),
                  const Divider(),
                  _SectionTitle(tr('データ', 'Data')),
                  ListTile(
                    key: const Key('transfer-start'),
                    title: Text(tr('引き継ぎ', 'Transfer')),
                    subtitle: Text(
                      tr(
                        'この端末のデータを別の端末へ移す',
                        'Move this device\'s data to another device',
                      ),
                    ),
                    onTap: () async {
                      await startTransfer(context, game);
                      if (game.pendingTransferId != null && context.mounted) {
                        Navigator.of(context).popUntil((r) => r.isFirst);
                      }
                    },
                  ),
                  ListTile(
                    title: Text(tr('ID を入力して引き継ぐ', 'Enter an ID to transfer')),
                    subtitle: Text(
                      tr(
                        '前の端末のデータをこの端末に移す',
                        'Move data from your old device to this one',
                      ),
                    ),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const TransferRestoreScreen(),
                      ),
                    ),
                  ),
                  ListTile(
                    title: Text(tr('購入を復元', 'Restore purchases')),
                    subtitle: Text(
                      tr(
                        '広告除去を同じストアアカウントから戻す',
                        'Restore ad removal from the same store account',
                      ),
                    ),
                    onTap: () => ShopScreen.restorePurchases(context, game),
                  ),
                  const Divider(),
                  Padding(
                    padding: EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr('データについて', 'About your data'),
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
                          (design == DesignTheme.terminal
                              ? tr('（標準）', ' (default)')
                              : ''),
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
