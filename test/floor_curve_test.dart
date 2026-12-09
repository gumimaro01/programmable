// Checks the enemy HP curve against these targets:
// - the best gear in the shop, running SSR-or-lower blocks fused to +5,
//   clears all 1000 floors,
// - from 990F, that build clears 1000F in about one minute,
// - the same build without fusion does not reach 1000F, and
// - the starting gear stops at the 100F boss.
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/balance.dart';
import 'package:programmable/battle/battle_engine.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/battle/hardware.dart';
import 'package:programmable/battle/program.dart';
import 'package:programmable/game/parts.dart';

PartSpec shop(String id) => shopParts.firstWhere((p) => p.id == id);

/// Best loadout the shop sells today: Lv5 board, 380W power supply, CPU 3.5x,
/// SSD 9 and
/// RAM 24GB + 10GB + 6GB. Found with tool/balance_search.dart: with the
/// 24GB stick, three big sticks beat six small ones. Built through
/// [Rig.fit] so it stays legal.
Hardware bestHardware() {
  final rig = Rig(boardIndex: boardLevels.length - 1);
  OwnedPart fitted(PartKind k) => rig.fitted(k).first;
  expect(
    rig.fit(rig.add(shop('psu_380')), replacing: fitted(PartKind.psu)),
    isNull,
  );
  expect(
    rig.fit(rig.add(shop('cpu_3_5')), replacing: fitted(PartKind.cpu)),
    isNull,
  );
  expect(
    rig.fit(rig.add(shop('ssd_9')), replacing: fitted(PartKind.ssd)),
    isNull,
  );
  expect(
    rig.fit(rig.add(shop('ram_24')), replacing: fitted(PartKind.ram)),
    isNull,
  );
  expect(rig.fit(rig.add(shop('ram_10'))), isNull);
  expect(rig.fit(rig.add(shop('ram_6'))), isNull);
  expect(rig.powerUsed, lessThanOrEqualTo(rig.powerLimit));
  return rig.hardware;
}

/// Strongest files of SSR-or-lower blocks for each RAM size, found by
/// `tool/balance_search.dart files <gb> 9 --max=ssr --level=5` (the 6GB
/// file was then swapped for a ファイアウォール file by hand).
const bigBlocks = [
  BlockType.fullThrottle,
  BlockType.heavyCharge,
  BlockType.pipeline,
  BlockType.backtrack,
  BlockType.pipeline,
  BlockType.loop,
  BlockType.chain,
  BlockType.heavyCharge,
  BlockType.megaton,
];
const midBlocks = [
  BlockType.heavyCharge,
  BlockType.pipeline,
  BlockType.megaton,
];

/// The 6GB stick runs the shield file: big bosses use disruption skills, and
/// without a ファイアウォール the build times out on the 1000F boss.
const smallBlocks = [
  BlockType.firewall,
  BlockType.boost,
  BlockType.heavyAttack,
];

ProgramFile leveled(String name, List<BlockType> blocks, int level) =>
    ProgramFile(name, blocks, levels: List.filled(blocks.length, level));

/// Fusion level the SSR build is tuned for.
const int targetLevel = 5;

/// The SSR build with every block at fusion [level].
List<ProgramFile> bestFiles(Hardware h, {int level = targetLevel}) => [
  for (final gb in h.ramGb)
    gb >= 24
        ? leveled('big.prg', bigBlocks, level)
        : gb >= 10
        ? leveled('mid.prg', midBlocks, level)
        : leveled('small.prg', smallBlocks, level),
];

/// Runs until the battle ends. Returns the total time when each floor was
/// entered, by floor. Floors cleared within one tick share its end time.
Map<int, double> runAll(BattleEngine e) {
  final entered = <int, double>{1: 0};
  while (e.state == BattleState.running) {
    e.tick(0.25);
    for (var f = entered.length + 1; f <= e.floor; f++) {
      entered[f] = e.totalTime;
    }
  }
  return entered;
}

void main() {
  test('HP curve values', () {
    expect(enemyHpForFloor(1), 60);
    expect(enemyHpForFloor(10), 247);
    expect(enemyHpForFloor(90), 1919);
    expect(enemyHpForFloor(100), 5884);
    expect(enemyHpForFloor(995), 35305);
    expect(enemyHpForFloor(1000), 285884);
  });

  test('best gear is the expected loadout', () {
    final h = bestHardware();
    expect(h.cpuSpeed, 3.5);
    expect(h.ramGb, [24.0, 10.0, 6.0]);
    expect(h.ssdBlocks, 9);
  });

  test('the build uses only SSR-or-lower blocks', () {
    for (final b in [...bigBlocks, ...midBlocks, ...smallBlocks]) {
      expect(
        b.rarity.index,
        lessThanOrEqualTo(Rarity.ssr.index),
        reason: b.label,
      );
    }
  });

  test('SSR +5 clears all 1000 floors; 990F to 1000F takes about 60s', () {
    final h = bestHardware();
    final e = BattleEngine(hardware: h, files: bestFiles(h));
    final entered = runAll(e);

    expect(e.state, BattleState.cleared);
    expect(e.floorsCleared, maxFloor);

    // Every floor is cleared within the per-floor limit.
    var slowest = 0.0;
    for (var f = 1; f < maxFloor; f++) {
      final t = entered[f + 1]! - entered[f]!;
      if (t > slowest) slowest = t;
    }
    final lastFloor = e.totalTime - entered[maxFloor]!;
    if (lastFloor > slowest) slowest = lastFloor;
    expect(slowest, lessThan(floorTimeLimit));

    // Measured inside the full run.
    final from990 = e.totalTime - entered[990]!;
    expect(from990, inInclusiveRange(55, 65));
    // The final boss is the hardest floor but still fits in the limit.
    expect(lastFloor, inInclusiveRange(20, 28));
  });

  test('the same SSR build without fusion does not reach 1000F', () {
    final h = bestHardware();
    final e = BattleEngine(hardware: h, files: bestFiles(h, level: 0));
    runAll(e);
    expect(e.state, BattleState.timeOver);
    expect(e.floor, lessThan(maxFloor));
  });

  test('without a firewall the same build times out on the 1000F boss', () {
    final h = bestHardware();
    final files = [
      for (final f in bestFiles(h))
        f.name == 'small.prg'
            ? leveled('small.prg', const [BlockType.meteor], targetLevel)
            : f,
    ];
    final e = BattleEngine(hardware: h, files: files);
    runAll(e);
    expect(e.state, BattleState.timeOver);
    expect(e.floor, maxFloor);
  });

  test('starting gear stops at the 100F boss', () {
    final e = BattleEngine(
      hardware: Hardware.initial,
      files: const [
        ProgramFile('start.prg', [BlockType.boost, BlockType.heavyAttack]),
      ],
    );
    runAll(e);
    expect(e.state, BattleState.timeOver);
    expect(e.floor, 100);
  });
}
