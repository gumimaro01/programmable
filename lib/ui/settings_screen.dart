import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../audio/sound.dart';
import '../battle/blocks.dart';
import '../game/game_state.dart';
import '../services/ad_service.dart';
import '../services/services.dart';
import 'opening_story.dart';
import 'practice.dart';
import 'shop_screen.dart';
import 'story_player.dart';
import 'guide.dart';
import 'widgets.dart';
import '../l10n/l10n.dart';

/// Published from web/privacy/ by GitHub Pages.
final privacyPolicyUrl = Uri.parse(
  'https://gumimaro01.github.io/programmable/privacy/',
);

/// Whether the settings offer tools for testing (全チップ解放): on the web
/// preview and in debug runs. A release build for the App Store or Google
/// Play never has them: as this is a constant, the compiler leaves them out.
const bool hasTestTools = kIsWeb || kDebugMode;

/// 設定 (spec on Notion, 6.1): sound, design, data.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, this.testTools = true});
  final bool testTools;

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
                  ListTile(
                    key: const Key('replay-tutorial'),
                    leading: const Icon(Icons.school_outlined),
                    title: Text(tr('チュートリアルを開始', 'Start the tutorial')),
                    subtitle: Text(
                      tr(
                        '練習用データで遊ぶため、セーブデータは変わりません',
                        'Played on practice data; your save does not change',
                      ),
                    ),
                    onTap: () => Navigator.of(
                      context,
                    ).push(MaterialPageRoute(builder: (_) => const Practice())),
                  ),
                  ListTile(
                    key: const Key('replay-chip-tutorial'),
                    leading: const Icon(Icons.sd_card_outlined),
                    title: Text(
                      tr('チップ一覧と強化のチュートリアル', 'Chips and level-up tutorial'),
                    ),
                    subtitle: Text(
                      tr(
                        '練習用データで遊ぶため、セーブデータは変わりません',
                        'Played on practice data; your save does not change',
                      ),
                    ),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            const Practice(course: PracticeCourse.chips),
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
                  if (game.reverseEndingSeen)
                    ListTile(
                      key: const Key('replay-reverse-ending'),
                      leading: const Icon(Icons.auto_stories),
                      title: Text(
                        tr('裏のエンディングを見る', 'Watch the reverse ending'),
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const StoryScreen.reverseEnding(),
                        ),
                      ),
                    ),
                  const Divider(),
                  _SectionTitle(tr('データ', 'Data')),
                  ListTile(
                    title: Text(tr('購入を復元', 'Restore purchases')),
                    subtitle: Text(
                      tr(
                        '広告除去と獲得ゴールド2倍を同じストアアカウントから戻す',
                        'Restore Remove Ads and Double Gold from the same store account',
                      ),
                    ),
                    onTap: () => ShopScreen.restorePurchases(context, game),
                  ),
                  _AdPrivacyTile(ads: ServicesScope.of(context).ads),
                  ListTile(
                    key: const Key('privacy-policy'),
                    title: Text(tr('プライバシーポリシー', 'Privacy policy')),
                    trailing: const Icon(Icons.open_in_new, size: 20),
                    onTap: () => launchUrl(
                      privacyPolicyUrl,
                      mode: LaunchMode.externalApplication,
                    ),
                  ),
                  if (hasTestTools && testTools) ...[
                    const Divider(),
                    _SectionTitle(tr('テスト用', 'For testing')),
                    ListTile(
                      key: const Key('unlock-all-chips'),
                      leading: const Icon(Icons.lock_open),
                      title: Text(tr('全チップ解放', 'Unlock all chips')),
                      subtitle: Text(
                        tr(
                          '全${BlockType.values.length}種類の+$maxBlockLevelを${GameState.testCopies}枚ずつ持てます。アプリの配信版には出ません',
                          '${GameState.testCopies} copies of all ${BlockType.values.length} chips at +$maxBlockLevel. Not in the released app',
                        ),
                      ),
                      onTap: () => _unlockAllChips(context, game),
                    ),
                    ListTile(
                      key: const Key('set-test-gold'),
                      leading: const Icon(Icons.paid_outlined),
                      title: Text(tr('ゴールドを10億に', 'Set gold to 1 billion')),
                      subtitle: Text(
                        tr(
                          '持っているゴールドを${withCommas(GameState.testGold)}にします。アプリの配信版には出ません',
                          'Sets your gold to ${withCommas(GameState.testGold)}. Not in the released app',
                        ),
                      ),
                      onTap: () => _setTestGold(context, game),
                    ),
                  ],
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
                        Text(
                          localDataNotice,
                          style: TextStyle(fontSize: Fs.body),
                        ),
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

/// Asks first: chips cannot be locked again.
Future<void> _unlockAllChips(BuildContext context, GameState game) async {
  final messenger = ScaffoldMessenger.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(tr('全チップ解放', 'Unlock all chips')),
      content: Text(
        tr(
          '今のデータに全種類の+$maxBlockLevelのチップを${GameState.testCopies}枚ずつ入れます。元には戻せません。',
          'Puts ${GameState.testCopies} copies of every chip at +$maxBlockLevel into your current data. This cannot be undone.',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(tr('キャンセル', 'Cancel')),
        ),
        TextButton(
          key: const Key('unlock-all-ok'),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(tr('解放する', 'Unlock')),
        ),
      ],
    ),
  );
  if (ok != true) return;
  game.unlockAllChips();
  Sound.fx(Sfx.buy);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(tr('全チップを解放しました', 'All chips unlocked'))),
    );
}

void _setTestGold(BuildContext context, GameState game) {
  game.setTestGold();
  Sound.fx(Sfx.buy);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          tr(
            'ゴールドを${withCommas(GameState.testGold)}にしました',
            'Gold set to ${withCommas(GameState.testGold)}',
          ),
        ),
      ),
    );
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

/// Reopens the ad consent choices. Shown only where Google's consent rules
/// require it (EU/UK).
class _AdPrivacyTile extends StatefulWidget {
  const _AdPrivacyTile({required this.ads});
  final AdService ads;

  @override
  State<_AdPrivacyTile> createState() => _AdPrivacyTileState();
}

class _AdPrivacyTileState extends State<_AdPrivacyTile> {
  late final Future<bool> _required = widget.ads.privacyOptionsRequired();

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _required,
    builder: (context, snapshot) => snapshot.data != true
        ? const SizedBox.shrink()
        : ListTile(
            key: const Key('ad-privacy'),
            title: Text(tr('広告のプライバシー設定', 'Ad privacy choices')),
            subtitle: Text(
              tr(
                '広告データの利用への同意を変更する',
                'Change your consent to the use of ad data',
              ),
            ),
            onTap: widget.ads.showPrivacyOptions,
          ),
  );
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

/// データについて: the game data is kept only on this device (no transfer
/// for now).
String get localDataNotice => tr(
  'ゲームのデータは、この端末の中にだけ保存されます。サーバーには保存されません。\n'
      'アプリを削除したり、端末を紛失・故障・機種変更したりすると、データは元に戻せません。'
      '別の端末へデータを引き継ぐこともできません。\n'
      '広告除去と獲得ゴールド2倍の購入は、同じ Apple ID／Google アカウントでサインインし、上の「購入を復元」から戻せます。',
  'Game data is saved only on this device. It is not saved on a server.\n'
      'If you delete the app, or lose, break or replace the device, the data cannot be recovered. '
      'It cannot be moved to another device either.\n'
      'Purchases can be restored with "Restore purchases" above when you sign in '
      'with the same Apple ID / Google account.',
);
