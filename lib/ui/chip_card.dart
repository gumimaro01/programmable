import 'package:flutter/material.dart';

import '../battle/blocks.dart';
import '../game/catalog.dart';
import 'chip_finish.dart';
import 'theme.dart';
import '../l10n/l10n.dart';
import '../l10n/numbers.dart';

/// Cartridge colour of each chip category. Fixed (not per design) so a chip
/// looks the same on every theme.
const Map<BlockCategory, Color> chipBodyColors = {
  BlockCategory.attack: Color(0xFFE5484D),
  BlockCategory.special: Color(0xFF00877B),
  BlockCategory.mod: Color(0xFF53607B),
};

/// Category is always outlined. The solid badge and shell indicate rarity.
class ChipBadge extends StatelessWidget {
  const ChipBadge(
    this.type, {
    super.key,
    this.rank = false,
    this.large = false,
  });
  final BlockType type;
  final bool rank, large;
  @override
  Widget build(BuildContext context) {
    final hue = rank
        ? Color.lerp(
            context.pal.rarity(type.rarity),
            Colors.white,
            context.pal.dark ? .09 : .36,
          )!
        : switch (type.category) {
            BlockCategory.attack => const Color(0xffff8076),
            BlockCategory.special => const Color(0xff42edda),
            BlockCategory.mod => const Color(0xffeef3ff),
          };
    const ink = Color(0xff091322);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: large ? 6 : 3,
        vertical: large ? 3 : 1,
      ),
      decoration: BoxDecoration(
        color: rank ? hue : ink,
        border: Border.all(color: hue),
        borderRadius: BorderRadius.circular(rank ? 4 : 2),
      ),
      child: Text(
        rank ? type.rarity.label : blockTag(type),
        maxLines: 1,
        style: TextStyle(
          fontSize: large ? 13 : 11,
          height: 1.12,
          fontWeight: FontWeight.w900,
          color: rank ? ink : hue,
        ),
      ),
    );
  }
}

/// Explicit assignments keep each silhouette stable when the catalog changes.
IconData chipGlyph(BlockType type) => switch (type) {
  BlockType.eclipse => Icons.brightness_4,
  BlockType.singularity => Icons.cyclone,
  BlockType.infinityCore => Icons.token,
  BlockType.normalAttack => Icons.flash_on,
  BlockType.jab => Icons.sports_mma,
  BlockType.rapidShot => Icons.fast_forward,
  BlockType.debugHit => Icons.bug_report,
  BlockType.straight => Icons.east,
  BlockType.doubleTap => Icons.touch_app,
  BlockType.mobSweep => Icons.air,
  BlockType.finisher => Icons.flag,
  BlockType.ambush => Icons.visibility_off,
  BlockType.link => Icons.link,
  BlockType.heavyAttack => Icons.fitness_center,
  BlockType.sniper => Icons.gps_fixed,
  BlockType.execute => Icons.content_cut,
  BlockType.firstStrike => Icons.first_page,
  BlockType.triple => Icons.filter_3,
  BlockType.bossAim => Icons.emoji_events,
  BlockType.sweepAll => Icons.tornado,
  BlockType.breaker => Icons.broken_image,
  BlockType.lastSpurt => Icons.timer_off,
  BlockType.deepStrike => Icons.vertical_align_bottom,
  BlockType.accumulate => Icons.battery_charging_full,
  BlockType.pierce => Icons.double_arrow,
  BlockType.hardHit => Icons.gavel,
  BlockType.combo => Icons.all_inclusive,
  BlockType.crusher => Icons.compress,
  BlockType.machineGun => Icons.blur_on,
  BlockType.megaton => Icons.public,
  BlockType.bossKiller => Icons.workspace_premium,
  BlockType.blitz => Icons.electric_bolt,
  BlockType.fullPower => Icons.battery_full,
  BlockType.lastStand => Icons.shield,
  BlockType.parallelHit => Icons.view_week,
  BlockType.solo => Icons.adjust,
  BlockType.rush => Icons.speed,
  BlockType.judgement => Icons.balance,
  BlockType.gigaBreak => Icons.volcano,
  BlockType.hunter => Icons.radar,
  BlockType.meteor => Icons.nightlight_round,
  BlockType.worm => Icons.gesture,
  BlockType.doubleStrike => Icons.looks_two,
  BlockType.virus => Icons.coronavirus,
  BlockType.trojan => Icons.castle,
  BlockType.logicBomb => Icons.dangerous,
  BlockType.bufferOverrun => Icons.data_array,
  BlockType.guillotine => Icons.vertical_align_center,
  BlockType.wipeOut => Icons.cleaning_services,
  BlockType.ddos => Icons.hub,
  BlockType.stackOverflow => Icons.layers,
  BlockType.deepDive => Icons.scuba_diving,
  BlockType.overflow => Icons.waves,
  BlockType.finale => Icons.music_note,
  BlockType.tripleStrike => Icons.looks_3,
  BlockType.ransomware => Icons.lock,
  BlockType.grandFinale => Icons.celebration,
  BlockType.hyperCombo => Icons.grain,
  BlockType.bossBuster => Icons.military_tech,
  BlockType.fullBurst => Icons.flare,
  BlockType.kernelPanic => Icons.report_problem,
  BlockType.multiThread => Icons.account_tree,
  BlockType.zeroDay => Icons.exposure_zero,
  BlockType.tweak => Icons.tune,
  BlockType.tuning => Icons.equalizer,
  BlockType.minify => Icons.close_fullscreen,
  BlockType.compress => Icons.folder_zip,
  BlockType.underclock => Icons.hourglass_bottom,
  BlockType.focus => Icons.center_focus_strong,
  BlockType.lightweight => Icons.spa,
  BlockType.split => Icons.call_split,
  BlockType.cache => Icons.storage,
  BlockType.garbageCollect => Icons.delete_sweep,
  BlockType.idling => Icons.pause_circle,
  BlockType.overload => Icons.offline_bolt,
  BlockType.firewall => Icons.security,
  BlockType.clockUp => Icons.more_time,
  BlockType.prefetch => Icons.download,
  BlockType.inlineExpand => Icons.open_in_full,
  BlockType.powerUp => Icons.trending_up,
  BlockType.refactor => Icons.construction,
  BlockType.pipeline => Icons.linear_scale,
  BlockType.turbo => Icons.local_fire_department,
  BlockType.warmUp => Icons.wb_sunny,
  BlockType.duplex => Icons.compare_arrows,
  BlockType.precise => Icons.my_location,
  BlockType.backtrack => Icons.undo,
  BlockType.boost => Icons.keyboard_double_arrow_up,
  BlockType.heavyCharge => Icons.electrical_services,
  BlockType.chain => Icons.insert_link,
  BlockType.loop => Icons.repeat,
  BlockType.focusBeam => Icons.highlight,
  BlockType.overclock => Icons.timer,
  BlockType.threadSplit => Icons.fork_right,
  BlockType.booster => Icons.rocket_launch,
  BlockType.compile => Icons.terminal,
  BlockType.optimize => Icons.auto_fix_high,
  BlockType.jit => Icons.schedule,
  BlockType.overdrive => Icons.directions_run,
  BlockType.fullThrottle => Icons.local_gas_station,
  BlockType.timeExtend => Icons.av_timer,
  BlockType.limitBreak => Icons.lock_open,
  BlockType.multiplex => Icons.schema,
  BlockType.hyperThread => Icons.dynamic_feed,
  BlockType.uppercut => Icons.north_east,
  BlockType.windSickle => Icons.wind_power,
  BlockType.comboBreak => Icons.link_off,
  BlockType.syncAttack => Icons.sync,
  BlockType.stardust => Icons.auto_awesome,
  BlockType.comboBurst => Icons.new_releases,
  BlockType.rhythmHack => Icons.graphic_eq,
  BlockType.feedback => Icons.volume_up,
  BlockType.beatCrash => Icons.album,
  BlockType.countUp => Icons.plus_one,
  BlockType.tempoUp => Icons.queue_music,
  BlockType.comboKeep => Icons.save,
  BlockType.comboDrive => Icons.multiline_chart,
  BlockType.comboCharge => Icons.ev_station,
  BlockType.fever => Icons.nightlife,
  BlockType.comboInject => Icons.vaccines,
  BlockType.railgun => Icons.power_input,
  BlockType.gatling => Icons.rotate_right,
  BlockType.chainsaw => Icons.carpenter,
  BlockType.sonicEdge => Icons.airline_stops,
  BlockType.counterShell => Icons.shield_moon,
  BlockType.botnet => Icons.device_hub,
  BlockType.packetStorm => Icons.storm,
  BlockType.thermalRunaway => Icons.thermostat,
  BlockType.darkWeb => Icons.language,
  BlockType.followUp => Icons.repeat_one,
  BlockType.shader => Icons.gradient,
  BlockType.macro => Icons.keyboard_command_key,
  BlockType.barrierCode => Icons.fence,
  BlockType.interleave => Icons.swap_calls,
  BlockType.orbitalLaser => Icons.satellite_alt,
  BlockType.missilePod => Icons.rocket,
  BlockType.assassinCode => Icons.theater_comedy,
  BlockType.dragonFang => Icons.pest_control,
  BlockType.timeBomb => Icons.alarm,
  BlockType.rayTracing => Icons.wb_iridescent,
  BlockType.mirrorSite => Icons.flip,
  BlockType.cascade => Icons.stairs,
  BlockType.flashMemory => Icons.usb,
  BlockType.trigger => Icons.ads_click,
  BlockType.fortress => Icons.fort,
  BlockType.qubit => Icons.flip_camera_android,
  BlockType.blackout => Icons.power_off,
  BlockType.plasmaLance => Icons.colorize,
  BlockType.hundredFists => Icons.back_hand,
  BlockType.titanKiller => Icons.hardware,
  BlockType.blueScreen => Icons.desktop_access_disabled,
  BlockType.rootkit => Icons.key,
  BlockType.shieldBash => Icons.add_moderator,
  BlockType.teraflop => Icons.calculate,
  BlockType.neuralNet => Icons.psychology,
  BlockType.parallelWorld => Icons.flip_to_front,
  BlockType.timeLeap => Icons.history,
  BlockType.zeroLatency => Icons.network_ping,
  BlockType.skyfall => Icons.south,
  BlockType.thousandBlades => Icons.auto_awesome_motion,
  BlockType.severance => Icons.heart_broken,
  BlockType.hadesGate => Icons.door_front_door,
  BlockType.stormEmperor => Icons.thunderstorm,
  BlockType.frostDomain => Icons.ac_unit,
  BlockType.spacetimePress => Icons.unfold_less_double,
  BlockType.godspeed => Icons.flash_auto,
  BlockType.omegaCode => Icons.whatshot,
  BlockType.bigBang => Icons.brightness_high,
  BlockType.genesisEngine => Icons.settings_suggest,
  BlockType.coreOfAll => Icons.trip_origin,
};

/// Width of a chip card in the grids, about what four across give on a
/// phone. Used with [columnsFor].
const double chipCardWidth = 100;

/// A chip (チップ) drawn as a cartridge: a dark label window framed in the
/// rarity colour with the category, rarity, emblem, name and effect range,
/// a plate with the cost in GB, and gold contacts at the bottom.
/// Long names and ranges are cut with "…".
class ChipCard extends StatelessWidget {
  const ChipCard({
    super.key,
    required this.type,
    this.level = 0,
    this.count,
    this.selected = false,
    this.raised = false,
    this.favorite = false,
    this.onTap,
  });

  final BlockType type;
  final int level;

  /// "x3" on the plate; hidden when null.
  final int? count;

  /// Picked in a list (thicker frame and a ring around the cartridge).
  final bool selected;

  /// Raised finish shared by the inventory and pull results.
  final bool raised;

  /// Marked with a star (お気に入り).
  final bool favorite;
  final VoidCallback? onTap;

  static const Color _window = Color(0xFF0B1016);
  static const Color _plate = Color(0xFF1B232C);

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final rarity = rarityOf(type);
    final rare = p.rarity(rarity);
    final body = Color.lerp(rare, const Color(0xff101a26), .68)!;
    final shiny = rarity.index >= Rarity.sr.index;
    const white = Colors.white;
    final card = GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          gradient: raised
              ? _shell(body)
              : LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color.lerp(body, Colors.white, 0.18)!,
                    body,
                    Color.lerp(body, Colors.black, 0.25)!,
                  ],
                ),
          border: Border.all(
            color: selected ? Colors.white : rare,
            width: selected ? 2.5 : 1,
          ),
          boxShadow: [
            if (raised)
              const BoxShadow(
                color: Colors.black45,
                offset: Offset(0, 2),
                blurRadius: 3,
              ),
            if (selected)
              BoxShadow(color: rare.withValues(alpha: 0.6), blurRadius: 10),
          ],
        ),
        padding: const EdgeInsets.fromLTRB(3, 3, 3, 0),
        foregroundDecoration: raised
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.white30, width: 0.7),
              )
            : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.fromLTRB(2, 2, 2, 2),
                decoration: BoxDecoration(
                  color: _window,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: rare, width: shiny ? 2 : 1.5),
                  boxShadow: raised ? _inset : null,
                  gradient: raised
                      ? _glass(shiny ? rare : _window)
                      : shiny
                      ? LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            _window,
                            Color.alphaBlend(
                              rare.withValues(alpha: 0.22),
                              _window,
                            ),
                            _window,
                          ],
                        )
                      : null,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: ChipBadge(type),
                          ),
                        ),
                        const SizedBox(width: 2),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: ChipBadge(type, rank: true),
                          ),
                        ),
                      ],
                    ),
                    Expanded(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Center(
                            child: LayoutBuilder(
                              builder: (context, c) {
                                final d = c.biggest.shortestSide.clamp(
                                  10.0,
                                  52.0,
                                );
                                return _Emblem(
                                  size: d,
                                  raised: raised,
                                  ring: rare,
                                  fill: type.secret
                                      ? const Color(0xffc4fff9)
                                      : chipBodyColors[type.category]!,
                                  ink: type.secret
                                      ? Colors.black
                                      : Colors.white,
                                  glyph: chipGlyph(type),
                                );
                              },
                            ),
                          ),
                          if (favorite)
                            const Positioned(
                              top: 1,
                              left: 0,
                              child: FavoriteMark(),
                            ),
                        ],
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              type.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: Fs.caption,
                                height: 1.25,
                                fontWeight: FontWeight.bold,
                                color: white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        blockRange(type),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 9.5,
                          height: 1.2,
                          color: white.withValues(alpha: 0.7),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 3),
            Row(
              children: [
                Expanded(
                  child: FittedBox(
                    alignment: Alignment.centerLeft,
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (level > 0)
                          Padding(
                            padding: const EdgeInsets.only(right: 3),
                            child: Text(
                              // Without the word once the number is long.
                              level < 1000
                                  ? tr('強化+$level', 'Lv+$level')
                                  : shortLevel(level),
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                color: white,
                                shadows: [
                                  Shadow(color: Colors.black87, blurRadius: 3),
                                ],
                              ),
                            ),
                          ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            color: _plate,
                            boxShadow: raised ? _inset : null,
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: Text(
                            '${gb(type.costGb)}GB',
                            style: const TextStyle(
                              fontSize: 10,
                              height: 1.3,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFE7D9A8),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (count != null)
                  Text(
                    'x$count',
                    style: const TextStyle(
                      fontSize: 10,
                      height: 1.3,
                      fontWeight: FontWeight.bold,
                      color: white,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 3),
            SizedBox(
              height: 9,
              child: CustomPaint(painter: ChipContactsPainter(raised: raised)),
            ),
          ],
        ),
      ),
    );
    if (!shiny) return card;
    return ChipFinish(
      rarity: rarity,
      color: rare,
      seed: type.index,
      child: card,
    );
  }
}

/// The star on the chips marked as お気に入り.
class FavoriteMark extends StatelessWidget {
  const FavoriteMark({super.key, this.size = 20});
  final double size;

  static const color = Color(0xffffd54a);

  @override
  Widget build(BuildContext context) => Icon(
    Icons.star,
    size: size,
    color: color,
    semanticLabel: tr('お気に入り', 'Favorite'),
    shadows: const [
      Shadow(color: Colors.black, blurRadius: 2),
      Shadow(color: Colors.black, blurRadius: 4),
    ],
  );
}

// A dark upper lip and a reflected lower edge seat the glass and GB plate.
const _inset = [
  BoxShadow(color: Colors.black54, offset: Offset(0, -1), blurRadius: 1),
  BoxShadow(color: Colors.white38, offset: Offset(0, 1)),
];

LinearGradient _shell(Color body) => LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  stops: const [0, .012, .03, .79, .97, .975, 1],
  colors: [
    Color.lerp(body, Colors.white, .7)!,
    Color.lerp(body, Colors.white, .32)!,
    body,
    Color.lerp(body, Colors.black, .12)!,
    Color.lerp(body, Colors.black, .26)!,
    Color.lerp(body, Colors.black, .54)!,
    Color.lerp(body, Colors.black, .65)!,
  ],
);

LinearGradient _glass(Color tint) => LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  stops: const [0, .24, .245, .32, .33, .76, 1],
  colors: [
    const Color(0xFF161923),
    const Color(0xFF343945),
    const Color(0xFF1F242E),
    const Color(0xFF272C36),
    const Color(0xFF0B1016),
    Color.lerp(const Color(0xFF090D13), tint, .17)!,
    const Color(0xFF202530),
  ],
);

/// Round emblem in the chip window: a ring in the rarity colour around the
/// category colour, with the category glyph.
class _Emblem extends StatelessWidget {
  const _Emblem({
    required this.size,
    required this.ring,
    required this.raised,
    required this.fill,
    required this.glyph,
    required this.ink,
  });
  final double size;
  final Color ring;
  final bool raised;
  final Color fill;
  final IconData glyph;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    if (raised) {
      return Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(size * .075),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: const [
            BoxShadow(
              color: Colors.black87,
              blurRadius: 3,
              offset: Offset(0, 2),
            ),
          ],
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white,
              ring,
              Color.lerp(ring, Colors.black, .68)!,
              ring,
              Colors.white,
            ],
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.black54, width: .8),
            gradient: RadialGradient(
              center: const Alignment(-.48, -.55),
              radius: .88,
              stops: const [0, .18, .38, .8, 1],
              colors: [
                Color.lerp(fill, Colors.white, .78)!,
                Color.lerp(fill, Colors.white, .18)!,
                fill,
                Color.lerp(fill, Colors.black, .47)!,
                fill,
              ],
            ),
          ),
          child: Icon(
            glyph,
            size: size * .56,
            color: ink,
            shadows: const [
              Shadow(
                offset: Offset(0, 1),
                color: Colors.black54,
                blurRadius: 2,
              ),
            ],
          ),
        ),
      );
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: ring, width: size * 0.09),
        gradient: RadialGradient(
          center: const Alignment(-0.3, -0.3),
          colors: [Color.lerp(fill, Colors.white, 0.35)!, fill],
        ),
      ),
      child: Icon(glyph, size: size * 0.55, color: ink),
    );
  }
}

/// Gold edge connector of a chip: a row of contacts.
class ChipContactsPainter extends CustomPainter {
  const ChipContactsPainter({this.raised = false});
  final bool raised;

  static const Color _gold = Color(0xFFD9B45A);
  static const Color _goldDark = Color(0xFF9C7A2B);

  @override
  void paint(Canvas canvas, Size size) {
    if (raised) {
      final slot = Rect.fromLTWH(0, 0, size.width, size.height * .78);
      canvas.drawRRect(
        RRect.fromRectAndRadius(slot, const Radius.circular(2)),
        Paint()..color = const Color(0xFF160F0D),
      );
      final pitch = size.width / 9;
      final pin = RRect.fromRectAndRadius(
        Rect.fromLTWH(pitch * .15, 1, pitch * .7, slot.height - 2),
        const Radius.circular(.9),
      );
      final gold = Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            _goldDark,
            _gold,
            Color(0xFFFFF6BF),
            Color(0xFFE9AE39),
            _goldDark,
          ],
        ).createShader(pin.outerRect);
      canvas.save();
      for (var i = 0; i < 9; i++) {
        canvas.drawRRect(pin, gold);
        canvas.translate(pitch, 0);
      }
      canvas.restore();
      return;
    }
    const n = 8;
    final gap = size.width * 0.03;
    final w = (size.width - gap * (n + 1)) / n;
    final paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [_gold, _goldDark],
      ).createShader(Offset.zero & size);
    for (var i = 0; i < n; i++) {
      final x = gap + i * (w + gap);
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(x, 0, w, size.height),
          topLeft: const Radius.circular(1),
          topRight: const Radius.circular(1),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(ChipContactsPainter oldDelegate) =>
      raised != oldDelegate.raised;
}
