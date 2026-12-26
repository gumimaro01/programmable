/// The texts that explain a chip: what it does ([blockDescription]), the
/// same in the few words that fit into a list row ([blockSummary]), and where
/// its effect lands ([blockRange]).
///
/// They are built from the chip's numbers at its fusion level, rounded like
/// in the battle engine, so that a text never says something else than what
/// happens in battle.
library;

import '../battle/balance.dart';
import '../battle/blocks.dart';
import '../l10n/l10n.dart';
import '../l10n/numbers.dart';

/// What a chip does, in full sentences.
String blockDescription(BlockType t, [int level = 0]) => _text(t, level).full;

/// What a chip does, in a few words. Leaves out the details of
/// [blockDescription].
String blockSummary(BlockType t, [int level = 0]) => _text(t, level).short;

/// A number without a trailing ".0". One that fusion in 無限 made huge is
/// shortened ("1,437万").
String trimNumber(num v) => v >= 1000000
    ? shortNumber(v)
    : (v - v.roundToDouble()).abs() < 1e-9
    ? v.toStringAsFixed(0)
    : v.toStringAsFixed(1);

/// One number of a chip before and after a fusion.
typedef FusionChange = ({String label, String before, String after});

/// The numbers of [t] that fusion raises, at +[level] and [by] levels higher.
/// A number can stay the same for one level (rounding, ファイアウォール).
/// Empty for a chip that fusion does not change.
List<FusionChange> fusionChanges(BlockType t, int level, {int by = 1}) {
  FusionChange row(String label, String Function(int level) at) =>
      (label: label, before: at(level), after: at(level + by));
  final max = tr('最大', 'Max');
  return [
    if (t.power > 0) row(tr('威力', 'Power'), (l) => trimNumber(t.powerAt(l))),
    ...switch (t.effect) {
      BlockEffect.stack => [
        row(
          tr('実行ごとの威力', 'Power per run'),
          (l) => '+${trimNumber(t.perUnitAt(l))}',
        ),
        row(tr('最大威力', 'Max power'), (l) => trimNumber(_fullPower(t, l))),
      ],
      BlockEffect.combo || BlockEffect.comboSpend => [
        row(
          tr('コンボ1ごとの威力', 'Power per combo'),
          (l) => '+${trimNumber(t.perUnitAt(l))}',
        ),
        row(tr('最大威力', 'Max power'), (l) => trimNumber(_fullPower(t, l))),
      ],
      BlockEffect.overflow => [
        row(
          tr('残り1秒ごとの威力', 'Power per second left'),
          (l) => '+${trimNumber(t.perUnitAt(l))}',
        ),
      ],
      BlockEffect.warmUp || BlockEffect.comboFever => [
        row(tr('処理速度', 'Speed'), (l) => _signed(t.perUnitAt(l))),
        row(max, (l) => _signed(t.capAt(l))),
      ],
      BlockEffect.comboCharge => [
        row(tr('威力', 'Power'), (l) => _signed(t.perUnitAt(l))),
        row(max, (l) => _signed(t.capAt(l))),
      ],
      BlockEffect.comboAdd => [
        row(tr('コンボ', 'Combo'), (l) => '+${t.perUnitAt(l).round()}'),
      ],
      BlockEffect.comboGain => [
        row(tr('最大', 'Max'), (l) => '+${_wholeCap(t, l)}'),
      ],
      BlockEffect.comboDrive => [
        row(tr('コンボの効果', 'Combo bonus'), (l) => _signed(t.perUnitAt(l))),
      ],
      BlockEffect.comboKeep => [
        row(tr('持ち越す割合', 'Kept'), (l) => _percent(t.perUnitAt(l))),
      ],
      BlockEffect.timeExtend => [
        row(
          tr('制限時間', 'Time limit'),
          (l) => tr(
            '+${trimNumber(t.perUnitAt(l))}秒',
            '+${trimNumber(t.perUnitAt(l))}s',
          ),
        ),
        row(
          max,
          (l) =>
              tr('+${trimNumber(t.capAt(l))}秒', '+${trimNumber(t.capAt(l))}s'),
        ),
      ],
      BlockEffect.firewall => [
        row(
          tr('シールドの最大数', 'Max shields'),
          (l) => tr('${t.shieldCapAt(l)}枚', '${t.shieldCapAt(l)}'),
        ),
      ],
      _ => const <FusionChange>[],
    },
    if (t.powerBonus > 0)
      row(tr('威力', 'Power'), (l) => _signed(t.powerBonusAt(l))),
    if (t.speedBonus > 0)
      row(tr('処理速度', 'Speed'), (l) => _signed(t.speedBonusAt(l))),
  ];
}

/// Power of a chip that grows on the floor (蓄積, コンボ) at its limit.
int _fullPower(BlockType t, int level) =>
    t.powerAt(level) + t.capAt(level).round();

/// A limit that counts whole things.
int _wholeCap(BlockType t, int level) => (t.capAt(level) + 1e-9).floor();

typedef _Text = ({String full, String short});

String _sentences(Iterable<String> parts) => parts.join(tr('。', '. '));

String _percent(double v) => '${trimNumber(v * 100)}%';

String _signed(double v) => v > 0 ? '+${_percent(v)}' : '-${_percent(-v)}';

/// The names of the chips that fit [test]: "ループ・バックトラック".
String _names(bool Function(BlockType) test) {
  final names = [
    for (final b in BlockType.values)
      if (test(b)) b.label,
  ];
  if (!isEnglish) return names.join('・');
  return '${names.take(names.length - 1).join(', ')} or ${names.last}';
}

_Text _text(BlockType t, int level) => switch (t.effect) {
  BlockEffect.virus => _virus(t, level),
  _ when t.isAction => _action(t, level),
  _ => _mod(t, level),
};

// ---- 攻撃・特殊 ---------------------------------------------------------------

_Text _action(BlockType t, int level) {
  final base = t.powerAt(level);
  final power = trimNumber(base);
  // What the power is multiplied by, and an example.
  final (times, example) = switch (t.effect) {
    BlockEffect.finale => (
      (
        full: tr('×プログラムのチップ数', ' × the number of chips in the program'),
        short: tr('×チップ数', ' × chips'),
      ),
      tr(
        '（10枚なら威力${trimNumber(base * 10)}）',
        ' (${trimNumber(base * 10)} with 10 chips)',
      ),
    ),
    BlockEffect.parallel => (
      (
        full: tr('×装着しているRAMの枚数', ' × the number of RAM sticks fitted'),
        short: tr('×RAMの枚数', ' × RAM sticks'),
      ),
      tr(
        '（4枚なら威力${trimNumber(base * 4)}）',
        ' (${trimNumber(base * 4)} with 4 sticks)',
      ),
    ),
    _ => ((full: '', short: ''), ''),
  };
  final trait = _trait(t, level);
  final hits = t.hits;
  return (
    full: _sentences([
      tr(
        '威力$power${times.full}で$hits回ヒット$example',
        'Power $power${times.full}, $hits hit${hits > 1 ? 's' : ''}$example',
      ),
      ?trait?.full,
      if (hits > 1) comboRule,
      if (hits > 1)
        tr(
          '途中で敵を倒すと、残りのヒットは次の階層の敵に当たる（ボスを倒した時は消える）',
          "Hits left after a kill strike the next floor's enemy (lost after a boss)",
        ),
    ]),
    short: [
      tr('威力$power${times.short}', 'Power $power${times.short}'),
      if (hits > 1) tr('×$hits回', '×$hits hits'),
      if (trait != null) tr('（${trait.short}）', ' (${trait.short})'),
    ].join(),
  );
}

/// What the combo does ([comboBonusFor]).
String get comboRule {
  final step = _percent(comboBonusStep);
  final max = _percent(comboBonusMax);
  return tr(
    '1ヒットごとにコンボ+1。$comboStepコンボごとに全てのダメージ+$step（最大+$max）',
    'Every hit adds 1 to the combo, and each $comboStep of it give all damage +$step (up to +$max)',
  );
}

/// When an attack is stronger than its plain power, or what else it does.
_Text? _trait(BlockType t, int level) {
  final power = t.powerAt(level);
  final needed = t.perUnit > 0 ? (t.cap / t.perUnit).ceil() : 0;
  final mul = trimNumber(t.mul);
  final hp = _percent(t.threshold);
  final step = trimNumber(t.perUnitAt(level));
  switch (t.effect) {
    case BlockEffect.sniper:
      return (
        full: tr(
          '中ボスと大ボスには威力$mul倍',
          'x$mul power against mid-bosses and big bosses',
        ),
        short: tr('ボスには$mul倍', 'x$mul on bosses'),
      );
    case BlockEffect.bossHunter:
      return (
        full: tr(
          '大ボスには威力$mul倍（中ボスには上がらない）',
          'x$mul power against big bosses (not mid-bosses)',
        ),
        short: tr('大ボスには$mul倍', 'x$mul on big bosses'),
      );
    case BlockEffect.mobHunter:
      return (
        full: tr(
          'ボス以外の敵には威力$mul倍',
          'x$mul power against enemies that are not bosses',
        ),
        short: tr('ボス以外に$mul倍', 'x$mul on non-bosses'),
      );
    case BlockEffect.execute:
      return (
        full: tr(
          '敵の残りHPが$hp以下なら威力$mul倍',
          'x$mul power when the enemy has $hp HP or less',
        ),
        short: tr('敵HP$hp以下で$mul倍', 'x$mul at $hp HP or less'),
      );
    case BlockEffect.opener when t.threshold >= 1:
      return (
        full: tr('敵のHPが満タンなら威力$mul倍', 'x$mul power when the enemy has full HP'),
        short: tr('敵HP満タンで$mul倍', 'x$mul at full HP'),
      );
    case BlockEffect.opener:
      return (
        full: tr(
          '敵の残りHPが$hp以上なら威力$mul倍',
          'x$mul power when the enemy has $hp HP or more',
        ),
        short: tr('敵HP$hp以上で$mul倍', 'x$mul at $hp HP or more'),
      );
    case BlockEffect.firstStrike:
      return (
        full: tr(
          'その階層で最初のヒットなら威力$mul倍',
          'x$mul power if it is the first hit of the floor',
        ),
        short: tr('階層の初ヒットなら$mul倍', 'x$mul on the first hit'),
      );
    case BlockEffect.lastSpurt:
      final left = trimNumber(t.threshold);
      return (
        full: tr(
          '階層の残り時間が$left秒以下なら威力$mul倍',
          'x$mul power when $left seconds or less are left on the floor',
        ),
        short: tr('残り$left秒以下で$mul倍', 'x$mul at ${left}s left or less'),
      );
    case BlockEffect.combo:
      final max = trimNumber(_fullPower(t, level));
      return (
        full: tr(
          'コンボ1ごとに威力+$step（$neededコンボで最大の$max）',
          '+$step power for each hit of the combo ($max at $needed, the most)',
        ),
        short: tr('コンボ毎に+$step', '+$step per combo'),
      );
    case BlockEffect.comboSpend:
      final max = trimNumber(_fullPower(t, level));
      return (
        full: _sentences([
          tr(
            'コンボ1ごとに威力+$step（$neededコンボで最大の$max）',
            '+$step power for each hit of the combo ($max at $needed, the most)',
          ),
          tr('コンボを使い切り、0に戻す', 'Uses the combo up: it goes back to 0'),
        ]),
        short: tr('コンボを消費、1毎に+$step', 'spends combo, +$step each'),
      );
    case BlockEffect.comboGate:
      final at = trimNumber(t.threshold);
      return (
        full: tr('$atコンボ以上なら威力$mul倍', 'x$mul power at a combo of $at or more'),
        short: tr('$atコンボ以上で$mul倍', 'x$mul at $at combo'),
      );
    case BlockEffect.comboHits:
      final most = trimNumber(t.cap);
      return (
        full: tr(
          '$stepコンボごとにヒット数+1（最大+$most）',
          '1 more hit for every $step of the combo (up to +$most)',
        ),
        short: tr('$stepコンボ毎に+1回', '+1 per $step combo'),
      );
    case BlockEffect.comboSync:
      return (
        full: tr(
          'コンボで上がるダメージの割合が、このチップだけ$mul倍',
          "The combo's damage bonus counts x$mul for this chip",
        ),
        short: tr('コンボの効果$mul倍', 'combo bonus x$mul'),
      );
    case BlockEffect.overflow:
      final full = trimNumber((power + 30 * t.perUnitAt(level)).round());
      return (
        full: tr(
          '階層の残り時間1秒につき威力+$step（残り30秒なら威力$full）',
          '+$step power for each second left on the floor ($full with 30 seconds left)',
        ),
        short: tr('残り1秒ごとに+$step', '+$step per second left'),
      );
    case BlockEffect.floorScale:
      final deepest = trimNumber(power + (maxFloor / t.perUnit).floor());
      return (
        full: tr(
          '$step階層深くなるごとに威力+1（B1000で威力$deepest）',
          '+1 power every $step floors ($deepest at B1000)',
        ),
        short: tr('$step階層ごとに+1', '+1 every $step floors'),
      );
    case BlockEffect.stack:
      final max = trimNumber(_fullPower(t, level));
      return (
        full: _sentences([
          tr(
            '同じ階層でこのチップを実行するたびに威力+$step（最大$max）',
            '+$step power each time this chip runs on the same floor (up to $max)',
          ),
          tr('階層が変わると元に戻る', 'Resets on the next floor'),
        ]),
        short: tr('実行毎に+$step、最大$max', '+$step/run, max $max'),
      );
    case BlockEffect.solo:
      return (
        full: tr(
          'プログラムのチップがこれ1枚だけなら威力$mul倍',
          'x$mul power when it is the only chip in the program',
        ),
        short: tr('1枚だけなら$mul倍', 'x$mul when alone'),
      );
    case BlockEffect.crescendo:
      final ramp = _percent(t.perUnit);
      return (
        full: tr(
          '2ヒット目から、1ヒットごとに威力+$ramp（最大+${_percent(t.cap)}）',
          'Each hit after the first gains +$ramp power (up to +${_percent(t.cap)})',
        ),
        short: tr('ヒットごとに+$ramp', '+$ramp/hit'),
      );
    case BlockEffect.shieldStrike:
      final each = _percent(t.perUnit);
      final most = _percent(t.cap);
      return (
        full: tr(
          '張っているシールド1枚につき威力+$each（最大+$most）',
          '+$each power for each shield held (up to +$most)',
        ),
        short: tr('シールド毎に+$each', '+$each per shield'),
      );
    case BlockEffect.cycle:
      return (
        full: _sentences([
          tr(
            '同じ階層で${t.ticks}回実行するごとに、その回だけ威力$mul倍',
            'x$mul power on every ${t.ticks}rd run on the same floor',
          ),
          tr('階層が変わると数え直す', 'Counts again on the next floor'),
        ]),
        short: tr('${t.ticks}回ごとに$mul倍', 'x$mul every ${t.ticks} runs'),
      );
    case BlockEffect.gpu:
      return (
        full: tr(
          'GPUの倍率が2重にかかる（GPUなしでは変わらない）',
          "The GPU's attack multiplier counts twice (nothing without a GPU)",
        ),
        short: tr('GPU倍率が2重', 'GPU counts twice'),
      );
    case BlockEffect.pierce:
      return (
        full: tr(
          '敵を倒して余ったダメージは次の階層の敵に当たる（ボスを倒した時は消える）',
          "Damage left over after a kill strikes the next floor's enemy (lost after a boss)",
        ),
        short: tr('余りは次の敵へ', 'carries past a kill'),
      );
    default:
      return null;
  }
}

/// Damage over time.
_Text _virus(BlockType t, int level) {
  final power = trimNumber(t.powerAt(level));
  final total = trimNumber(t.powerAt(level) * t.ticks);
  final wait = trimNumber(t.interval);
  final stacks = tr('重ねがけ可', 'Stacks');
  if (t.ticks == 1) {
    return (
      full: _sentences([
        tr(
          '$wait秒後に威力$powerのダメージを与える',
          'Power $power damage after $wait seconds',
        ),
        tr('その前に敵を倒すと消える', 'Lost if the enemy falls before that'),
        stacks,
      ]),
      short: tr('威力$power（$wait秒後）', 'Power $power (after ${wait}s)'),
    );
  }
  final every = tr(
    '$wait秒ごと',
    t.interval == 1 ? 'every second' : 'every $wait seconds',
  );
  return (
    full: _sentences([
      tr(
        '$everyに威力$powerのダメージを${t.ticks}回与える（合計$total）',
        'Power $power damage $every, ${t.ticks} times ($total in total)',
      ),
      tr('先に敵を倒すと残りは消える', 'Ends when the enemy falls'),
      stacks,
    ]),
    short: tr(
      '威力$power×${t.ticks}回（$every）',
      'Power $power × ${t.ticks} ($every)',
    ),
  );
}

// ---- 補助 ----------------------------------------------------------------------

_Text _mod(BlockType t, int level) {
  final step = t.perUnitAt(level);
  final cap = t.capAt(level);
  final shields = t.ticks > 1 ? t.ticks : 1;
  final (full, short) = switch (t.effect) {
    BlockEffect.warmUp => (
      _sentences([
        tr(
          '実行するたびに、プログラム全体の処理速度+${_percent(step)}（最大+${_percent(cap)}）',
          'Each run gives the whole program Speed +${_percent(step)} (up to +${_percent(cap)})',
        ),
        tr('階層が変わると元に戻る', 'Resets on the next floor'),
      ]),
      tr(
        '全体の速度+${_percent(step)}（最大+${_percent(cap)}）',
        'All Speed +${_percent(step)} (max +${_percent(cap)})',
      ),
    ),
    BlockEffect.firewall => (
      _sentences([
        tr(
          'シールドを$shields枚張る（最大${t.shieldCapAt(level)}枚）',
          'Adds $shields shield${shields > 1 ? 's' : ''} (up to ${t.shieldCapAt(level)})',
        ),
        tr('シールド1枚につき、ボスの妨害スキルを1回防ぐ', 'Each shield blocks one boss disruption'),
        tr('階層が変わると消える', 'Lost on the next floor'),
      ]),
      tr(
        'シールド+$shields（最大${t.shieldCapAt(level)}）',
        'Shield +$shields (max ${t.shieldCapAt(level)})',
      ),
    ),
    BlockEffect.timeExtend => (
      tr(
        'この階層の制限時間を${trimNumber(step)}秒延ばす（1階層につき合計${trimNumber(cap)}秒まで）',
        "Adds ${trimNumber(step)} seconds to this floor's time limit (up to ${trimNumber(cap)} seconds per floor)",
      ),
      tr(
        '制限時間+${trimNumber(step)}秒（最大+${trimNumber(cap)}秒）',
        'Time limit +${trimNumber(step)}s (max +${trimNumber(cap)}s)',
      ),
    ),
    BlockEffect.loop => _loop(t),
    BlockEffect.comboAdd => (
      tr(
        'コンボ数をその場で+${step.round()}する',
        'Adds ${step.round()} to the combo at once',
      ),
      tr('コンボ+${step.round()}', 'Combo +${step.round()}'),
    ),
    BlockEffect.comboGain => (
      _sentences([
        tr(
          '実行するたびに、1ヒットで増えるコンボ数+${trimNumber(step)}（最大+${_wholeCap(t, level)}）',
          'Each run makes every hit add ${trimNumber(step)} more to the combo (up to +${_wholeCap(t, level)})',
        ),
        tr('階層が変わると元に戻る', 'Resets on the next floor'),
      ]),
      tr(
        '1ヒットのコンボ+${trimNumber(step)}（最大+${_wholeCap(t, level)}）',
        'Combo per hit +${trimNumber(step)} (max +${_wholeCap(t, level)})',
      ),
    ),
    BlockEffect.comboDrive => (
      _sentences([
        tr(
          '実行するたびに、コンボで上がるダメージの割合+${_percent(step)}（最大+${_percent(cap)}）',
          "Each run raises the combo's damage bonus by ${_percent(step)} (up to +${_percent(cap)})",
        ),
        tr('階層が変わると元に戻る', 'Resets on the next floor'),
      ]),
      tr(
        'コンボの効果+${_percent(step)}（最大+${_percent(cap)}）',
        'Combo bonus +${_percent(step)} (max +${_percent(cap)})',
      ),
    ),
    BlockEffect.comboKeep => (
      _sentences([
        tr(
          'この階層のコンボの${_percent(step)}を、次の階層へ持ち越す',
          "${_percent(step)} of this floor's combo carries over to the next",
        ),
        tr(
          '何度実行しても割合は増えない（一番高いものが使われる）',
          'More runs do not add up: the highest share counts',
        ),
      ]),
      tr('コンボの${_percent(step)}を次の階層へ', 'Keeps ${_percent(step)} of the combo'),
    ),
    BlockEffect.comboCharge => (
      _sentences([
        tr(
          '次の${BlockCategory.attackOrSpecialJa}チップの威力を、コンボ1ごとに+${_percent(step)}（最大+${_percent(cap)}）',
          'Next attack or special: Power +${_percent(step)} for each hit of the combo (up to +${_percent(cap)})',
        ),
        tr('重ねがけ可', 'Stacks'),
      ]),
      tr(
        '威力 コンボ毎+${_percent(step)}（最大+${_percent(cap)}）',
        'Power +${_percent(step)} per combo (max +${_percent(cap)})',
      ),
    ),
    BlockEffect.comboFever => (
      _sentences([
        tr(
          '実行した時のコンボ$comboStepごとに、プログラム全体の処理速度+${_percent(step)}（最大+${_percent(cap)}）',
          'Gives the whole program Speed +${_percent(step)} for every $comboStep of the combo at that moment (up to +${_percent(cap)})',
        ),
        tr('階層が変わると元に戻る', 'Resets on the next floor'),
      ]),
      tr(
        '$comboStepコンボ毎に速度+${_percent(step)}',
        'Speed +${_percent(step)} per $comboStep combo',
      ),
    ),
    _ => _bonus(t, level),
  };
  return (
    full: _sentences([
      full,
      if (!t.growsWithLevel)
        tr('強化しても効果は変わらない', 'Leveling up does not change it'),
    ]),
    short: short,
  );
}

(String, String) _loop(BlockType t) {
  final names = _names((b) => b.isLoop);
  final en = t.ticks == 1
      ? 'Runs the previous chip again'
      : 'Runs the chip ${t.ticks} places back again';
  return (
    tr('${t.ticks}つ前のチップをもう一度実行する（$namesは対象外）', '$en (not $names)'),
    tr('${t.ticks}つ前のチップをもう一度', en),
  );
}

/// Bonuses that wait for the next attack: gains first, then the price.
(String, String) _bonus(BlockType t, int level) {
  final times = 1 + t.extraHits;
  final gains = <String>[
    if (t.extraHits > 0)
      tr('ヒット数+${t.extraHits * 100}%', 'Hits +${t.extraHits * 100}%'),
  ];
  final costs = <String>[];
  for (final (name, v) in [
    (tr('威力', 'Power '), t.powerBonusAt(level)),
    (tr('処理速度', 'Speed '), t.speedBonusAt(level)),
  ]) {
    if (v != 0) (v > 0 ? gains : costs).add('$name${_signed(v)}');
  }
  final all = [...gains, ...costs].join(tr('、', ', '));
  final short = [...gains, ...costs].length < 3
      ? all
      // Three of them only fit into a list row without the longer words.
      : all.replaceAll('ヒット数', 'ヒット').replaceAll('処理速度', '速度');
  return (
    _sentences([
      tr(
        '次の${BlockCategory.attackOrSpecialJa}チップの$all',
        'Next attack or special: $all',
      ),
      if (t.extraHits > 0)
        tr(
          '1回ヒットのチップなら$times回、3回なら${3 * times}回になる',
          'A chip that hits once hits $times times, one that hits 3 times ${3 * times}',
        ),
      tr('重ねがけ可', 'Stacks'),
    ]),
    short,
  );
}

/// Where a chip's effect lands (効果範囲), shown on the chip list:
/// 敵1体, 敵・3回 (multi-hit: hits left after a kill go on to the next
/// enemy), 敵・貫通, 敵・継続 (damage over time), 次の攻撃・特殊 (most MODs),
/// 1つ前のチップ / 2つ前のチップ (loops), プログラム全体, 制限時間.
String blockRange(BlockType t) {
  if (t.isAction) {
    return switch (t.effect) {
      BlockEffect.virus => tr('敵・継続', 'Enemy, over time'),
      BlockEffect.pierce => tr('敵・貫通', 'Enemy + pierce'),
      _ when t.hits > 1 => tr('敵・${t.hits}回', 'Enemy, ${t.hits} hits'),
      _ => tr('敵1体', 'One enemy'),
    };
  }
  return switch (t.effect) {
    BlockEffect.loop => tr(
      '${t.ticks}つ前のチップ',
      t.ticks <= 1 ? 'Previous chip' : 'Chip ${t.ticks} back',
    ),
    BlockEffect.warmUp ||
    BlockEffect.comboFever ||
    BlockEffect.firewall => tr('プログラム全体', 'Whole program'),
    BlockEffect.comboAdd ||
    BlockEffect.comboGain ||
    BlockEffect.comboDrive ||
    BlockEffect.comboKeep => tr('コンボ', 'Combo'),
    BlockEffect.timeExtend => tr('制限時間', 'Time limit'),
    _ => tr('次の攻撃・特殊', 'Next ATK or SP'),
  };
}
