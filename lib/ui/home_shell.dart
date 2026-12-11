import 'package:flutter/material.dart';

import 'code_list_screen.dart';
import '../game/game_state.dart';
import '../services/services.dart';
import 'customize_screen.dart';
import 'home_screen.dart';
import 'program_list_screen.dart';
import 'shop_screen.dart';
import 'widgets.dart';

/// The five main tabs (bottom tab bar in the wireframe).
enum MainTab {
  home('ホーム', Icons.home_outlined),
  program('プログラム', Icons.description_outlined),
  code('コード一覧', Icons.code),
  customize('カスタマイズ', Icons.memory),
  shop('ショップ', Icons.storefront_outlined);

  const MainTab(this.label, this.icon);
  final String label;
  final IconData icon;
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, this.initialTab = MainTab.home});
  final MainTab initialTab;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  late MainTab _tab = widget.initialTab;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(
          index: _tab.index,
          children: const [
            HomeScreen(),
            ProgramListScreen(),
            CodeListScreen(),
            CustomizeScreen(),
            ShopScreen(),
          ],
        ),
      ),
      // The ad bar sits under the bottom tab bar (spec on Notion, 5.5) and
      // goes away with ad removal.
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          NavigationBar(
            selectedIndex: _tab.index,
            height: 64,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            onDestinationSelected: (i) =>
                setState(() => _tab = MainTab.values[i]),
            destinations: [
              for (final t in MainTab.values)
                NavigationDestination(
                  icon: Icon(t.icon, color: p.muted),
                  selectedIcon: Icon(
                    t.icon,
                    color: p.design == DesignTheme.mono ? p.ink : p.accent,
                  ),
                  label: t.label,
                ),
            ],
          ),
          if (!GameScope.of(context).adsRemoved)
            SafeArea(
              top: false,
              child: ServicesScope.of(context).ads.banner(context),
            ),
        ],
      ),
    );
  }
}
