import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/game/jst_clock.dart';
import 'package:programmable/main.dart';
import 'package:programmable/services/ad_service.dart';
import 'package:programmable/services/purchase_service.dart';
import 'package:programmable/services/services.dart';
import 'package:programmable/ui/cyber_space.dart';

/// A clock the test can move.
class FakeClock {
  FakeClock(this.now);
  DateTime now;
  DateTime call() => now;
}

void main() {
  group('0:00 JST day and Monday week', () {
    test('the day changes at 15:00 UTC (0:00 JST)', () {
      final before = DateTime.utc(2026, 12, 10, 14, 59);
      final after = DateTime.utc(2026, 12, 10, 15, 0);
      expect(jstDayKey(after), jstDayKey(before) + 1);
      expect(jstDayKey(DateTime.utc(2026, 12, 10, 0)), jstDayKey(before));
    });

    test('the week changes at Monday 0:00 JST', () {
      // 2026-12-13 is a Sunday; Monday 0:00 JST = Sunday 15:00 UTC.
      final sunday = DateTime.utc(2026, 12, 13, 14, 59);
      final monday = DateTime.utc(2026, 12, 13, 15, 0);
      expect(jstWeekKey(monday), jstWeekKey(sunday) + 1);
      // Tuesday to Sunday share a week with that Monday.
      expect(
        jstWeekKey(DateTime.utc(2026, 12, 20, 14, 59)),
        jstWeekKey(monday),
      );
    });
  });

  group('ad limits', () {
    test('three free 1-pulls a day, back at 0:00 JST', () {
      final clock = FakeClock(DateTime.utc(2026, 12, 10, 3));
      final s = GameState(gold: 0, inventory: [], files: [], clock: clock.call);
      for (var i = 0; i < adSinglePullsPerDay; i++) {
        expect(s.mine(1, currency: GachaCurrency.ad), hasLength(1));
      }
      expect(s.adSinglePullsLeft, 0);
      expect(s.mine(1, currency: GachaCurrency.ad), isNull);
      expect(s.mineError(1, currency: GachaCurrency.ad), contains('今日'));
      clock.now = DateTime.utc(2026, 12, 10, 14, 59);
      expect(s.adSinglePullsLeft, 0);
      clock.now = DateTime.utc(2026, 12, 10, 15, 0);
      expect(s.adSinglePullsLeft, adSinglePullsPerDay);
      expect(s.mine(1, currency: GachaCurrency.ad), hasLength(1));
    });

    test('one free 10-pull a week, back on Monday', () {
      final clock = FakeClock(DateTime.utc(2026, 12, 10, 3)); // Thursday
      final s = GameState(gold: 0, inventory: [], files: [], clock: clock.call);
      expect(s.mine(10, currency: GachaCurrency.ad), hasLength(10));
      expect(s.mine(10, currency: GachaCurrency.ad), isNull);
      clock.now = DateTime.utc(2026, 12, 12, 3); // Saturday
      expect(s.adTenPullsLeft, 0);
      clock.now = DateTime.utc(2026, 12, 13, 15); // Monday 0:00 JST
      expect(s.adTenPullsLeft, 1);
    });

    test('ad limits survive save and load', () {
      final clock = FakeClock(DateTime.utc(2026, 12, 10, 3));
      final s = GameState(clock: clock.call)
        ..mine(1, currency: GachaCurrency.ad);
      final l = GameState(clock: clock.call)..restore(s.toJson());
      expect(l.adSinglePullsLeft, adSinglePullsPerDay - 1);
    });

    test('daily bonus once a day', () {
      final clock = FakeClock(DateTime.utc(2026, 12, 10, 3));
      final s = GameState(gold: 0, clock: clock.call);
      expect(s.claimDailyBonus(), isTrue);
      expect(s.claimDailyBonus(), isFalse);
      expect(s.gold, dailyBonusGold);
      clock.now = DateTime.utc(2026, 12, 10, 15);
      expect(s.dailyBonusAvailable, isTrue);
    });
  });

  group('screens', () {
    setUp(() {});

    Future<void> openTab(WidgetTester tester, String label) async {
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(label),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('the ad bar sits below the tab bar until ads are removed', (
      tester,
    ) async {
      final state = GameState();
      final store = StubPurchaseService();
      await tester.pumpWidget(
        ProgrammableApp(
          state: state,
          services: AppServices(purchases: store),
        ),
      );
      final banner = find.byKey(const Key('adBanner'));
      expect(banner, findsOneWidget);
      expect(
        tester.getTopLeft(banner).dy,
        greaterThan(tester.getBottomLeft(find.byType(NavigationBar)).dy - 1),
      );

      await openTab(tester, 'ショップ');
      await tester.tap(find.text('広告除去'));
      await tester.pumpAndSettle();
      expect(state.adsRemoved, isTrue);
      expect(store.owned, {StoreItem.removeAds});
      expect(state.doubleGold, isFalse);
      expect(banner, findsNothing);
      expect(find.text('広告除去（購入済み）'), findsOneWidget);
    });

    testWidgets('restore purchases brings ad removal back', (tester) async {
      final state = GameState();
      await tester.pumpWidget(
        ProgrammableApp(
          state: state,
          services: AppServices(
            purchases: StubPurchaseService(owned: {StoreItem.removeAds}),
          ),
        ),
      );
      await openTab(tester, 'ショップ');
      final restore = find.text('購入を復元');
      await tester.scrollUntilVisible(restore, 100);
      await tester.pumpAndSettle();
      await tester.tap(restore);
      await tester.pumpAndSettle();
      expect(state.adsRemoved, isTrue);
      expect(state.doubleGold, isFalse);
      expect(find.text('広告除去を復元しました'), findsOneWidget);
    });

    testWidgets('double gold is bought in the shop and doubles the bonus', (
      tester,
    ) async {
      final state = GameState(gold: 0);
      final store = StubPurchaseService(succeeds: false);
      await tester.pumpWidget(
        ProgrammableApp(
          state: state,
          services: AppServices(purchases: store),
        ),
      );
      await openTab(tester, 'ショップ');
      final item = find.byKey(const Key('shop-double-gold'));
      await tester.scrollUntilVisible(item, 100);
      await tester.pumpAndSettle();
      await tester.tap(item);
      await tester.pumpAndSettle();
      expect(state.doubleGold, isFalse);
      store.succeeds = true;
      await tester.tap(item);
      await tester.pumpAndSettle();
      expect(state.doubleGold, isTrue);
      expect(state.adsRemoved, isFalse);
      expect(store.owned, {StoreItem.doubleGold});
      expect(find.text('獲得ゴールド2倍（購入済み）'), findsOneWidget);
      state.claimDailyBonus();
      expect(state.gold, dailyBonusGold * 2);
    });

    testWidgets('the shop shows the price the store gives', (tester) async {
      Future<void> openShop(Map<StoreItem, String> prices) async {
        await tester.pumpWidget(
          ProgrammableApp(
            key: UniqueKey(),
            state: GameState(),
            services: AppServices(
              purchases: StubPurchaseService(priceLabels: prices),
            ),
          ),
        );
        await openTab(tester, 'ショップ');
        await tester.scrollUntilVisible(
          find.byKey(const Key('shop-double-gold')),
          100,
        );
        await tester.pumpAndSettle();
      }

      await openShop({
        StoreItem.removeAds: r'$2.99',
        StoreItem.doubleGold: r'$3.99',
      });
      expect(find.textContaining(r'$2.99（買い切り）'), findsOneWidget);
      expect(find.textContaining(r'$3.99（買い切り）'), findsOneWidget);
      expect(find.textContaining('¥'), findsNothing);

      // No price from the store: no amount, instead of a wrong one.
      await openShop({});
      expect(find.textContaining('買い切り。'), findsNWidgets(2));
      expect(find.textContaining('¥'), findsNothing);
    });

    testWidgets('prices missing at launch are read when the shop opens', (
      tester,
    ) async {
      final store = StubPurchaseService(priceLabels: {});
      await tester.pumpWidget(
        ProgrammableApp(
          state: GameState(),
          services: AppServices(purchases: store),
        ),
      );
      await tester.pumpAndSettle();
      store.priceLabels = {
        StoreItem.removeAds: r'$2.99',
        StoreItem.doubleGold: r'$2.99',
      };
      await openTab(tester, 'ショップ');
      await tester.scrollUntilVisible(
        find.byKey(const Key('shop-double-gold')),
        100,
      );
      await tester.pumpAndSettle();
      expect(find.textContaining(r'$2.99（買い切り）'), findsNWidgets(2));
    });

    testWidgets('restore brings both purchases back', (tester) async {
      final state = GameState();
      await tester.pumpWidget(
        ProgrammableApp(
          state: state,
          services: AppServices(
            purchases: StubPurchaseService(owned: {...StoreItem.values}),
          ),
        ),
      );
      await openTab(tester, 'ショップ');
      final restore = find.text('購入を復元');
      await tester.scrollUntilVisible(restore, 100);
      await tester.pumpAndSettle();
      await tester.tap(restore);
      await tester.pumpAndSettle();
      expect(state.adsRemoved, isTrue);
      expect(state.doubleGold, isTrue);
    });

    testWidgets('an ad pays for a normal pull and counts down', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      final state = GameState(gold: 0);
      await tester.pumpWidget(
        ProgrammableApp(
          state: state,
          services: AppServices(ads: StubAdService(autoComplete: true)),
        ),
      );
      await openTab(tester, 'ショップ');
      await tester.tap(find.text('ノーマルガチャ'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('広告で1回（今日あと3回）'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('hacking-close')));
      await tester.pumpAndSettle();
      expect(find.textContaining('取得:'), findsOneWidget);
      expect(find.text('広告で1回（今日あと2回）'), findsOneWidget);
      expect(state.adSinglePullsLeft, 2);
    });

    testWidgets('no ad means no pull and no count used', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      final state = GameState(gold: 0);
      await tester.pumpWidget(
        ProgrammableApp(
          state: state,
          services: AppServices(
            ads: StubAdService(autoComplete: true, available: false),
          ),
        ),
      );
      await openTab(tester, 'ショップ');
      await tester.tap(find.text('ノーマルガチャ'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('広告で1回（今日あと3回）'));
      await tester.pumpAndSettle();
      expect(find.textContaining('今は広告がありません'), findsOneWidget);
      expect(state.adSinglePullsLeft, 3);
    });

    testWidgets('with ad removal the pull is free without an ad', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      final state = GameState(gold: 0)..setAdsRemoved(true);
      await tester.pumpWidget(
        ProgrammableApp(
          state: state,
          // An ad would fail; ad removal must not need one.
          services: AppServices(ads: StubAdService(available: false)),
        ),
      );
      await openTab(tester, 'ショップ');
      await tester.tap(find.text('ノーマルガチャ'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('無料で10連（今週あと1回）'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('hacking-close')));
      await tester.pumpAndSettle();
      expect(find.textContaining('取得:'), findsNWidgets(10));
      expect(state.adTenPullsLeft, 0);
    });

    testWidgets('ad removal doubles a dive by itself and says so', (
      tester,
    ) async {
      final state = GameState(gold: 0)..setAdsRemoved(true);
      await tester.pumpWidget(
        ProgrammableApp(
          state: state,
          services: AppServices(ads: StubAdService(available: false)),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> dive({required bool win}) async {
        await tester.tap(find.byKey(const Key('dive')));
        await tester.pump();
        await tester.pump(diveDuration);
        for (
          var i = 0;
          win && i < 600 && find.text('FLOOR B3 / B1000').evaluate().isEmpty;
          i++
        ) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        await tester.tap(find.text('帰還'));
        await tester.pumpAndSettle();
      }

      await dive(win: true);
      expect(state.gold, goldForRun(1, 2) * 2);
      expect(find.byKey(const Key('auto-double')), findsOneWidget);
      expect(find.text('広告除去の特典 報酬2倍を適用済み'), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, '報酬2倍'), findsNothing);
      await tester.tap(find.text('ホームへ'));
      await tester.pumpAndSettle();
      // Nothing earned: nothing to double.
      final before = state.gold;
      await dive(win: false);
      expect(state.gold, before);
      expect(find.byKey(const Key('auto-double')), findsNothing);
    });

    testWidgets('daily bonus from home with the stub ad dialog', (
      tester,
    ) async {
      final state = GameState(gold: 0);
      await tester.pumpWidget(ProgrammableApp(state: state));
      await tester.ensureVisible(find.byKey(const Key('dailyBonus')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('dailyBonus')));
      await tester.pumpAndSettle();
      expect(find.text('広告（仮）'), findsOneWidget);
      await tester.tap(find.text('最後まで見た'));
      await tester.pumpAndSettle();
      expect(state.gold, dailyBonusGold);
      expect(find.text('デイリーボーナス受け取り済み（0時に回復）'), findsOneWidget);
    });
  });
}
