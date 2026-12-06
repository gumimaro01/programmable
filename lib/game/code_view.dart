import '../battle/blocks.dart';

/// Builds the "通常表示" (code view) of a program file: a game-original
/// pseudo language so the file looks like a real program.
List<String> programSource(String fileName, List<BlockType> blocks) {
  final lines = <String>['// $fileName', 'main() {', '  while (true) {'];
  if (blocks.isEmpty) lines.add('    // 空のファイル');
  for (final b in blocks) {
    lines.add('    ${_statement(b)}');
  }
  lines
    ..add('  }')
    ..add('}');
  return lines;
}

String _statement(BlockType b) => switch (b) {
  BlockType.normalAttack => 'attack(${b.power});',
  BlockType.heavyAttack => 'heavy(${b.power});',
  BlockType.boost => 'boost.next();',
  BlockType.clockUp => 'clock.up();',
  BlockType.loop => 'repeat(prev);',
};
