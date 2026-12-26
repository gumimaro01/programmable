// What a chip's text promises is what happens in battle. The numbers in the
// texts are compared with real runs at several fusion levels.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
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

const levels = [0, 1, 5, maxBlockLevel];

/// The number after [before] in the Japanese text of [b].
int promised(BlockType b, int level, String before) {
  final text = blockDescription(b, level);
  final m = RegExp('${RegExp.escape(before)}(\\d+)').firstMatch(text);
  expect(m, isNotNull, reason: '「$before」 in $text');
  return int.parse(m!.group(1)!);
}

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

Iterable<BlockType> withEffect(BlockEffect effect) =>
    BlockType.values.where((b) => b.effect == effect);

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
        final hits = damages(e.tick(1)).skip(1).toList();
        final one = switch (b.effect) {
          BlockEffect.finale => b.powerAt(level) * 3,
          BlockEffect.combo => b.powerAt(level) * 2,
          BlockEffect.floorScale => b.powerAt(level) + 41 ~/ b.perUnit,
          BlockEffect.mobHunter => (b.powerAt(level) * b.mul).round(),
          BlockEffect.execute when b.threshold > .59 =>
            (b.powerAt(level) * b.mul).round(),
          BlockEffect.opener when b.threshold < .6 =>
            (b.powerAt(level) * b.mul).round(),
          _ => b.powerAt(level),
        };
        // The base is rounded once per hit, so allow for that.
        expect(hits, hasLength(b.hits));
        for (final (i, hit) in hits.indexed) {
          expect(
            hit,
            (one * b.hitFactor(i)).round(),
            reason: '${b.label} +$level, hit ${i + 1}',
          );
        }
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
      for (final b in withEffect(BlockEffect.combo)) {
        final e = battle(
          [for (var i = 0; i < 3; i++) BlockType.jab, b],
          b,
          level,
        );
        expect(damages(e.tick(2)).last, promised(b, level, '3回なら威力'));
      }
      for (final b in withEffect(BlockEffect.stack)) {
        final e = battle([b], b, level);
        final hits = damages(e.tick(6));
        expect(hits.first, b.powerAt(level));
        expect(hits.last, promised(b, level, '最大'));
      }
    }
  });

  test('a combo chip names every chip that sets its count back', () {
    final combos = withEffect(BlockEffect.combo).toList();
    expect(combos, hasLength(4));
    for (final a in combos) {
      for (final b in combos) {
        expect(blockDescription(a), contains(b.label));
        if (a == b) continue;
        // Two attacks, then the other combo chip: the count starts again.
        final e = battle([BlockType.jab, BlockType.jab, b, a], a, 0);
        expect(damages(e.tick(2)).last, a.power);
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
          blockDescription(b, level).contains('強化しても効果は変わらない'),
          same,
          reason: b.label,
        );
      }
    }
  });

  testWidgets('the short text fits into two lines of a program row', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final state = GameState(inventory: [BlockType.jab], files: []);
    final f = state.createFile();
    state.addBlock(f, BlockType.jab);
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

  test('攻撃 in a Japanese description is always the kind of chip', () {
    for (final b in BlockType.values) {
      final text = blockDescription(b);
      expect(text, isNot(contains('必殺')), reason: b.label);
      expect(
        text.replaceAll('「攻撃」', ''),
        isNot(contains('攻撃')),
        reason: b.label,
      );
    }
  });
}
