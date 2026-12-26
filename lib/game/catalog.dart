import '../battle/blocks.dart';
import '../l10n/l10n.dart';
import '../l10n/numbers.dart';
import 'chip_text.dart';

export '../battle/blocks.dart' show Rarity;
export 'chip_text.dart';

/// Sort orders for the owned blocks (code list and program editor).
enum BlockSort {
  standard('入手順（標準）', 'Order acquired (default)'),
  rarityDesc('レア度が高い順', 'Rarity: high to low'),
  rarityAsc('レア度が低い順', 'Rarity: low to high'),
  costAsc('コストが小さい順', 'Cost: low to high'),
  costDesc('コストが大きい順', 'Cost: high to low'),
  countDesc('所持数が多い順', 'Most owned'),
  levelDesc('強化値が高い順', 'Level: high to low'),
  name('名前順', 'Name');

  const BlockSort(this._ja, this._en);
  final String _ja, _en;
  String get label => tr(_ja, _en);
}

/// Short tag shown on a block chip: 攻撃 / 特殊 / 補助 in Japanese,
/// ATK / SP / MOD in English.
String blockTag(BlockType t) => tr(t.category.label, switch (t.category) {
  BlockCategory.attack => 'ATK',
  BlockCategory.special => 'SP',
  BlockCategory.mod => 'MOD',
});

/// Rarity of each block. PLACEHOLDER: the spec does not assign rarities yet.
Rarity rarityOf(BlockType t) => t.rarity;

/// Block name with its fusion level, e.g. "重撃 +3" (no suffix at +0). With
/// [short], a level too long for a list is cut ("重撃 +1234...").
String blockName(BlockType t, int level, {bool short = false}) => level <= 0
    ? t.label
    : short
    ? '${t.label} ${shortLevel(level)}'
    : '${t.label} +${withCommas(level)}';

/// Formats a GB value without a trailing ".0".
String gb(double v) => trimNumber(v);
