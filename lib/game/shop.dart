import '../battle/hardware.dart';

/// A hardware upgrade sold in the parts shop (ハードウェアショップ).
///
/// All prices, hard costs and effects are PLACEHOLDERS until the spec
/// gives real numbers.
class ShopItem {
  const ShopItem({
    required this.id,
    required this.label,
    required this.detail,
    required this.price,
    required this.hardCostDelta,
    this.hardCostLimitDelta = 0,
    required this.apply,
  });

  final String id;
  final String label;
  final String detail;
  final int price;

  /// Change to the hard (motherboard) cost used by this upgrade.
  final int hardCostDelta;

  /// Change to the hard cost limit (only the motherboard upgrade).
  final int hardCostLimitDelta;
  final Hardware Function(Hardware) apply;
}

Hardware _with(Hardware h, {double? cpu, List<double>? ram, int? ssd}) =>
    Hardware(
      cpuSpeed: cpu ?? h.cpuSpeed,
      ramGb: ram ?? h.ramGb,
      ssdSlots: ssd ?? h.ssdSlots,
    );

final shopItems = <ShopItem>[
  ShopItem(
    id: 'hard_lv2',
    label: 'HARD Lv2',
    detail: 'コスト上限 +4',
    price: 3000,
    hardCostDelta: 0,
    hardCostLimitDelta: 4,
    apply: (h) => h,
  ),
  ShopItem(
    id: 'cpu_1_2',
    label: 'CPU 1.2x',
    detail: '処理速度 1.0x → 1.2x',
    price: 1500,
    hardCostDelta: 1,
    apply: (h) => _with(h, cpu: 1.2),
  ),
  ShopItem(
    id: 'ssd_6',
    label: 'SSD 6個',
    detail: 'ファイルあたりのブロック数 4 → 6',
    price: 2000,
    hardCostDelta: 1,
    apply: (h) => _with(h, ssd: 6),
  ),
  ShopItem(
    id: 'ram_2gb',
    label: 'RAM 2GB 増設',
    detail: '同時に実行できるファイル +1（2GB）',
    price: 2500,
    hardCostDelta: 2,
    apply: (h) => _with(h, ram: [...h.ramGb, 2.0]),
  ),
];
