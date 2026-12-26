import 'balance.dart';
import 'battle_engine.dart';
import 'hardware.dart';
import 'program.dart';

/// Estimated damage per second of [file] run alone at [cpuSpeed]: the
/// damage it deals over one full floor timer ([floorTimeLimit]) on a normal
/// floor, divided by that time. Runs the real [BattleEngine] against an
/// enemy that cannot die and sits at half HP, so HP-dependent effects
/// (先制 / 処刑-type blocks) do not kick in. [ramSticks] is the number of
/// fitted RAM sticks, [gpuPower] the GPU's multiplier. 0 for an empty file.
double estimateDps(
  ProgramFile file, {
  double cpuSpeed = 1.0,
  int ramSticks = 1,
  double gpuPower = 1.0,
}) {
  if (file.blocks.isEmpty) return 0;
  final engine = BattleEngine(
    hardware: Hardware(
      cpuSpeed: cpuSpeed,
      // Same capacity split over [ramSticks] sticks (並列攻撃 counts them).
      ramGb: List.filled(
        ramSticks < 1 ? 1 : ramSticks,
        (file.totalCostGb + 1) / (ramSticks < 1 ? 1 : ramSticks),
      ),
      ssdBlocks: file.blocks.length,
      gpuPower: gpuPower,
    ),
    files: [file],
  );
  const hp = 1000000000000;
  engine
    ..enemyMaxHp = hp
    ..enemyHp = hp ~/ 2;
  var total = 0;
  for (final e in engine.tick(floorTimeLimit)) {
    total += e.damage;
  }
  return total / floorTimeLimit;
}
