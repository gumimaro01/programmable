import '../battle/blocks.dart';

/// Lines shown above the block statements in the "通常表示" (code view).
List<String> programHeader(String fileName) => [
  '// $fileName',
  'main() {',
  '  while (true) {',
];

/// Lines shown below the block statements in the code view.
const programFooter = ['  }', '}'];

/// Line shown inside the loop when the file has no blocks.
const emptyProgramLine = '    // 空のファイル';

/// One indented statement line for [b] in the code view.
String programStatement(BlockType b) => '    ${_statement(b)}';

/// Builds the "通常表示" (code view) of a program file: a game-original
/// pseudo language so the file looks like a real program.
List<String> programSource(String fileName, List<BlockType> blocks) => [
  ...programHeader(fileName),
  if (blocks.isEmpty) emptyProgramLine,
  for (final b in blocks) programStatement(b),
  ...programFooter,
];

String _statement(BlockType b) => switch (b) {
  BlockType.normalAttack => 'attack(${b.power});',
  BlockType.heavyAttack => 'heavy(${b.power});',
  BlockType.boost => 'boost.next();',
  BlockType.clockUp => 'clock.up();',
  BlockType.loop => 'repeat(prev);',
};
