import 'package:flutter/material.dart';

import '../audio/sound.dart';
import 'guide.dart';

import 'code_list_screen.dart';
import '../game/game_state.dart';
import '../services/ad_service.dart';
import '../services/services.dart';
import 'customize_screen.dart';
import 'home_screen.dart';
import 'practice.dart';
import 'program_list_screen.dart';
import 'shop_screen.dart';
import 'widgets.dart';
import '../l10n/l10n.dart';

/// The five main tabs (bottom tab bar in the wireframe).
enum MainTab {
  home('ホーム', 'Home', Icons.home_outlined, Bgm.lobby),
  customize('カスタマイズ', 'Customize', Icons.memory, Bgm.workshop),
  program('プログラム', 'Program', Icons.description_outlined, Bgm.workshop),
  code('チップ一覧', 'Chips', Icons.sd_card_outlined, Bgm.workshop),
  shop('ショップ', 'Shop', Icons.storefront_outlined, Bgm.lobby);

  const MainTab(this._ja, this._en, this.icon, this.music);
  final String _ja, _en;
  String get label => tr(_ja, _en);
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
    if (PracticeScope.active(context)) {
      _opacity.value = 1;
      setState(() => _tab = _destination);
      return;
    }
    if (_destination == MainTab.code &&
        GameScope.of(context).needsChipTutorial) {
      _opacity.value = 1;
      setState(() => _tab = _destination);
      await _teachChips();
      return;
    }
    if (MediaQuery.disableAnimationsOf(context)) {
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

  /// The first visit to チップ一覧 goes through its tutorial, on practice data.
  Future<void> _teachChips() async {
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return; // double tap
    final game = GameScope.of(context);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const Practice(course: PracticeCourse.chips),
      ),
    );
    game.finishChipTutorial();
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
                child: CodeListScreen(active: _tab == MainTab.code),
              ),
              ShopScreen(active: _tab == MainTab.shop),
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
              icon: Badge(
                isLabelVisible:
                    t == MainTab.shop && GameScope.of(context).hasNewStock,
                child: Icon(t.icon, color: p.muted),
              ),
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

/// The space under the tab bar, in the tab bar's colour, with the banner ad
/// centred on it and [cornerCurveGap] of extra space below it on phones with
/// rounded screen corners. The slot keeps at least [adSlotHeight] while ads
/// show. Once ads are removed only the safe-area space stays, so the screen
/// looks as it does for a player who bought ad removal.
class AdSlot extends StatelessWidget {
  const AdSlot({super.key, required this.showAd});
  final bool showAd;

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
        child: showAd
            ? ConstrainedBox(
                constraints: const BoxConstraints(minHeight: adSlotHeight),
                // heightFactor keeps the slot from filling the screen when a
                // Scaffold gives it loose constraints (bottomNavigationBar).
                child: Center(
                  heightFactor: 1,
                  child: ServicesScope.of(context).ads.banner(context),
                ),
              )
            : const SizedBox(width: double.infinity),
      ),
    );
  }
}
