import 'blocks.dart';
import '../l10n/l10n.dart';

/// A program file (プログラムファイル / deck): blocks run top to bottom, then loop.
class ProgramFile {
  const ProgramFile(this.name, this.blocks, {this.levels = const []});

  final String name;
  final List<BlockType> blocks;

  /// Fusion level (強化値, +0 to +[endlessBlockLevel]) of each block, by
  /// position. Missing entries are +0.
  final List<int> levels;

  /// Fusion level of the block at [i].
  int levelAt(int i) =>
      i < levels.length ? levels[i].clamp(0, endlessBlockLevel) : 0;

  /// The row whose block runs at [i]: a loop runs the one
  /// [BlockType.ticks] places before it again (ループ: 1, バックトラック: 2),
  /// around the end of the file. Null if that is a loop as well.
  int? effectiveIndex(int i) {
    if (!blocks[i].isLoop) return i;
    final back = blocks[i].ticks < 1 ? 1 : blocks[i].ticks;
    final at = (i - back) % blocks.length;
    return blocks[at].isLoop ? null : at;
  }

  double get totalCostGb => blocks.fold(0.0, (sum, b) => sum + b.costGb);

  /// Returns human-readable problems, or an empty list if the file can run
  /// with the given SSD slot count and RAM capacity.
  List<String> validate({required int ssdBlocks, required double ramGb}) {
    final errors = <String>[];
    if (blocks.isEmpty) errors.add(tr('チップがありません', 'No chips'));
    if (blocks.length > ssdBlocks) {
      errors.add(
        tr(
          'SSD容量超過: ${blocks.length}/$ssdBlocksチップ',
          'Over SSD capacity: ${blocks.length}/$ssdBlocks chips',
        ),
      );
    }
    if (totalCostGb > ramGb + 1e-9) {
      errors.add(
        tr(
          'RAM超過: ${_gb(totalCostGb)}/${_gb(ramGb)}GB',
          'Over RAM: ${_gb(totalCostGb)}/${_gb(ramGb)}GB',
        ),
      );
    }
    return errors;
  }

  static String _gb(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
}
