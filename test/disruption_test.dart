// Boss disruption skills (妨害スキル, spec 4.3) and ファイアウォール.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/balance.dart';
import 'package:programmable/battle/battle_engine.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/battle/hardware.dart';
import 'package:programmable/battle/program.dart';
import 'package:programmable/ui/battle_screen.dart';

BattleEngine engine(
  List<List<BlockType>> files, {
  int startFloor = 1,
  List<int> levels = const [],
}) => BattleEngine(
  hardware: Hardware(ramGb: List.filled(files.length, 24), ssdBlocks: 10),
  files: [
    for (var i = 0; i < files.length; i++)
      ProgramFile('f$i.prg', files[i], levels: levels),
  ],
  startFloor: startFloor,
);

List<int> damages(List<BattleEvent> events) => [
  for (final e in events)
    if (e.damage > 0) e.damage,
];

bool has(List<BattleEvent> events, String text) =>
    events.any((e) => e.message.contains(text));

void main() {
  test('which skills each boss uses', () {
    expect(bossSkillsFor(9), isEmpty);
    expect(bossSkillsFor(10), [DisruptSkill.freeze]);
    expect(bossSkillsFor(20), [DisruptSkill.clockDown]);
    expect(bossSkillsFor(30), [DisruptSkill.corrupt]);
    expect(bossSkillsFor(40), [DisruptSkill.freeze]);
    expect(bossSkillsFor(100), [
      DisruptSkill.freeze,
      DisruptSkill.clockDown,
      DisruptSkill.corrupt,
    ]);
  });

  test('normal enemies use no skills', () {
    final e = engine([
      [BlockType.jab],
    ], startFloor: 11);
    expect(e.nextSkill, isNull);
    expect(e.nextSkillIn, isNull);
    final events = e.tick(10);
    expect(e.skillsUsed, 0);
    expect(has(events, 'フリーズ'), isFalse);
  });

  test('freeze stops every file for 2 seconds', () {
    final e = engine([
      [BlockType.jab],
    ], startFloor: 10);
    expect(e.nextSkill, DisruptSkill.freeze);
    expect(e.nextSkillIn, midBossFirstSkill);

    // 0.5s per block: 12 jabs in the first 6 seconds, then the freeze.
    var events = e.tick(midBossFirstSkill);
    expect(damages(events).length, 12);
    expect(has(events, '中ボスのフリーズ'), isTrue);
    expect(e.frozenLeft, freezeSeconds);

    events = e.tick(freezeSeconds);
    expect(damages(events), isEmpty);
    expect(e.frozenLeft, 0);

    events = e.tick(1);
    expect(damages(events).length, 2);
    expect(e.nextSkillIn, closeTo(midBossSkillInterval - 3, 1e-9));
  });

  test('clock-down slows every file by 40% for 6 seconds', () {
    final e = engine([
      [BlockType.jab],
    ], startFloor: 20);
    e.tick(midBossFirstSkill);
    expect(e.clockDownLeft, clockDownSeconds);
    expect(e.runners.single.rate, clockDownSpeedFactor);

    // 0.5s / 0.6 = 0.83s per block: 7 blocks finish in 6 seconds.
    var events = e.tick(clockDownSeconds);
    expect(damages(events).length, 7);
    expect(has(events, 'クロックダウン解除'), isTrue);
    expect(e.runners.single.rate, 1);

    // The 8th block was 20% done when the clock came back.
    events = e.tick(0.4);
    expect(damages(events).length, 1);
  });

  test('data corruption halves the strongest block for 5 seconds', () {
    final e = engine([
      [BlockType.heavyAttack, BlockType.jab],
    ], startFloor: 30);
    e.tick(midBossFirstSkill);
    expect(e.runners.single.corrupted, {0});
    expect(e.corruptLeft, corruptSeconds);

    var events = e.tick(1);
    expect(damages(events), [20, 10]);
    events = e.tick(corruptSeconds - 1);
    expect(has(events, 'データ破損から復旧'), isTrue);
    expect(e.runners.single.corrupted, isEmpty);
    events = e.tick(1);
    // The combo is past 20 hits by now: +2%.
    expect(e.combo, inInclusiveRange(20, 39));
    expect(damages(events), [41, 10]);
  });

  test('corruption picks the next strongest block on a second cast', () {
    final e = engine([
      [BlockType.jab, BlockType.heavyAttack, BlockType.normalAttack],
    ]);
    final r = e.runners.single;
    expect(r.corruptStrongest(), 1);
    expect(r.corruptStrongest(), 2);
    expect(r.corruptStrongest(), 0);
    expect(r.corruptStrongest(), isNull);
  });

  test('a loop re-running a corrupted block is corrupted too', () {
    final e = engine([
      [BlockType.heavyAttack, BlockType.loop],
    ], startFloor: 30);
    e.tick(midBossFirstSkill);
    expect(e.runners.single.corrupted, {0});
    final events = e.tick(1);
    expect(damages(events), [20, 20]);
  });

  group('firewall', () {
    test('adds a shield per run, up to 2', () {
      final e = engine([
        [BlockType.firewall, BlockType.jab],
      ]);
      var events = e.tick(0.5);
      expect(e.shields, 1);
      expect(has(events, 'シールド1'), isTrue);
      e.tick(1);
      expect(e.shields, 2);
      events = e.tick(1);
      expect(e.shields, 2);
      expect(has(events, 'シールドは最大'), isTrue);
    });

    test('fusion raises the shield cap from +2 on', () {
      expect(BlockType.firewall.shieldCapAt(0), 2);
      expect(BlockType.firewall.shieldCapAt(1), 2);
      expect(BlockType.firewall.shieldCapAt(2), 3);
      expect(BlockType.firewall.shieldCapAt(5), 4);
      expect(BlockType.firewall.shieldCapAt(10), 7);
    });

    test('a shield blocks a skill completely', () {
      final e = engine([
        [BlockType.firewall, BlockType.jab],
      ], startFloor: 10);
      final events = e.tick(midBossFirstSkill);
      expect(has(events, 'ファイアウォールで防いだ'), isTrue);
      expect(e.shields, 1);
      expect(e.frozenLeft, 0);
      expect(e.skillsUsed, 1);
    });

    test('firewall protects the device program', () {
      final e = engine([
        [BlockType.heavyAttack, BlockType.firewall],
      ], startFloor: 20);
      e.tick(midBossFirstSkill);
      expect(e.clockDownLeft, 0);
      for (final r in e.runners) {
        expect(r.rate, 1);
      }
    });

    test('shields and boss effects are gone on the next floor', () {
      final e = engine([
        [BlockType.firewall, BlockType.jab],
      ], startFloor: 9);
      e.tick(0.5);
      expect(e.shields, 1);
      e.enemyHp = 1;
      e.tick(0.5);
      expect(e.floor, 10);
      expect(e.shields, 0);
      expect(e.nextSkillIn, midBossFirstSkill);
    });

    test('a firewall does not use up MOD bonuses', () {
      final e = engine([
        [BlockType.boost, BlockType.firewall, BlockType.jab],
      ]);
      final events = e.tick(1.5);
      expect(damages(events), [20]);
    });
  });

  test('big bosses use freeze, clock-down and corruption in turn', () {
    final e = engine([
      [BlockType.jab],
    ], startFloor: 100);
    expect(e.nextSkillIn, bossFirstSkill);
    final used = <DisruptSkill>[];
    for (var i = 0; i < 4; i++) {
      used.add(e.nextSkill!);
      e.tick(e.nextSkillIn!);
    }
    expect(used, [
      DisruptSkill.freeze,
      DisruptSkill.clockDown,
      DisruptSkill.corrupt,
      DisruptSkill.freeze,
    ]);
    expect(e.skillsUsed, 4);
  });

  test('one big tick gives the same result as many small ones', () {
    final a = engine([
      [
        BlockType.boost,
        BlockType.heavyAttack,
        BlockType.jab,
        BlockType.firewall,
      ],
    ], startFloor: 100);
    final b = engine([
      [
        BlockType.boost,
        BlockType.heavyAttack,
        BlockType.jab,
        BlockType.firewall,
      ],
    ], startFloor: 100);
    final c = engine([
      [BlockType.boost, BlockType.heavyAttack, BlockType.jab],
    ], startFloor: 100);
    final d = engine([
      [BlockType.boost, BlockType.heavyAttack, BlockType.jab],
    ], startFloor: 100);
    a.tick(25);
    c.tick(25);
    for (var i = 0; i < 100; i++) {
      b.tick(0.25);
      d.tick(0.25);
    }
    expect(b.enemyHp, a.enemyHp);
    expect(b.shields, a.shields);
    expect(d.enemyHp, c.enemyHp);
    expect(d.skillsUsed, c.skillsUsed);
    // The firewall soaks the skills; without it the boss slows us down.
    expect(c.enemyHp, greaterThan(a.enemyHp));
  });

  testWidgets('the battle screen shows the next skill and shields', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: BattleScreen(
          hardware: Hardware(ramGb: [24], ssdBlocks: 10),
          files: [
            ProgramFile('t.prg', [BlockType.firewall, BlockType.jab]),
          ],
          startFloor: 10,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    final bar = find.byKey(const Key('disruption-bar'));
    expect(bar, findsOneWidget);
    expect(find.textContaining('次: フリーズ'), findsOneWidget);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.textContaining('シールド 1'), findsOneWidget);
  });
}
