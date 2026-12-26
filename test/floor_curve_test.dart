// Checks the enemy HP curve against these targets:
// - the best gear in the shop, running SSR-or-lower blocks fused to +5,
//   clears all 1000 floors,
// - from 990F, that build clears 1000F in about one minute,
// - the same build without fusion does not reach 1000F, and
// - the starting gear (通常攻撃 only, CPU 0.8x) stops at the 20F mid-boss,
//   and the next CPU (1.0x) gets past it,
// - on the fullest legal rig (1100W, 6 x 24GB RAM, 48 chips), LR/XR
//   chip-count builds at +0 still do not reach 1000F, and
// - the secret ZR chips at +0 clear 1000F about as fast as SSR +5 (strong,
//   but not a one-shot of every floor).
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/balance.dart';
import 'package:programmable/battle/battle_engine.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/battle/hardware.dart';
import 'package:programmable/battle/program.dart';
import 'package:programmable/game/parts.dart';

PartSpec shop(String id) => shopParts.firstWhere((p) => p.id == id);

/// A legal 34GB device whose single program exceeds either stick's capacity.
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
    rig.fit(rig.add(shop('ssd_16')), replacing: fitted(PartKind.ssd)),
    isNull,
  );
  expect(
    rig.fit(rig.add(shop('ram_24')), replacing: fitted(PartKind.ram)),
    isNull,
  );
  expect(rig.fit(rig.add(shop('ram_10'))), isNull);

  expect(rig.powerUsed, lessThanOrEqualTo(rig.powerLimit));
  return rig.hardware;
}

const build = [
  BlockType.compile,
  BlockType.inlineExpand,
  BlockType.duplex,
  BlockType.cache,
  BlockType.pipeline,
  BlockType.heavyCharge,
  BlockType.megaton,
  BlockType.doubleStrike,
  BlockType.minify,
  BlockType.split,
  BlockType.firewall,
  BlockType.threadSplit,
  BlockType.fullThrottle,
  BlockType.powerUp,
  BlockType.underclock,
  BlockType.precise,
];
ProgramFile leveled(String name, List<BlockType> blocks, int level) =>
    ProgramFile(name, blocks, levels: List.filled(blocks.length, level));

/// Fusion level the SSR build is tuned for.
const int targetLevel = 5;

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

/// The biggest legal rig: every slot filled with the top parts.
Hardware fullRig() {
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
    rig.fit(rig.add(shop('ram_24')), replacing: fitted(PartKind.ram)),
    isNull,
  );
  for (var i = 1; i < boardLevels.last.ramSlots; i++) {
    expect(rig.fit(rig.add(shop('ram_24'))), isNull);
  }
  expect(
    rig.fit(rig.add(shop('ssd_16')), replacing: fitted(PartKind.ssd)),
    isNull,
  );
  for (var i = 1; i < boardLevels.last.ssdSlots; i++) {
    expect(rig.fit(rig.add(shop('ssd_16'))), isNull);
  }
  expect(rig.powerUsed, lessThanOrEqualTo(rig.powerLimit));
  return rig.hardware;
}

List<BlockType> repeat(List<BlockType> unit, int n) => [
  for (var i = 0; i < n; i++) ...unit,
];

void main() {
  test('HP curve values', () {
    expect(enemyHpForFloor(1), 60);
    expect(enemyHpForFloor(10), 517);
    expect(enemyHpForFloor(20), 673);
    expect(enemyHpForFloor(90), 2221);
    expect(enemyHpForFloor(100), 6692);
    expect(enemyHpForFloor(995), 35504);
    expect(enemyHpForFloor(1000), 287484);
  });

  test('best gear is the expected loadout', () {
    final h = bestHardware();
    expect(h.cpuSpeed, 3.5);
    expect(h.ramGb, [24.0, 10.0]);
    expect(h.ssdBlocks, 16);
  });

  test('the build uses only SSR-or-lower blocks', () {
    for (final b in build) {
      expect(
        b.rarity.index,
        lessThanOrEqualTo(Rarity.ssr.index),
        reason: b.label,
      );
    }
  });

  test('SSR +5 clears all 1000 floors; 990F to 1000F takes about 60s', () {
    final h = bestHardware();
    final e = BattleEngine(
      hardware: h,
      files: [leveled('main.prg', build, targetLevel)],
    );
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
    expect(lastFloor, inInclusiveRange(15, 28));
  });

  test('the same SSR build without fusion does not reach 1000F', () {
    final h = bestHardware();
    final e = BattleEngine(hardware: h, files: [leveled('main.prg', build, 0)]);
    runAll(e);
    expect(e.state, BattleState.timeOver);
    expect(e.floor, lessThan(maxFloor));
  });

  test('replacing firewall with jab times out on the 1000F boss', () {
    final h = bestHardware();
    final files = [
      leveled('main.prg', [
        for (final b in build) b == BlockType.firewall ? BlockType.jab : b,
      ], targetLevel),
    ];
    final e = BattleEngine(hardware: h, files: files);
    runAll(e);
    expect(e.state, BattleState.timeOver);
    expect(e.floor, maxFloor);
  });

  test('starting gear stops at the 20F mid-boss', () {
    final e = BattleEngine(
      hardware: Hardware.initial,
      files: const [
        ProgramFile('main.prg', [
          BlockType.normalAttack,
          BlockType.normalAttack,
          BlockType.normalAttack,
        ]),
      ],
    );
    runAll(e);
    expect(e.state, BattleState.timeOver);
    expect(e.floor, 20);
  });

  test('CPU 1.0x with the starter program gets past 20F', () {
    final e = BattleEngine(
      hardware: const Hardware(cpuSpeed: 1.0),
      files: const [
        ProgramFile('main.prg', [BlockType.normalAttack]),
      ],
    );
    runAll(e);
    expect(e.floor, greaterThan(20));
  });

  test('the fullest rig is legal: 144GB RAM, 48 chips, CPU 3.5x', () {
    final h = fullRig();
    expect(h.totalRamGb, 144);
    expect(h.ssdBlocks, 48);
    expect(h.cpuSpeed, 3.5);
  });

  test(
    'LR/XR chip-count builds at +0 stop before 1000F on the fullest rig',
    () {
      final h = fullRig();
      for (final blocks in [
        [
          BlockType.fullThrottle,
          BlockType.firewall,
          ...repeat([BlockType.heavyCharge, BlockType.finale], 19),
          ...repeat([BlockType.jab], 8),
        ],
        [
          BlockType.fullThrottle,
          BlockType.firewall,
          ...repeat([BlockType.limitBreak, BlockType.grandFinale], 13),
          ...repeat([BlockType.jab], 18),
        ],
      ]) {
        final e = BattleEngine(
          hardware: h,
          files: [leveled('main.prg', blocks, 0)],
        );
        runAll(e);
        expect(e.state, BattleState.timeOver);
        expect(e.floor, lessThan(maxFloor));
      }
    },
  );

  test('secret ZR at +0 clears 1000F, 990F to 1000F takes 40-75s', () {
    final e = BattleEngine(
      hardware: fullRig(),
      files: [
        leveled('main.prg', [
          BlockType.firewall,
          ...repeat([BlockType.infinityCore, BlockType.singularity], 13),
          ...repeat([BlockType.jab], 20),
        ], 0),
      ],
    );
    final entered = runAll(e);
    expect(e.state, BattleState.cleared);
    expect(e.totalTime - entered[990]!, inInclusiveRange(40, 75));
  });
}
