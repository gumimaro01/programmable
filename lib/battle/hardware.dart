/// Hardware loadout (ハードウェア構成). Only the parts the battle loop needs.
class Hardware {
  const Hardware({
    this.cpuSpeed = 1.0,
    this.ramGb = const [4.0],
    this.ssdBlocks = 4,
    this.gpuPower = 1.0,
  });

  /// CPU processing speed multiplier. The starter CPU is 0.8x.
  final double cpuSpeed;

  /// All installed sticks contribute to the single device program's budget.
  final List<double> ramGb;

  /// Max number of blocks in one program file. Initial: 4 (spec).
  final int ssdBlocks;

  /// GPU: every hit deals x[gpuPower]. 1 without a GPU.
  final double gpuPower;

  int get ramCount => ramGb.length;

  /// Combined capacity of every RAM stick (e.g. 4GB + 1GB = 5GB).
  double get totalRamGb => ramGb.fold(0.0, (a, b) => a + b);

  /// The starting gear: CPU 0.8x (VORTEX Mrk-1), RAM 4GB, SSD 4 chips.
  static const initial = Hardware(cpuSpeed: 0.8);
}
