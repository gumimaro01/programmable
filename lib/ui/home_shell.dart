import 'package:flutter/material.dart';

import '../audio/sound.dart';
import 'guide.dart';

import 'code_list_screen.dart';
import '../game/game_state.dart';
import '../services/ad_service.dart';
import '../services/services.dart';
import 'customize_screen.dart';
import 'home_screen.dart';
import 'program_list_screen.dart';
import 'shop_screen.dart';
import 'widgets.dart';

/// The five main tabs (bottom tab bar in the wireframe).
enum MainTab {
  home('ホーム', Icons.home_outlined, Bgm.lobby),
  customize('カスタマイズ', Icons.memory, Bgm.workshop),
  program('プログラム', Icons.description_outlined, Bgm.workshop),
  code('チップ一覧', Icons.sd_card_outlined, Bgm.workshop),
  shop('ショップ', Icons.storefront_outlined, Bgm.lobby);

  const MainTab(this.label, this.icon, this.music);
  final String label;
  final IconData icon;

  /// Background music while this tab is open.
  final Bgm music;
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, this.initialTab = MainTab.home});
  final MainTab initialTab;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell>
    with SingleTickerProviderStateMixin, MusicZone {
  late final _opacity = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 130),
    value: 1,
  );
  late MainTab _destination = widget.initialTab;

  Future<void> _switch(int index) async {
    _destination = MainTab.values[index];
    if (_destination != _tab) Sound.fx(Sfx.tab);
    PracticeScope.done(context, 'tab-${_destination.name}');
    if (PracticeScope.active(context) ||
        MediaQuery.disableAnimationsOf(context)) {
      _opacity.value = 1;
      setState(() => _tab = _destination);
      return;
    }
    if (_tab == _destination) {
      _opacity.forward();
      return;
    }
    await _opacity.reverse();
    if (!mounted) return;
    setState(() => _tab = _destination);
    _opacity.forward();
  }

  @override
  void dispose() {
    _opacity.dispose();
    super.dispose();
  }

  late MainTab _tab = widget.initialTab;

  @override
  Bgm get music => _tab.music;

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    musicChanged();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Scaffold(
      body: SafeArea(
        child: FadeTransition(
          opacity: _opacity,
          child: IndexedStack(
            index: _tab.index,
            children: [
              const HomeScreen(),
              const CustomizeScreen(),
              const ProgramListScreen(),
              TickerMode(
                enabled: _tab == MainTab.code,
                child: const CodeListScreen(),
              ),
              const ShopScreen(),
            ],
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab.index,
        height: 64,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        onDestinationSelected: _switch,
        destinations: [
          for (final t in MainTab.values)
            NavigationDestination(
              key: Key("tab-${t.name}"),
              icon: Icon(t.icon, color: p.muted),
              selectedIcon: Icon(
                t.icon,
                color: p.design == DesignTheme.mono ? p.ink : p.accent,
              ),
              label: t.label,
            ),
        ],
      ),
    );
  }
}

/// Keep a single native banner mounted while routes and dialogs change.
class BannerFrame extends StatelessWidget {
  const BannerFrame({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: MediaQuery.removePadding(
          context: context,
          removeBottom: true,
          // Both pages are transparent at the midpoint of a route fade.
          child: ColoredBox(color: Colors.black, child: child),
        ),
      ),
      Material(child: AdSlot(showAd: !GameScope.of(context).adsRemoved)),
    ],
  );
}

/// Height kept under the tab bar for the banner ad, whether or not one is
/// showing. A taller ad makes the slot grow to fit it.
const double adSlotHeight = 60;

/// The space under the tab bar, in the tab bar's colour, with the banner ad
/// centred on it and [cornerCurveGap] of extra space below it on phones with
/// rounded screen corners. With ads removed the space stays empty; in test builds
/// ([devOutline]) it is outlined and labelled so its place and height can
/// still be checked.
class AdSlot extends StatelessWidget {
  const AdSlot({super.key, required this.showAd, this.devOutline = adDevTools});
  final bool showAd;
  final bool devOutline;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return ColoredBox(
      key: const Key('adSlot'),
      color: p.navBar,
      // Keeps the banner above the home indicator and clear of the rounded
      // screen corners.
      child: CurveSafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: adSlotHeight),
          child: showAd
              // heightFactor keeps the slot from filling the screen when a
              // Scaffold gives it loose constraints (bottomNavigationBar).
              ? Center(
                  heightFactor: 1,
                  child: ServicesScope.of(context).ads.banner(context),
                )
              : devOutline
              ? _AdSlotOutline(color: p.muted)
              : const SizedBox.shrink(),
        ),
      ),
    );
  }
}

/// Test builds only: marks the empty ad slot after ad removal.
class _AdSlotOutline extends StatelessWidget {
  const _AdSlotOutline({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    key: const Key('adSlotOutline'),
    height: adSlotHeight - 4,
    margin: const EdgeInsets.all(2),
    decoration: BoxDecoration(
      border: Border.all(color: color.withValues(alpha: 0.6)),
    ),
    alignment: Alignment.center,
    child: Text(
      '広告枠（広告除去中・テスト版のみ表示）',
      style: TextStyle(fontSize: Fs.caption, color: color),
    ),
  );
}
