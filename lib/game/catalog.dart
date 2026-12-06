import '../battle/blocks.dart';

export '../battle/blocks.dart' show Rarity;

/// Short tag shown on a block chip, matching the wireframe (ATK / SP / EX).
String blockTag(BlockType t) => switch (t.category) {
  BlockCategory.attack => 'ATK',
  BlockCategory.special => 'SP',
  BlockCategory.mod => 'EX',
};

/// Rarity of each block. PLACEHOLDER: the spec does not assign rarities yet.
Rarity rarityOf(BlockType t) => t.rarity;

/// One-line effect text for the code list detail panel.
String blockDescription(BlockType t) => t.desc;

String _n(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

/// Formats a GB value without a trailing ".0".
String gb(double v) => _n(v);
