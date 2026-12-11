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

/// Use the same rounded damage, bonuses and caps as the battle engine.
/// Conditions, hit counts, costs and negative trade-offs never scale.
String blockDescription(BlockType t, [int level = 0]) {
  if (level == 0) return t.desc;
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
      return '威力$power＋${_n(step)}階層ごとに+1（1000Fで${power + (1000 / step).floor()}）';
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
