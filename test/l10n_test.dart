import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/balance.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/game/catalog.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/game/parts.dart';
import 'package:programmable/l10n/en_data.dart';
import 'package:programmable/l10n/l10n.dart';
import 'package:programmable/main.dart';
import 'package:programmable/services/ad_service.dart';
import 'package:programmable/services/services.dart';
import 'package:programmable/ui/arena_scenery.dart';
import 'package:programmable/ui/opening_story.dart';
import 'package:programmable/ui/theme.dart';

final _japanese = RegExp(r'[\u3040-\u30ff\u4e00-\u9fff\uff01-\uff5e]');

/// Texts that stay Japanese in English: the language picker and the
/// katakana logo on the opening.
const _allowed = {'言語 / Language', '日本語', 'プログラマブル'};

/// Every text on screen that is still in Japanese.
List<String> japaneseOnScreen(WidgetTester tester) => [
  for (final w in tester.widgetList<Text>(find.byType(Text)))
    if ((w.data ?? w.textSpan?.toPlainText() ?? '') case final s
        when _japanese.hasMatch(s) && !_allowed.contains(s))
      s,
  for (final w in tester.widgetList<RichText>(find.byType(RichText)))
    if (w.text.toPlainText() case final s
        when _japanese.hasMatch(s) && !_allowed.contains(s))
      s,
];

Future<void> openTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

void main() {
  // The real font, so that the overflow checks below measure English text
  // as wide as on a phone (the test font draws every letter a full square).
  setUpAll(() async {
    final loader = FontLoader(appFont);
    for (final weight in ['Regular', 'Bold']) {
      final bytes = File('assets/fonts/MPLUS1Code-$weight.ttf')
          .readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  });

  tearDown(() {
    appLanguage = AppLanguage.ja;
    deviceLanguage = AppLanguage.ja;
  });

  test('every text of the game data has English', () {
    final texts = <String>{
      for (final t in BlockType.values) t.label,
      for (final c in BlockCategory.values) c.label,
      for (final k in PartKind.values) k.label,
      for (final d in DesignTheme.values) ...[d.label, d.note],
      for (final a in AccentChoice.values) a.label,
      for (final r in EnemyRank.values) r.label,
      for (final s in DisruptSkill.values) s.label,
      for (final t in Tower.values) t.label,
      for (final d in arenaDepths) d.name,
      for (final g in GachaKind.values) g.label,
      for (final p in [
        ...storyPages,
        ...endingPages,
        ...reverseEndingPages,
      ].expand((p) => p))
        p.text,
      for (final p in shopParts) ?p.role,
    };
    for (final ja in texts) {
      if (!_japanese.hasMatch(ja)) continue;
      expect(dataEn[ja], isNotNull, reason: 'no English for $ja');
      expect(dataEn[ja], isNot(matches(_japanese)), reason: ja);
    }
  });

  test('levelled chip descriptions are English and scale like Japanese', () {
    appLanguage = AppLanguage.en;
    for (final t in BlockType.values) {
      for (final level in [0, 1, 5, maxBlockLevel]) {
        for (final point in blockDetails(t, level)) {
          expect(point, isNot(matches(_japanese)), reason: '${t.name} +$level');
        }
        for (final en in [blockDescription(t, level), blockSummary(t, level)]) {
          expect(en, isNot(matches(_japanese)), reason: '${t.name} +$level');
          if (t.isAction) {
            expect(en, contains('Power ${t.powerAt(level)}'), reason: t.name);
          }
        }
      }
      expect(blockRange(t), isNot(matches(_japanese)));
    }
    final power = BlockType.heavyAttack.powerAt(4);
    expect(
      blockDescription(BlockType.heavyAttack, 4),
      startsWith('Power $power'),
    );
    appLanguage = AppLanguage.ja;
    expect(blockDescription(BlockType.heavyAttack, 4), startsWith('威力$power'));
  });

  test('the language is saved, and old saves follow the device', () {
    deviceLanguage = AppLanguage.en;
    final game = GameState();
    expect(game.language, AppLanguage.en);
    game.setLanguage(AppLanguage.ja);
    expect(appLanguage, AppLanguage.ja);
    final saved = game.toJson();
    expect((saved['settings'] as Map)['language'], 'ja');
    final other = GameState()..restore(saved);
    expect(other.language, AppLanguage.ja);

    final old = GameState().toJson();
    (old['settings'] as Map).remove('language');
    final restored = GameState()..restore(old);
    expect(restored.languageChoice, isNull);
    expect(restored.language, AppLanguage.en);
    expect(appLanguage, AppLanguage.en);
  });

  testWidgets('switching the language in the settings updates every screen', (
    tester,
  ) async {
    final state = GameState();
    await tester.pumpWidget(ProgrammableApp(state: state));
    expect(find.text('ダイブ開始（B1から）'), findsOneWidget);
    await tester.tap(find.byTooltip('設定'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('language-en')));
    await tester.pumpAndSettle();
    expect(state.language, AppLanguage.en);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Sound'), findsOneWidget);
    expect(japaneseOnScreen(tester), isEmpty);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Start dive (from B1)'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(japaneseOnScreen(tester), isEmpty);
  });

  for (final size in [const Size(320, 640), const Size(390, 844)]) {
    testWidgets('English screens fit and show no Japanese (${size.width})', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final state = GameState(
        gold: 500000,
        chips: 30,
        bestFloor: 300,
        inventory: [
          for (final t in BlockType.values.take(40)) ...[t, t],
        ],
      )..setLanguage(AppLanguage.en);
      await tester.pumpWidget(ProgrammableApp(state: state));
      expect(japaneseOnScreen(tester), isEmpty, reason: 'Home');

      for (final tab in ['Customize', 'Program', 'Chips', 'Shop']) {
        await openTab(tester, tab);
        expect(japaneseOnScreen(tester), isEmpty, reason: tab);
      }

      for (final title in ['Parts Shop', 'Rare Gacha', 'Normal Gacha']) {
        await tester.tap(find.text(title));
        await tester.pumpAndSettle();
        expect(japaneseOnScreen(tester), isEmpty, reason: title);
        await tester.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();
      }

      await openTab(tester, 'Chips');
      await tester.tap(find.text('Archive'));
      await tester.pumpAndSettle();
      expect(japaneseOnScreen(tester), isEmpty, reason: 'Archive');
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Synthesize').first);
      await tester.pumpAndSettle();
      expect(japaneseOnScreen(tester), isEmpty, reason: 'Synthesis');
      await tester.pageBack();
      await tester.pumpAndSettle();

      await openTab(tester, 'Program');
      await tester.tap(find.text('main.prg'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit code'));
      await tester.pumpAndSettle();
      expect(japaneseOnScreen(tester), isEmpty, reason: 'Editor');
    });
  }

  testWidgets('English battle and result screens fit on a small phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final state = GameState(gold: 0)..setLanguage(AppLanguage.en);
    await tester.pumpWidget(
      ProgrammableApp(
        state: state,
        services: AppServices(ads: StubAdService(autoComplete: true)),
      ),
    );
    await tester.tap(find.text('Start dive (from B1)'));
    await tester.pump();
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(japaneseOnScreen(tester), isEmpty, reason: 'Battle');
    expect(find.text('Return'), findsOneWidget);
    await tester.tap(find.text('Return'));
    await tester.pumpAndSettle();
    expect(find.text('Gold earned'), findsOneWidget);
    expect(japaneseOnScreen(tester), isEmpty, reason: 'Result');
  });
}
