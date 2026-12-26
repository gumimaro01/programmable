import 'package:flutter/material.dart';

import '../audio/sound.dart';
import '../battle/boost.dart';
import '../game/game_state.dart';
import '../l10n/l10n.dart';
import 'widgets.dart';

/// What support chips save up for the next attack, and how each part looks.
enum BoostStat {
  power(Icons.bolt, Color(0xffffb46b)),
  hits(Icons.layers, Color(0xff7fdcff)),
  speed(Icons.fast_forward, Color(0xff9df0a8));

  const BoostStat(this.icon, this.color);
  final IconData icon;
  final Color color;

  String get label => switch (this) {
    power => tr('威力', 'Power'),
    hits => tr('ヒット数', 'Hits'),
    speed => tr('処理速度', 'Speed'),
  };

  bool isIn(Boost b) => switch (this) {
    power => b.power != 0,
    hits => b.extraHits != 0,
    speed => b.speed != 0,
  };

  /// The multiplier in [b], e.g. "×10.1".
  String times(Boost b) => timesNumber(switch (this) {
    power => b.powerTimes,
    hits => b.hitTimes,
    speed => b.speedTimes,
  });
}

/// 倍率: shows or hides the [BoostTotals]. The button next to it tells what
/// their icons mean.
class BoostSwitch extends StatelessWidget {
  const BoostSwitch(this.game, {super.key});
  final GameState game;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final on = game.boostTotalsOn;
    ButtonStyle style(Color color, Color line, double padding) =>
        OutlinedButton.styleFrom(
          foregroundColor: color,
          side: BorderSide(color: line),
          padding: EdgeInsets.symmetric(horizontal: padding),
          minimumSize: const Size(0, 30),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          textStyle: const TextStyle(
            fontFamily: appFont,
            fontSize: Fs.caption,
            fontWeight: FontWeight.bold,
          ),
        );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        OutlinedButton.icon(
          key: const Key('boost-totals'),
          style: style(on ? p.accent : p.muted, on ? p.accent : p.line, 8),
          onPressed: () {
            Sound.fx(Sfx.toggle);
            game.setBoostTotalsOn(!on);
          },
          icon: Icon(on ? Icons.visibility : Icons.visibility_off, size: 16),
          label: Text(tr('倍率', 'Boosts')),
        ),
        const SizedBox(width: 5),
        OutlinedButton(
          key: const Key('boost-info'),
          style: style(p.accent, p.accent, 7),
          onPressed: () => showBoostLegend(context),
          child: Icon(
            Icons.info_outline,
            size: 19,
            semanticLabel: tr('倍率のアイコンの説明', 'What the boost icons mean'),
          ),
        ),
      ],
    );
  }
}

const _cell = Color(0xff0a1018);

BoxDecoration _frame(BuildContext context, {required bool lands}) {
  final accent = context.pal.accent;
  return BoxDecoration(
    color: lands ? Color.lerp(_cell, accent, .16) : _cell,
    borderRadius: BorderRadius.circular(5),
    border: Border.all(
      color: lands ? accent : Colors.white24,
      width: lands ? 1.6 : 1,
    ),
  );
}

Widget _upTo(double size) => Text(
  tr('最大', 'max'),
  style: TextStyle(
    fontSize: size,
    fontWeight: FontWeight.bold,
    color: BoostStat.power.color,
  ),
);

Widget _carried(double size) =>
    Icon(Icons.refresh, size: size, color: Colors.white);

/// What the next attack is multiplied by at one row, each part as an icon and
/// a number, under the [number] of the row. A tap tells what the icons mean.
class BoostTotals extends StatelessWidget {
  const BoostTotals(this.row, {super.key, required this.number});
  final RowBoost row;
  final Widget number;

  @override
  Widget build(BuildContext context) {
    final RowBoost(:shown, :total) = row;
    final stats = BoostStat.values.where((s) => s.isIn(shown)).toList();
    final size = switch (stats.length) {
      1 => 18.0,
      2 => 15.0,
      _ => 12.0,
    };
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => showBoostLegend(context, row),
      child: Container(
        margin: const EdgeInsets.only(right: 4),
        padding: const EdgeInsets.fromLTRB(3, 1, 3, 2),
        decoration: _frame(context, lands: row.lands),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                number,
                if (row.carried) _carried(11),
                const Spacer(),
                // Over the power, the first line below.
                if (row.upTo && stats.contains(BoostStat.power)) _upTo(9),
              ],
            ),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final stat in stats)
                    // A long number gets smaller on its own.
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        children: [
                          Icon(
                            stat.icon,
                            size: size - 2,
                            color: stat.color,
                            semanticLabel: stat.label,
                          ),
                          Text(
                            stat.times(total),
                            style: TextStyle(
                              fontSize: size,
                              height: 1.1,
                              fontWeight: FontWeight.bold,
                              color: stat.color,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tells what the icons of [BoostTotals] mean, with the numbers of [row] if
/// it is about one.
Future<void> showBoostLegend(BuildContext context, [RowBoost? row]) =>
    showDialog<void>(
      context: context,
      useRootNavigator: false,
      builder: (ctx) => AlertDialog(
        key: const Key('boost-legend'),
        title: Text(
          row != null && row.lands
              ? tr('この攻撃にかかる倍率', 'Boosts for this attack')
              : tr('次の攻撃にかかる倍率', 'Boosts for the next attack'),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(child: BoostLegend(row: row)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr('閉じる', 'Close')),
          ),
        ],
      ),
    );

/// The icons of [BoostTotals] and what they mean. With a [row], each comes
/// with the multiplier it has there.
class BoostLegend extends StatelessWidget {
  const BoostLegend({super.key, this.row});
  final RowBoost? row;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final total = row?.total;
    Widget line(Widget sign, String text, {String? times, Color? color}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            children: [
              SizedBox(width: 30, child: Center(child: sign)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(
                    fontSize: color == null ? 12.5 : 14,
                    color: color == null ? p.muted : Colors.white,
                  ),
                ),
              ),
              if (times != null)
                Text(
                  times,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
            ],
          ),
        );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final stat in BoostStat.values)
          line(
            Icon(stat.icon, size: 20, color: stat.color),
            stat.label,
            times: total == null ? null : stat.times(total),
            color: stat.color,
          ),
        const Divider(height: 14),
        line(
          Container(
            width: 24,
            height: 16,
            decoration: _frame(context, lands: true),
          ),
          tr('攻撃にかかる合計', 'All that an attack gets'),
        ),
        line(_upTo(11), tr('コンボが貯まった時の倍率', 'With a full combo')),
        line(_carried(16), tr('前の周の残りを含む', 'With what the last round left')),
      ],
    );
  }
}
