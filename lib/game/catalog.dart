import '../battle/blocks.dart';

export '../battle/blocks.dart' show Rarity;

/// Short tag shown on a block chip, matching the wireframe (ATK / SP / EX).
String blockTag(BlockType t) => switch (t.category) {
  BlockCategory.attack => 'ATK',
  BlockCategory.special => 'SP',
  BlockCategory.mod => 'MOD',
};

/// Rarity of each block. PLACEHOLDER: the spec does not assign rarities yet.
Rarity rarityOf(BlockType t) => t.rarity;

/// Block name with its fusion level, e.g. "重撃 +3" (no suffix at +0).
String blockName(BlockType t, int level) =>
    level > 0 ? '${t.label} +$level' : t.label;

/// One-line effect text for the code list detail panel.
String blockDescription(BlockType t) => t.desc;

String _n(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

/// Formats a GB value without a trailing ".0".
String gb(double v) => _n(v);

/// Where a chip's effect lands (効果範囲), shown on the chip list:
/// 敵1体, 敵・3回 (multi-hit: hits left after a kill go on to the next
/// enemy), 敵＋貫通, 敵・継続 (damage over time), 次の攻撃 (most MODs),
/// 直前のチップ / 2つ前のチップ (loops), このファイル, 制限時間, 全ファイル.
String blockRange(BlockType t) {
  if (t.isAction) {
    return switch (t.effect) {
      BlockEffect.virus => '敵・継続',
      BlockEffect.pierce => '敵＋貫通',
      _ when t.hits > 1 => '敵・${t.hits}回',
      _ => '敵1体',
    };
  }
  return switch (t.effect) {
    BlockEffect.loop => t.ticks <= 1 ? '直前のチップ' : '${t.ticks}つ前のチップ',
    BlockEffect.warmUp => 'このファイル',
    BlockEffect.timeExtend => '制限時間',
    BlockEffect.firewall => '全ファイル',
    _ => '次の攻撃',
  };
}
