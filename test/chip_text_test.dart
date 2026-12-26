// What a chip's text promises is what happens in battle. The numbers in the
// texts are compared with real runs at several fusion levels.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/balance.dart';
import 'package:programmable/battle/battle_engine.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/battle/hardware.dart';
import 'package:programmable/battle/program.dart';
import 'package:programmable/game/catalog.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/l10n/l10n.dart';
import 'package:programmable/services/services.dart';
import 'package:programmable/ui/home_shell.dart';
import 'package:programmable/ui/program_edit_screen.dart';
import 'package:programmable/ui/theme.dart';
import 'package:programmable/ui/widgets.dart';

const levels = [0, 1, 5, maxBlockLevel];

/// All of the text of [b]: what it does, then the finer points (詳細説明).
String fullText(BlockType b, [int level = 0]) =>
    [blockDescription(b, level), ...blockDetails(b, level)].join('\n');

/// The number after [before] in the Japanese text of [b].
double promisedAmount(BlockType b, int level, String before) {
  final text = fullText(b, level);
  final m = RegExp('${RegExp.escape(before)}([\\d.]+)').firstMatch(text);
  expect(m, isNotNull, reason: '「$before」 in $text');
  return double.parse(m!.group(1)!);
}

int promised(BlockType b, int level, String before) =>
    promisedAmount(b, level, before).toInt();

/// A battle on an enemy that does not fall, with [b] at [level] and the rest
/// of the program at +0.
BattleEngine battle(
  List<BlockType> program,
  BlockType b,
  int level, {
  int ramSticks = 1,
}) {
  final e = BattleEngine(
    hardware: Hardware(
      ramGb: List.filled(ramSticks, 500),
      ssdBlocks: program.length,
    ),
    files: [
      ProgramFile(
        'f',
        program,
        levels: [for (final x in program) x == b ? level : 0],
      ),
    ],
    startFloor: 41,
  );
  e.enemyMaxHp = 100000000;
  // Below every "HP or more" and above every "HP or less" condition.
  e.enemyHp = 60000000;
  return e;
}

List<int> damages(List<BattleEvent> events) => [
  for (final e in events)
    if (e.damage > 0) e.damage,
];

/// Damage of the first volley of [b] with [combo] hits before it.
int withCombo(BlockType b, int level, int combo) =>
    damages((battle([b], b, level)..combo = combo).tick(.5)).single;

Iterable<BlockType> withEffect(BlockEffect effect) =>
    BlockType.values.where((b) => b.effect == effect);

final comboPowered = [
  ...withEffect(BlockEffect.combo),
  ...withEffect(BlockEffect.comboSpend),
];

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final font = rootBundle.load('assets/fonts/MPLUS1Code-Regular.ttf');
    await (FontLoader(appFont)..addFont(font)).load();
  });
  tearDown(() => appLanguage = AppLanguage.ja);

  test('the plain power and number of hits are the ones in battle', () {
    for (final b in BlockType.values.where((b) => b.isAction)) {
      if (b.effect == BlockEffect.virus || b.effect == BlockEffect.overflow) {
        continue;
      }
      for (final level in levels) {
        // Not the first hit of the floor, on a normal enemy at 60% HP, in the
        // middle of the time limit, in a program with more chips.
        final e = battle([BlockType.jab, b, BlockType.jab], b, level);
        final volley = e.tick(1).where((x) => x.damage > 0).last;
        final one = switch (b.effect) {
          BlockEffect.finale => b.powerAt(level) * 3,
          // The hit of the jab.
          BlockEffect.combo || BlockEffect.comboSpend =>
            b.powerAt(level) + b.perUnitAt(level).round(),
          BlockEffect.floorScale => b.powerAt(level) + 41 ~/ b.perUnit,
          BlockEffect.mobHunter => (b.powerAt(level) * b.mul).round(),
          BlockEffect.execute when b.threshold > .59 =>
            (b.powerAt(level) * b.mul).round(),
          BlockEffect.opener when b.threshold < .6 =>
            (b.powerAt(level) * b.mul).round(),
          _ => b.powerAt(level),
        };
        expect(volley.hits, b.hits, reason: b.label);
        expect(
          volley.damage,
          [
            for (var i = 0; i < b.hits; i++)
              (one * b.hitFactor(i) * (1 + comboBonusFor(1 + i))).round(),
          ].reduce((a, d) => a + d),
          reason: '${b.label} +$level',
        );
        expect(
          blockDescription(b, level),
          allOf(contains('威力${b.powerAt(level)}'), contains('${b.hits}回ヒット')),
        );
      }
    }
  });

  test('damage over time adds up to the total in the text', () {
    for (final b in withEffect(BlockEffect.virus)) {
      for (final level in levels) {
        final e = battle(
          [b, for (var i = 0; i < 39; i++) BlockType.firewall],
          b,
          level,
        );
        final hits = damages(e.tick(19));
        final text = b.ticks == 1 ? '威力' : '合計';
        expect(
          hits.fold(0, (a, d) => a + d),
          promised(b, level, text),
          reason: '${b.label} +$level',
        );
        expect(hits, hasLength(b.ticks));
      }
    }
  });

  test('the examples in the texts are what the chip deals', () {
    for (final level in levels) {
      for (final b in withEffect(BlockEffect.finale)) {
        final e = battle(
          [b, for (var i = 0; i < 9; i++) BlockType.jab],
          b,
          level,
        );
        expect(damages(e.tick(.5)), [promised(b, level, '10枚なら威力')]);
      }
      for (final b in withEffect(BlockEffect.parallel)) {
        final e = battle([b], b, level, ramSticks: 4);
        expect(damages(e.tick(.5)), [promised(b, level, '4枚なら威力')]);
      }
      for (final b in withEffect(BlockEffect.overflow)) {
        final e = battle([b], b, level)..timeLeft = 30.5;
        expect(damages(e.tick(.5)), [promised(b, level, '残り30秒なら威力')]);
      }
      for (final b in withEffect(BlockEffect.floorScale)) {
        final e = battle([b], b, level)..floor = 1000;
        expect(damages(e.tick(.5)), [promised(b, level, 'B1000で威力')]);
      }
      for (final b in withEffect(BlockEffect.stack)) {
        final e = battle([b], b, level);
        final hits = damages(e.tick(6));
        expect(hits.first, b.powerAt(level));
        expect(hits.last, promised(b, level, '最大'));
      }
      for (final b in BlockType.values.where((b) => b.extraHits > 0)) {
        int hits(BlockType attack, int copies) => battle(
          [...List.filled(copies, b), attack],
          b,
          level,
        ).tick(3).firstWhere((e) => e.damage > 0).hits;
        expect(hits(BlockType.jab, 1), promised(b, level, 'チップなら'));
        final three = BlockType.values.firstWhere((t) => t.hits == 3);
        expect(hits(three, 1), promised(b, level, '3回なら'));
        for (final copies in [2, 3]) {
          expect(hits(BlockType.jab, copies), promised(b, level, '$copies枚で'));
        }
      }
    }
  });

  test('what the combo chips get out of it is in the texts', () {
    for (final level in levels) {
      for (final b in comboPowered) {
        final most = promised(b, level, 'コンボで最大の');
        final at = promised(b, level, '（');
        // The power of a hit is a whole number.
        expect(
          withCombo(b, level, 10),
          closeTo(
            b.powerAt(level) + 10 * promisedAmount(b, level, 'ごとに威力+'),
            1,
          ),
          reason: b.label,
        );
        for (final combo in [at, at * 3]) {
          // What was spent no longer raises the damage.
          final spent = b.effect == BlockEffect.comboSpend;
          expect(
            withCombo(b, level, combo),
            (most * (1 + comboBonusFor(spent ? 0 : combo))).round(),
            reason: '${b.label} +$level at $combo',
          );
        }
        expect(withCombo(b, level, at - 2), lessThan(withCombo(b, level, at)));
        expect(
          blockDescription(b, level).contains('コンボを使い切り'),
          b.effect == BlockEffect.comboSpend,
        );
      }
      for (final b in withEffect(BlockEffect.comboGate)) {
        final text = blockDescription(b, level);
        final m = RegExp(r'(\d+)コンボ以上なら威力(\d+)倍').firstMatch(text)!;
        final (at, mul) = (int.parse(m.group(1)!), int.parse(m.group(2)!));
        final power = b.powerAt(level);
        double one(int combo) => power * (1 + comboBonusFor(combo));
        expect(withCombo(b, level, at - 1), one(at - 1).round());
        expect(withCombo(b, level, at), (one(at) * mul).round());
      }
      for (final b in withEffect(BlockEffect.comboHits)) {
        final every = promised(b, level, '回ヒット。');
        final most = promised(b, level, 'ヒット数+1（最大+');
        int hits(int combo) =>
            (battle([b], b, level)..combo = combo).tick(.5).single.hits;
        expect(hits(every - 1), b.hits);
        expect(hits(every), b.hits + 1);
        expect(hits(every * most * 2), b.hits + most);
      }
    }
  });

  test('what the combo MODs do is in the texts', () {
    for (final level in levels) {
      for (final b in withEffect(BlockEffect.comboAdd)) {
        final e = battle([b], b, level)..tick(.5);
        expect(e.combo, promised(b, level, 'その場で+'), reason: b.label);
      }
      for (final b in withEffect(BlockEffect.comboKeep)) {
        final e = battle([b, BlockType.jab], b, level)
          ..combo = 999
          ..enemyHp = 1;
        e.tick(1);
        expect(e.floor, 42);
        expect(e.combo, promised(b, level, 'コンボの') * 10);
      }
      for (final b in withEffect(BlockEffect.comboDrive)) {
        final e = battle([b], b, level)..combo = 1000;
        e.tick(.5);
        expect(
          (e.comboBonus - 1) * 100,
          closeTo(promisedAmount(b, level, '割合+'), .06),
        );
        e.tick(10);
        expect(
          (e.comboBonus - 1) * 100,
          closeTo(promised(b, level, '最大+'), .06),
        );
      }
      for (final b in withEffect(BlockEffect.comboGain)) {
        final e = battle([b, BlockType.jab], b, level)..tick(20);
        final before = e.combo;
        e.tick(1);
        expect(e.combo - before, 1 + promised(b, level, '最大+'));
      }
      for (final b in withEffect(BlockEffect.comboCharge)) {
        int jab(int combo) => damages(
          (battle([b, BlockType.jab], b, level)..combo = combo).tick(1),
        ).single;
        final per = promisedAmount(b, level, 'コンボ1ごとに+');
        final most = promised(b, level, '最大+');
        final power = BlockType.jab.power;
        expect(jab(10), closeTo(power * (1 + per * 10 / 100), 1));
        expect(jab(1000), closeTo(power * (1 + most / 100) * 2, 1));
      }
      for (final b in withEffect(BlockEffect.comboFever)) {
        double speed(int combo) {
          final e = battle([b], b, level)..combo = combo;
          e.tick(.5);
          return e.runners.single.warmUp * 100;
        }

        final per = promisedAmount(b, level, '処理速度+');
        expect(speed(comboStep - 1), 0);
        expect(speed(comboStep), closeTo(per, .06));
        expect(speed(comboStep * 2 + 1), closeTo(per * 2, .12));
        expect(speed(9000), closeTo(promised(b, level, '最大+'), .6));
      }
    }
  });

  test('chips that fusion does not change say so', () {
    for (final b in BlockType.values) {
      final same =
          blockDescription(b) == blockDescription(b, maxBlockLevel) &&
          blockSummary(b) == blockSummary(b, maxBlockLevel);
      expect(b.growsWithLevel, !same, reason: b.label);
      for (final level in levels) {
        expect(
          blockDetails(b, level).contains('強化しても効果は変わらない'),
          same,
          reason: b.label,
        );
      }
    }
  });

  // Next to the multipliers (倍率) a row has less room.
  for (final boosted in [false, true]) {
    testWidgets('the short text fits into two lines of a program row'
        '${boosted ? ' with the multipliers' : ''}', (tester) async {
      tester.view.physicalSize = const Size(360, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final state = GameState(
        inventory: [BlockType.jab, BlockType.boost],
        files: [],
      );
      final f = state.createFile();
      state.addBlock(f, BlockType.jab);
      if (boosted) state.addBlock(f, BlockType.boost);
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
              home: BannerFrame(child: ProgramEditScreen(file: f)),
            ),
          ),
        ),
      );
      expect(
        find.byKey(const Key('boost-0')),
        boosted ? findsOneWidget : findsNothing,
      );
      final shown = find.descendant(
        of: find.byKey(const Key('slot-0')),
        matching: find.text(blockSummary(BlockType.jab)),
      );
      final style = DefaultTextStyle.of(tester.element(shown)).style
          .merge(tester.widget<Text>(shown).style);
      // It sits in an Expanded, so its box is as wide as a text can get.
      final width = tester.getSize(shown).width;
      expect(width, inInclusiveRange(80, 120));
      final long = <String>[];
      for (final language in AppLanguage.values) {
        appLanguage = language;
        for (final b in BlockType.values) {
          for (final level in levels) {
            final painter = TextPainter(
              text: TextSpan(text: blockSummary(b, level), style: style),
              maxLines: 2,
              textDirection: TextDirection.ltr,
            )..layout(maxWidth: width);
            if (painter.didExceedMaxLines) long.add(blockSummary(b, level));
            painter.dispose();
          }
        }
      }
      expect(long, isEmpty);
    });
  }

  testWidgets('the note next to the DPS is not cut off by the buttons', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final blocks = List.filled(4, BlockType.meteor);
    final state = GameState(inventory: blocks, files: []);
    final f = state.createFile();
    Future<void> expectWhole(String note) async {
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
              home: BannerFrame(child: ProgramEditScreen(file: f)),
            ),
          ),
        ),
      );
      final shown = find.text(note);
      final painter = TextPainter(
        text: TextSpan(
          text: note,
          style: DefaultTextStyle.of(tester.element(shown)).style
              .merge(tester.widget<Text>(shown).style),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      expect(painter.width, lessThanOrEqualTo(tester.getSize(shown).width));
      painter.dispose();
    }

    await expectWhole('通常の敵・30秒平均');
    for (final b in blocks) {
      state.addBlock(f, b);
    }
    expect(state.isOverRam(f), isTrue);
    await expectWhole('RAM超過で実行不可');
  });

  test('攻撃 in a Japanese description is always the kind of chip', () {
    for (final b in BlockType.values) {
      final text = fullText(b);
      expect(text, isNot(contains('必殺')), reason: b.label);
      expect(
        // 攻撃力× is what GPUs do.
        text.replaceAll('「攻撃」', '').replaceAll('攻撃力×', ''),
        isNot(contains('攻撃')),
        reason: b.label,
      );
    }
  });

  test('a description stays short; examples and rules are finer points', () {
    for (final b in BlockType.values) {
      for (final level in levels) {
        final text = blockDescription(b, level);
        expect(text.length, lessThanOrEqualTo(60), reason: text);
        for (final finer in ['枚なら', '秒なら', '全てのダメージ', '階層が変わると', '当たる（']) {
          expect(text, isNot(contains(finer)), reason: b.label);
        }
      }
      expect(blockDetails(b).toSet(), hasLength(blockDetails(b).length));
      if (b.hits > 1) {
        expect(blockDetails(b), contains(comboRule), reason: b.label);
      }
    }
  });

  testWidgets('詳細説明 shows and hides the finer points on every chip', (
    tester,
  ) async {
    final state = GameState(files: []);
    Future<void> show(BlockType b, GameState game) => tester.pumpWidget(
      GameScope(
        state: game,
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: BlockDetailBody(type: b, owned: 1, onClose: () {}),
            ),
          ),
        ),
      ),
    );
    Matcher shown(BlockType b, Matcher count) => everyElement(
      isA<String>().having((p) => find.text(p), 'on screen', count),
    );

    await show(BlockType.chain, state);
    expect(find.text(blockDescription(BlockType.chain)), findsOneWidget);
    expect(find.text('詳細説明'), findsOneWidget);
    expect(blockDetails(BlockType.chain), shown(BlockType.chain, findsNothing));

    await tester.tap(find.byKey(const Key('chip-details')));
    await tester.pumpAndSettle();
    expect(find.text('詳細説明を閉じる'), findsOneWidget);
    expect(
      blockDetails(BlockType.chain),
      shown(BlockType.chain, findsOneWidget),
    );

    // Open on the next chip too, also after a restart.
    final later = GameState(files: [])..restore(state.toJson());
    await show(BlockType.meteor, later);
    expect(
      blockDetails(BlockType.meteor),
      shown(BlockType.meteor, findsOneWidget),
    );
    await tester.tap(find.byKey(const Key('chip-details')));
    await tester.pumpAndSettle();
    expect(
      blockDetails(BlockType.meteor),
      shown(BlockType.meteor, findsNothing),
    );
    expect(later.chipDetailsOpen, isFalse);

    // Nothing to add, no button.
    expect(blockDetails(BlockType.normalAttack), isEmpty);
    await show(BlockType.normalAttack, later);
    expect(find.byKey(const Key('chip-details')), findsNothing);
  });
}
