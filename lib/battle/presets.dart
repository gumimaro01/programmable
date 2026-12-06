import 'blocks.dart';
import 'program.dart';

/// Sample program files for the prototype. All fit the initial hardware
/// (SSD 4 blocks, RAM 4GB).
const presetPrograms = <ProgramFile>[
  ProgramFile('basic.prg', [
    BlockType.normalAttack,
    BlockType.normalAttack,
    BlockType.heavyAttack,
  ]),
  ProgramFile('boost_heavy.prg', [BlockType.boost, BlockType.heavyAttack]),
  ProgramFile('loop_attack.prg', [
    BlockType.normalAttack,
    BlockType.loop,
    BlockType.normalAttack,
  ]),
  ProgramFile('clock_heavy.prg', [
    BlockType.clockUp,
    BlockType.heavyAttack,
    BlockType.normalAttack,
  ]),
];
