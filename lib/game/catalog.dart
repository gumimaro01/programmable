import '../battle/blocks.dart';
import '../l10n/l10n.dart';

export '../battle/blocks.dart' show Rarity;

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

/// Use the same rounded damage, bonuses and caps as the battle engine.
/// Conditions, hit counts, costs and negative trade-offs never scale.
String blockDescription(BlockType t, [int level = 0]) {
  if (level == 0) return t.desc;
  if (isEnglish) return _blockDescriptionEn(t, level);
  final power = t.powerAt(level);
  final step = t.perUnitAt(level);
  final cap = t.capAt(level);
  switch (t.effect) {
    case BlockEffect.virus:
      return t.desc.replaceFirst('${t.power}ダメージ', '$powerダメージ');
    case BlockEffect.combo:
      return t.desc
          .replaceFirst('威力${t.power}', '威力$power')
          .replaceFirst('威力+${t.power}', '威力+$power');
    case BlockEffect.stack:
      return '威力$power。この階層で実行するたびに威力+${_n(step)}（最大${power + cap.round()}）';
    case BlockEffect.floorScale:
      return '威力$power＋${_n(step)}階層ごとに+1（B1000で${power + (1000 / step).floor()}）';
    case BlockEffect.overflow:
      return '威力$power＋残り時間1秒につき+${_n(step)}（30秒なら${(power + 30 * step).round()}）';
    case BlockEffect.warmUp:
      return 'この階層の間、このファイルの処理速度+${_n(step * 100)}%（最大+${_n(cap * 100)}%）';
    case BlockEffect.firewall:
      return 'シールド+1（最大${t.shieldCapAt(level)}）。ボスの妨害スキルを1回防ぐ。階層が変わると消える';
    case BlockEffect.timeExtend:
      return '階層の制限時間+${_n(step)}秒（1階層で最大+${_n(cap)}秒）';
    default:
      if (t.isAction) return t.desc.replaceFirst('威力${t.power}', '威力$power');
      final bonus = _n(t.powerBonusAt(level) * 100);
      if (t == BlockType.boost) return '次の攻撃の威力+$bonus%。重ねると+$bonus%ずつ足される';
      return t.desc
          .replaceFirst(RegExp(r'威力\+\d+%'), '威力+$bonus%')
          .replaceFirst(
            RegExp(r'処理速度\+\d+%'),
            '処理速度+${_n(t.speedBonusAt(level) * 100)}%',
          );
  }
}

/// [blockDescription] in English. Same rules: only damage, bonuses and
/// caps scale with the level.
String _blockDescriptionEn(BlockType t, int level) {
  final power = t.powerAt(level);
  final step = t.perUnitAt(level);
  final cap = t.capAt(level);
  switch (t.effect) {
    case BlockEffect.virus:
      return t.desc.replaceFirst('${t.power} damage', '$power damage');
    case BlockEffect.combo:
      return t.desc
          .replaceFirst('Power ${t.power}', 'Power $power')
          .replaceFirst('Power +${t.power}', 'Power +$power');
    case BlockEffect.stack:
      return 'Power $power. Power +${_n(step)} each time it runs on this floor (max ${power + cap.round()})';
    case BlockEffect.floorScale:
      return 'Power $power, +1 every ${_n(step)} floors (${power + (1000 / step).floor()} at B1000)';
    case BlockEffect.overflow:
      return 'Power $power, +${_n(step)} per second left (${(power + 30 * step).round()} at 30 seconds)';
    case BlockEffect.warmUp:
      return "This file's Speed +${_n(step * 100)}% for the rest of the floor (max +${_n(cap * 100)}%)";
    case BlockEffect.firewall:
      return 'Shield +1 (max ${t.shieldCapAt(level)}). Blocks one boss disruption. Ends when the floor changes';
    case BlockEffect.timeExtend:
      return 'Floor time limit +${_n(step)}s (max +${_n(cap)}s per floor)';
    default:
      if (t.isAction) {
        return t.desc.replaceFirst('Power ${t.power}', 'Power $power');
      }
      final bonus = _n(t.powerBonusAt(level) * 100);
      if (t == BlockType.boost) {
        return 'Next attack: Power +$bonus%. Each copy adds +$bonus%';
      }
      return t.desc
          .replaceFirst(RegExp(r'Power \+\d+%'), 'Power +$bonus%')
          .replaceFirst(
            RegExp(r'Speed \+\d+%'),
            'Speed +${_n(t.speedBonusAt(level) * 100)}%',
          );
  }
}

String _n(double v) => (v - v.roundToDouble()).abs() < 1e-9
    ? v.toStringAsFixed(0)
    : v.toStringAsFixed(1);

/// Formats a GB value without a trailing ".0".
String gb(double v) => _n(v);

/// Where a chip's effect lands (効果範囲), shown on the chip list:
/// 敵1体, 敵・3回 (multi-hit: hits left after a kill go on to the next
/// enemy), 敵＋貫通, 敵・継続 (damage over time), 次の攻撃 (most MODs),
/// 直前のチップ / 2つ前のチップ (loops), このファイル, 制限時間, 全ファイル.
String blockRange(BlockType t) {
  if (t.isAction) {
    return switch (t.effect) {
      BlockEffect.virus => tr('敵・継続', 'Enemy, over time'),
      BlockEffect.pierce => tr('敵＋貫通', 'Enemy + pierce'),
      _ when t.hits > 1 => tr('敵・${t.hits}回', 'Enemy, ${t.hits} hits'),
      _ => tr('敵1体', 'One enemy'),
    };
  }
  return switch (t.effect) {
    BlockEffect.loop =>
      t.ticks <= 1
          ? tr('直前のチップ', 'Previous chip')
          : tr('${t.ticks}つ前のチップ', 'Chip ${t.ticks} back'),
    BlockEffect.warmUp => tr('このファイル', 'This file'),
    BlockEffect.timeExtend => tr('制限時間', 'Time limit'),
    BlockEffect.firewall => tr('全ファイル', 'All files'),
    _ => tr('次の攻撃', 'Next attack'),
  };
}
