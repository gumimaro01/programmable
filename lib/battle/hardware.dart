/// Hardware loadout (ハードウェア構成). Only the parts the battle loop needs.
class Hardware {
  const Hardware({
    this.cpuSpeed = 1.0,
    this.ramGb = const [4.0],
    this.ssdBlocks = 4,
  });

  /// CPU processing speed multiplier. Initial 1.0x (spec).
  final double cpuSpeed;

  /// One entry per RAM stick. Each stick runs one program file and its
  /// capacity (GB) caps that file's total block cost. Initial: 1 x 4GB (spec).
  final List<double> ramGb;

  /// Max number of blocks in one program file. Initial: 4 (spec).
  final int ssdBlocks;

  int get ramCount => ramGb.length;

  static const initial = Hardware();
}
