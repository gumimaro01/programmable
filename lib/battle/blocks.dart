/// Code block definitions (コードブロック).
///
/// Values come from the Notion spec where it gives them. Anything marked
/// `PLACEHOLDER` is not in the spec yet and should be tuned later.
enum BlockCategory {
  attack('攻撃'),
  special('必殺'),
  mod('特殊');

  const BlockCategory(this.label);
  final String label;
}

enum BlockType {
  /// 通常攻撃: power 15, cost 1GB (spec).
  normalAttack(
    label: '通常攻撃',
    category: BlockCategory.attack,
    power: 15,
    weight: 1,
    costGb: 1,
  ),

  /// 重撃: power 40, weight 2 = processing time x2, cost 2GB (spec).
  heavyAttack(
    label: '重撃',
    category: BlockCategory.attack,
    power: 40,
    weight: 2,
    costGb: 2,
  ),

  /// 増幅: next block's attack power x2, cost 2GB (spec).
  /// Weight 1 is a PLACEHOLDER.
  boost(
    label: '増幅',
    category: BlockCategory.mod,
    power: 0,
    weight: 1,
    costGb: 2,
  ),

  /// クロックアップ: next block's processing speed +30% (spec).
  /// Cost 1GB and weight 1 are PLACEHOLDERS (spec gives no cost).
  clockUp(
    label: 'クロックアップ',
    category: BlockCategory.mod,
    power: 0,
    weight: 1,
    costGb: 1,
  ),

  /// ループ: re-runs the previous block, cost 2GB (spec).
  /// The loop's own processing time equals the re-run block's time
  /// (PLACEHOLDER interpretation).
  loop(
    label: 'ループ',
    category: BlockCategory.mod,
    power: 0,
    weight: 1,
    costGb: 2,
  );

  const BlockType({
    required this.label,
    required this.category,
    required this.power,
    required this.weight,
    required this.costGb,
  });

  final String label;
  final BlockCategory category;
  final int power;
  final double weight;
  final double costGb;

  bool get isAttack => power > 0;
}

/// Multiplier applied by 増幅 to the next block's power (spec: x2).
const double boostMultiplier = 2.0;

/// Speed bonus applied by クロックアップ to the next block (spec: +30%).
const double clockUpSpeedBonus = 0.30;
