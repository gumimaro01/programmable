import 'package:flutter/material.dart';

import '../game/game_state.dart';
import 'shop_screen.dart';
import 'transfer_screens.dart';
import 'widgets.dart';

/// 設定 (spec on Notion, 6.1). Sound and the other settings come later.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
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
            ),
            Expanded(
              child: ListView(
                children: [
                  ListTile(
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
                        Text(dataNotice, style: TextStyle(fontSize: 12)),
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
