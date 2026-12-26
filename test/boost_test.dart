// The multipliers left of each row in the editor: they are what the attack
// really gets in battle, and they can be hidden.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/balance.dart';
import 'package:programmable/battle/battle_engine.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/battle/boost.dart';
import 'package:programmable/battle/program.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/l10n/numbers.dart';
import 'package:programmable/services/services.dart';
import 'package:programmable/ui/boost_totals.dart';
import 'package:programmable/ui/home_shell.dart';
import 'package:programmable/ui/program_edit_screen.dart';
import 'package:programmable/ui/theme.dart';

void main() {
  test('the totals are what every attack gets from the second round on', () {
    final random = math.Random(7);
    const levels = [0, 1, 5, maxBlockLevel, 12345];
    var boosted = 0, carried = 0;
    for (var n = 0; n < 3000; n++) {
      final blocks = [
        for (var i = 2 + random.nextInt(10); i > 0; i--)
          BlockType.values[random.nextInt(BlockType.values.length)],
      ];
      final file = ProgramFile(
        'f',
        blocks,
        levels: [for (final _ in blocks) levels[random.nextInt(5)]],
      );
      final rows = rowBoosts(file);
      expect(rows, hasLength(blocks.length));
      // A combo that fills every コンボチャージ.
      final runner = ProgramRunner(file, 1)..combo = 1000000;
      for (var i = 0; i < blocks.length; i++) {
        runner.advance(runner.remaining);
      }
      for (final (i, row) in rows.indexed) {
        expect(runner.index, i);
        final seconds = runner.remaining;
        final run = runner.advance(seconds);
        expect(row.lands, run is ActionRun, reason: '$blocks $i');
        if (run is! ActionRun) continue;
        final Boost(:powerTimes, :speedTimes, :hitTimes) = row.total;
        expect(run.powerFactor, moreOrLessEquals(powerTimes, epsilon: 1e-6));
        final own = run.block.effect == BlockEffect.comboHits
            ? run.block.hits + run.block.cap.toInt()
            : run.block.hits;
        expect(run.hits, own * hitTimes, reason: '$blocks $i');
        expect(
          seconds,
          moreOrLessEquals(baseBlockSeconds / speedTimes / (1 + runner.warmUp)),
          reason: '$blocks $i',
        );
        if (!row.total.isEmpty) boosted++;
      }
      if (rows.any((r) => r.carried)) carried++;
      expect(rows.where((r) => r.carried).length, lessThan(2));
    }
    expect(boosted, greaterThan(1000));
    expect(carried, greaterThan(300));
  });

  test('a support chip shows what it changes, an attack all it gets', () {
    final [a, b, chain, hit, jab] = rowBoosts(
      const ProgramFile('f', [
        BlockType.boost,
        BlockType.boost,
        BlockType.chain,
        BlockType.meteor,
        BlockType.jab,
      ]),
    );
    final each = BlockType.boost.powerBonusAt(0);
    expect(a.total.powerTimes, 1 + each);
    expect(b.total.powerTimes, 1 + 2 * each);
    expect(b.shown.extraHits, 0);
    // 連鎖 leaves the power alone, so only its hits show.
    expect(chain.shown.power, 0);
    expect(chain.total.hitTimes, 2);
    expect(hit.lands, isTrue);
    expect(hit.shown.power, 2 * each);
    expect(hit.shown.extraHits, 1);
    // Used up by then.
    expect(jab.shown.isEmpty, isTrue);
  });

  test('two of +100% hits are three times the hits', () {
    final rows = rowBoosts(
      const ProgramFile('f', [
        BlockType.chain,
        BlockType.chain,
        BlockType.chain,
        BlockType.jab,
      ]),
    );
    expect([for (final r in rows) r.total.hitTimes], [2, 3, 4, 4]);
  });

  test('コンボチャージ counts as full, and says so', () {
    final [charge, hit] = rowBoosts(
      const ProgramFile('f', [BlockType.comboCharge, BlockType.jab]),
    );
    expect(charge.total.power, BlockType.comboCharge.capAt(0));
    expect((charge.upTo, hit.upTo), (true, true));
  });

  test('what the last round left over starts the first row', () {
    final [boost, hit, late] = rowBoosts(
      const ProgramFile('f', [BlockType.boost, BlockType.jab, BlockType.boost]),
    );
    final each = BlockType.boost.powerBonusAt(0);
    expect(boost.total.power, 2 * each);
    expect(hit.total.power, 2 * each);
    expect(late.total.power, each);
    expect([boost, hit, late].map((r) => r.carried), [true, false, false]);
  });

  test('multipliers read in about three digits', () {
    expect(
      [
        .45,
        1,
        1.5,
        5.55,
        10.1,
        23.75,
        99.96,
        124,
        1234.5,
        45500001,
      ].map(timesNumber),
      [
        '×0.45',
        '×1',
        '×1.5',
        '×5.55',
        '×10.1',
        '×23.8',
        '×100',
        '×124',
        '×1,235',
        '×4,550万',
      ],
    );
  });

  group('in the editor', () {
    Future<void> open(WidgetTester tester, GameState state) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ServicesScope(
          services: AppServices(),
          child: GameScope(
            state: state,
            child: MaterialApp(
              theme: AppPalette.of(
                DesignTheme.terminal,
                AccentChoice.standard,
              ).toTheme(),
              home: BannerFrame(
                child: ProgramEditScreen(file: state.files.single),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    /// The multipliers under the number of [row].
    List<String> texts(WidgetTester tester, int row) {
      final found = find.descendant(
        of: find.byKey(Key('boost-$row')),
        matching: find.byType(Text),
      );
      final [number, ...times] = [
        for (final text in tester.widgetList<Text>(found)) text.data!,
      ];
      expect(number, '0${row + 1}');
      return times;
    }

    testWidgets('icons and multipliers show, and hide for good', (
      tester,
    ) async {
      const blocks = [
        BlockType.boost,
        BlockType.boost,
        BlockType.chain,
        BlockType.meteor,
      ];
      final state = GameState(inventory: blocks, files: []);
      final file = state.createFile();
      for (final b in blocks) {
        state.addBlock(file, b);
      }
      await open(tester, state);
      final each = BlockType.boost.powerBonusAt(0);
      expect(texts(tester, 0), [timesNumber(1 + each)]);
      expect(texts(tester, 1), [timesNumber(1 + 2 * each)]);
      expect(texts(tester, 2), ['×2']);
      expect(texts(tester, 3), [timesNumber(1 + 2 * each), '×2']);

      await tester.tap(find.byKey(const Key('boost-totals')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('boost-0')), findsNothing);

      final later = GameState(files: [])..restore(state.toJson());
      expect(later.boostTotalsOn, isFalse);
      await open(tester, later);
      expect(find.byKey(const Key('boost-3')), findsNothing);
      await tester.tap(find.byKey(const Key('boost-totals')));
      await tester.pumpAndSettle();
      expect(texts(tester, 2), ['×2']);
    });

    GameState withBoosts() {
      const blocks = [BlockType.boost, BlockType.chain, BlockType.meteor];
      final state = GameState(inventory: blocks, files: []);
      final file = state.createFile();
      for (final b in blocks) {
        state.addBlock(file, b);
      }
      return state;
    }

    /// The text to the right of [icon] in the legend.
    void expectLine(WidgetTester tester, IconData icon, String text) {
      final legend = find.byType(BoostLegend);
      Finder inside(Finder f) => find.descendant(of: legend, matching: f);
      expect(
        tester.getCenter(inside(find.text(text))).dy,
        closeTo(tester.getCenter(inside(find.byIcon(icon))).dy, 3),
        reason: text,
      );
    }

    testWidgets('a tap on the multipliers tells what the icons mean', (
      tester,
    ) async {
      await open(tester, withBoosts());
      await tester.tap(find.byKey(const Key('boost-2')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('boost-legend')), findsOneWidget);
      expect(find.byKey(const Key('block-detail')), findsNothing);
      expect(find.text('この攻撃にかかる倍率'), findsOneWidget);
      for (final (stat, times) in [
        (BoostStat.power, timesNumber(1 + BlockType.boost.powerBonusAt(0))),
        (BoostStat.hits, '×2'),
        (BoostStat.speed, '×1'),
      ]) {
        expectLine(tester, stat.icon, stat.label);
        final line = find
            .ancestor(
              of: find.descendant(
                of: find.byType(BoostLegend),
                matching: find.text(stat.label),
              ),
              matching: find.byType(Row),
            )
            .first;
        expect(
          find.descendant(of: line, matching: find.text(times)),
          findsOneWidget,
          reason: stat.label,
        );
      }
      expectLine(tester, Icons.refresh, '前の周の残りを含む');
      await tester.tap(find.text('閉じる'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('boost-legend')), findsNothing);

      // The chip next to it still shows its own description.
      await tester.tap(find.byKey(const Key('placed-2')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('block-detail')), findsOneWidget);
    });

    testWidgets('the button next to 倍率 tells it too, also while hidden', (
      tester,
    ) async {
      final state = withBoosts();
      await open(tester, state);
      final info = find.byKey(const Key('boost-info'));
      final toggle = find.byKey(const Key('boost-totals'));
      expect(
        tester.getRect(info).left,
        greaterThan(tester.getRect(toggle).right),
      );
      expect(tester.getCenter(info).dy, tester.getCenter(toggle).dy);
      await tester.tap(info);
      await tester.pumpAndSettle();
      for (final stat in BoostStat.values) {
        expectLine(tester, stat.icon, stat.label);
      }
      // About no row in particular, so without numbers.
      expect(
        find.descendant(
          of: find.byType(BoostLegend),
          matching: find.textContaining('×'),
        ),
        findsNothing,
      );
      await tester.tap(find.text('閉じる'));
      await tester.pumpAndSettle();
      expect(find.byType(BoostLegend), findsNothing);

      state.setBoostTotalsOn(false);
      await tester.pumpAndSettle();
      await tester.tap(info);
      await tester.pumpAndSettle();
      expect(find.byType(BoostLegend), findsOneWidget);
    });

    testWidgets('the help shows the icons too', (tester) async {
      await open(tester, withBoosts());
      await tester.tap(find.byTooltip('ヘルプ'));
      await tester.pumpAndSettle();
      while (find.text('次へ').evaluate().isNotEmpty &&
          find.byType(BoostLegend).evaluate().isEmpty) {
        await tester.tap(find.text('次へ'));
        await tester.pumpAndSettle();
      }
      expect(find.text('次の攻撃の倍率'), findsOneWidget);
      for (final stat in BoostStat.values) {
        expectLine(tester, stat.icon, stat.label);
      }
    });
  });
}
