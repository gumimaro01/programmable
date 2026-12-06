import 'blocks.dart';

/// A program file (プログラムファイル / deck): blocks run top to bottom, then loop.
class ProgramFile {
  const ProgramFile(this.name, this.blocks);

  final String name;
  final List<BlockType> blocks;

  double get totalCostGb => blocks.fold(0.0, (sum, b) => sum + b.costGb);

  /// Returns human-readable problems, or an empty list if the file can run
  /// with the given SSD slot count and RAM capacity.
  List<String> validate({required int ssdSlots, required double ramGb}) {
    final errors = <String>[];
    if (blocks.isEmpty) errors.add('ブロックがありません');
    if (blocks.length > ssdSlots) {
      errors.add('SSD超過: ${blocks.length}/$ssdSlots個');
    }
    if (totalCostGb > ramGb + 1e-9) {
      errors.add('RAM超過: ${_gb(totalCostGb)}/${_gb(ramGb)}GB');
    }
    return errors;
  }

  static String _gb(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
}
