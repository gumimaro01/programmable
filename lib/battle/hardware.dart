/// Hardware loadout (ハードウェア構成). Only the parts the battle loop needs.
class Hardware {
  const Hardware({
    this.cpuSpeed = 1.0,
    this.ramGb = const [4.0],
    this.ssdBlocks = 4,
  });

  /// CPU processing speed multiplier. Initial 1.0x (spec).
  final double cpuSpeed;

  /// All installed sticks contribute to the single device program's budget.
  final List<double> ramGb;

  /// Max number of blocks in one program file. Initial: 4 (spec).
  final int ssdBlocks;

  int get ramCount => ramGb.length;

  /// Combined capacity of every RAM stick (e.g. 4GB + 1GB = 5GB).
  double get totalRamGb => ramGb.fold(0.0, (a, b) => a + b);

  static const initial = Hardware();
}
