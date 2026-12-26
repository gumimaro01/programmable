import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../audio/sound.dart' show Sfx;
import '../battle/balance.dart';
import '../l10n/l10n.dart';
import '../l10n/numbers.dart';

/// Hits between two milestones: every 100 up to where the damage bonus stops
/// growing (1000), then every 1000.
int comboMilestoneBefore(int combo) =>
    combo < 1000 ? combo ~/ 100 * 100 : combo ~/ 1000 * 1000;

/// What the battle screen shows of the combo. It runs on real time, so that
/// fast-forward does not skip the effects.
class ComboShow {
  /// The combo on screen. Once it is over, the last one until it has faded.
  int count = 0;

  /// The damage bonus [count] gives (+0.1 = +10%).
  double bonus = 0;

  /// 1 right after a hit, falling to 0: how far the number pops out.
  double pop = 0;

  /// 1 right after [bonus] went up, falling to 0.
  double surge = 0;

  /// 1 while a combo is held, falling to 0 once it is over.
  double life = 0;

  /// The latest milestone, and how far its banner has played: 0 just reached,
  /// 1 over.
  int milestone = 0;
  double banner = 1;

  static const popSeconds = .22;
  static const surgeSeconds = .55;
  static const fadeSeconds = .5;
  static const bannerSeconds = 1.15;

  /// Lets [dt] seconds pass.
  void pass(double dt) {
    pop = math.max(0, pop - dt / popSeconds);
    surge = math.max(0, surge - dt / surgeSeconds);
    banner = math.min(1, banner + dt / bannerSeconds);
    if (_held) return;
    life = math.max(0, life - dt / fadeSeconds);
    if (life == 0) {
      count = 0;
      bonus = 0;
    }
  }

  bool _held = false;

  /// Takes in the [combo] held now with the damage bonus it gives. Returns
  /// the sound it calls for, if any.
  Sfx? update(int combo, double newBonus) {
    if (combo == 0) {
      _held = false;
      return null;
    }
    // A shorter one started over, on this floor or the next.
    final fresh = !_held || combo < count;
    if (combo == count && !fresh) {
      bonus = newBonus;
      return null;
    }
    final stepBefore = fresh ? 0 : count ~/ comboStep;
    final milestoneBefore = fresh ? 0 : comboMilestoneBefore(count);
    _held = true;
    count = combo;
    bonus = newBonus;
    life = 1;
    pop = 1;
    final step = combo ~/ comboStep;
    final reached = comboMilestoneBefore(combo);
    if (reached > milestoneBefore) {
      surge = 1;
      milestone = reached;
      // Several in a row share one banner instead of starting it over.
      if (banner > .3) banner = 0;
      return reached >= 1000 ? Sfx.comboMax : Sfx.comboBig;
    }
    if (step > stepBefore) {
      surge = 1;
      return comboUps[(step - 1) % comboUps.length];
    }
    return null;
  }

  /// One sound for each [comboStep] up to a milestone, each a little higher.
  static const comboUps = [
    Sfx.comboUp1,
    Sfx.comboUp2,
    Sfx.comboUp3,
    Sfx.comboUp4,
  ];
}

/// The colour of a combo: hotter the longer it gets.
Color comboColor(int combo) => switch (combo) {
  < comboStep => const Color(0xff9df3ff),
  < 100 => const Color(0xff7dffb2),
  < 300 => const Color(0xffffe45c),
  < 600 => const Color(0xffffa03d),
  < 1000 => const Color(0xffff5f8f),
  _ => const Color(0xffff8dff),
};

/// The combo over the battle: the count, the damage bonus and how far the
/// next step is at the top left, and a banner across the scene for each
/// milestone.
class ComboMeter extends StatelessWidget {
  const ComboMeter(this.show, {super.key});
  final ComboShow show;

  /// Font size of the count.
  static const double _size = 27;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final color = comboColor(show.count);
    final max = show.count >= comboStep * comboBonusMax / comboBonusStep - .5;
    final pop = still ? 0.0 : Curves.easeOut.transform(show.pop);
    final surge = still ? 0.0 : show.surge;
    // Dim while no combo is held.
    final strength = .4 + .6 * show.life;
    final count = withCommas(show.count);
    final grow = (pop + surge) * .22;
    const shade = [
      Shadow(color: Colors.black, blurRadius: 3),
      Shadow(color: Colors.black, blurRadius: 6),
    ];
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (!still && show.banner < 1)
            _Banner(show.milestone, show.banner, comboColor(show.milestone)),
          Positioned(
            left: 10,
            // Clear of the scene's own label, however far the count pops.
            top: 30,
            child: CustomPaint(
              painter: surge > 0 ? _Surge(color, surge) : null,
              child: SizedBox(
                key: const Key('combo'),
                width: 190,
                child: Opacity(
                  opacity: strength,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: _size,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.bottomLeft,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Transform.scale(
                                scale: 1 + grow,
                                alignment: Alignment.bottomLeft,
                                child: Text(
                                  count,
                                  key: const Key('combo-count'),
                                  style: TextStyle(
                                    fontSize: _size,
                                    height: 1,
                                    fontStyle: FontStyle.italic,
                                    fontWeight: FontWeight.w900,
                                    color: Color.lerp(
                                      color,
                                      Colors.white,
                                      math.max(pop * .7, surge),
                                    ),
                                    shadows: [
                                      ...shade,
                                      if (surge > 0)
                                        Shadow(
                                          color: color,
                                          blurRadius: 18 * surge,
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                              // Makes room for the count as it pops out. A
                              // digit is about half as wide as it is tall.
                              SizedBox(
                                width: 5 + grow * count.length * _size * .55,
                              ),
                              Text(
                                'COMBO',
                                style: TextStyle(
                                  fontSize: 12,
                                  height: 1,
                                  letterSpacing: 1,
                                  fontStyle: FontStyle.italic,
                                  fontWeight: FontWeight.w900,
                                  color: color,
                                  shadows: shade,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 3),
                      _StepBar(
                        // The way to the next step, full once it is over.
                        max ? 1 : show.count % comboStep / comboStep,
                        color,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${tr('ダメージ', 'Damage')} +${(show.bonus * 100).round()}%${max ? ' MAX' : ''}',
                        key: const Key('combo-bonus'),
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.2,
                          fontWeight: FontWeight.bold,
                          color: Color.lerp(Colors.white, color, .35 + surge),
                          shadows: shade,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// How far the combo has come to its next damage step.
class _StepBar extends StatelessWidget {
  const _StepBar(this.value, this.color);
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 96,
    height: 4,
    alignment: Alignment.centerLeft,
    decoration: BoxDecoration(
      color: const Color(0xaa020818),
      borderRadius: BorderRadius.circular(2),
    ),
    child: FractionallySizedBox(
      widthFactor: value,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(2),
          boxShadow: [BoxShadow(color: color.withAlpha(120), blurRadius: 5)],
        ),
        child: const SizedBox.expand(),
      ),
    ),
  );
}

/// Light bursting out from behind the count when the damage goes up.
/// [k] falls from 1 to 0.
class _Surge extends CustomPainter {
  const _Surge(this.color, this.k);
  final Color color;
  final double k;

  @override
  void paint(Canvas c, Size s) {
    final at = Offset(26, 15);
    final grow = Curves.easeOut.transform(1 - k);
    c.drawCircle(
      at,
      20 + grow * 34,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: .6 * k),
            color.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: at, radius: 20 + grow * 34)),
    );
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    c.drawCircle(
      at,
      10 + grow * 40,
      pen
        ..color = color.withValues(alpha: k * .8)
        ..strokeWidth = 1 + 3 * k,
    );
    for (var i = 0; i < 11; i++) {
      final v = Offset.fromDirection(i * 2.4);
      final from = 16 + grow * (26 + i % 4 * 11);
      c.drawLine(
        at + v * from,
        at + v * (from + 3 + 11 * k),
        pen
          ..color = (i.isEven ? Colors.white : color).withValues(alpha: k)
          ..strokeWidth = 2.2,
      );
    }
  }

  @override
  bool shouldRepaint(_Surge old) => old.k != k || old.color != color;
}

/// "300 COMBO" flying across the scene. [k] goes from 0 to 1.
class _Banner extends StatelessWidget {
  const _Banner(this.count, this.k, this.color);
  final int count;
  final double k;
  final Color color;

  @override
  Widget build(BuildContext context) {
    // In fast, a slow drift, and out to the left.
    final into = Curves.easeOutCubic.transform((k / .16).clamp(0.0, 1.0));
    final out = Curves.easeInCubic.transform(((k - .78) / .22).clamp(0.0, 1.0));
    final alpha = into * (1 - out);
    final x = (1 - into) * .7 - (k - .16).clamp(0.0, 1.0) * .07 - out * .7;
    return Stack(
      key: const Key('combo-banner'),
      fit: StackFit.expand,
      children: [
        CustomPaint(painter: _Rush(color, k)),
        CustomSingleChildLayout(
          delegate: const _BannerPlace(),
          child: FractionalTranslation(
            translation: Offset(x, 0),
            child: Opacity(
              opacity: alpha,
              child: Transform.scale(
                scale: 1.7 - .7 * into,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${withCommas(count)} COMBO',
                    style: TextStyle(
                      fontSize: 38,
                      height: 1,
                      letterSpacing: 1,
                      fontStyle: FontStyle.italic,
                      fontWeight: FontWeight.w900,
                      color: Color.lerp(Colors.white, color, into),
                      shadows: [
                        const Shadow(color: Colors.black, blurRadius: 4),
                        const Shadow(color: Colors.black, blurRadius: 10),
                        Shadow(color: color, blurRadius: 26),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Puts the banner on [middle], centered.
class _BannerPlace extends SingleChildLayoutDelegate {
  const _BannerPlace();

  /// A third down the scene, but on a low one still under the count.
  static double middle(Size scene) =>
      math.min(math.max(scene.height * .34, 106), scene.height - 22);

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints box) => box.loosen();

  @override
  Offset getPositionForChild(Size scene, Size child) =>
      Offset((scene.width - child.width) / 2, middle(scene) - child.height / 2);

  @override
  bool shouldRelayout(_BannerPlace old) => false;
}

/// The band and the speed lines behind [_Banner].
class _Rush extends CustomPainter {
  const _Rush(this.color, this.k);
  final Color color;
  final double k;

  @override
  void paint(Canvas c, Size s) {
    if (s.isEmpty) return;
    final strength = math.sin((k * 1.05).clamp(0.0, 1.0) * math.pi);
    final mid = _BannerPlace.middle(s);
    final tall = 26 * Curves.easeOut.transform((k / .14).clamp(0.0, 1.0));
    final band = Rect.fromLTRB(0, mid - tall, s.width, mid + tall);
    c.drawRect(
      band,
      Paint()
        ..shader = LinearGradient(
          colors: [
            color.withValues(alpha: 0),
            color.withValues(alpha: .34 * strength),
            color.withValues(alpha: 0),
          ],
        ).createShader(band),
    );
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 16; i++) {
      final along = (i * .37 + 1.4 - k * 2.6) % 1.4 - .2;
      final y = mid + (i * 17 % 13 - 6) / 6 * (tall + 12);
      final long = s.width * (.08 + i % 4 * .05);
      c.drawLine(
        Offset(along * s.width, y),
        Offset(along * s.width + long, y),
        pen
          ..color = (i % 3 == 0 ? Colors.white : color).withValues(
            alpha: strength * .75,
          )
          ..strokeWidth = 1 + i % 3 * .8,
      );
    }
    // One soft flash as it comes in.
    final flash = (1 - k / .14).clamp(0.0, 1.0);
    if (flash > 0) {
      c.drawRect(
        Offset.zero & s,
        Paint()..color = color.withValues(alpha: .22 * flash),
      );
    }
  }

  @override
  bool shouldRepaint(_Rush old) => old.k != k || old.color != color;
}
