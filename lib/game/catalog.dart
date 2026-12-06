import '../battle/blocks.dart';

/// Rarity (レア度) used by the code list and data mining screens.
enum Rarity {
  n('N'),
  r('R'),
  sr('SR'),
  ssr('SSR');

  const Rarity(this.label);
  final String label;
}

/// Short tag shown on a block chip, matching the wireframe (ATK / SP / EX).
String blockTag(BlockType t) => switch (t.category) {
  BlockCategory.attack => 'ATK',
  BlockCategory.special => 'SP',
  BlockCategory.mod => 'EX',
};

/// Rarity of each block. PLACEHOLDER: the spec does not assign rarities yet.
Rarity rarityOf(BlockType t) => switch (t) {
  BlockType.normalAttack => Rarity.n,
  BlockType.heavyAttack => Rarity.r,
  BlockType.clockUp => Rarity.r,
  BlockType.boost => Rarity.sr,
  BlockType.loop => Rarity.sr,
};

/// One-line effect text for the code list detail panel.
String blockDescription(BlockType t) => switch (t) {
  BlockType.normalAttack => '威力${t.power}の基本攻撃',
  BlockType.heavyAttack =>
    '威力${t.power}。重さ${_n(t.weight)}（処理時間x${_n(t.weight)}）',
  BlockType.boost => '次のブロックの攻撃力をx${_n(boostMultiplier)}',
  BlockType.clockUp => '次のブロックの処理速度を+${(clockUpSpeedBonus * 100).round()}%',
  BlockType.loop => '直前のブロックをもう一度実行',
};

String _n(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

/// Formats a GB value without a trailing ".0".
String gb(double v) => _n(v);
