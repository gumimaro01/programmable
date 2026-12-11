import 'package:flutter/material.dart';

import '../game/game_state.dart';

/// Icons a program file can show in the program list, by the key saved in
/// [SavedFile.icon]. The first one is [defaultFileIcon].
const Map<String, IconData> fileIcons = {
  defaultFileIcon: Icons.insert_drive_file_outlined,
  'description': Icons.description_outlined,
  'folder': Icons.folder_outlined,
  'code': Icons.code,
  'terminal': Icons.terminal,
  'memory': Icons.memory,
  'developer_board': Icons.developer_board,
  'storage': Icons.storage,
  'dns': Icons.dns_outlined,
  'router': Icons.router_outlined,
  'hub': Icons.hub_outlined,
  'lan': Icons.lan_outlined,
  'cable': Icons.cable,
  'sd_card': Icons.sd_card_outlined,
  'save': Icons.save_outlined,
  'bug': Icons.bug_report_outlined,
  'build': Icons.build_outlined,
  'settings': Icons.settings_outlined,
  'smart_toy': Icons.smart_toy_outlined,
  'precision': Icons.precision_manufacturing_outlined,
  'bolt': Icons.bolt,
  'fire': Icons.local_fire_department_outlined,
  'whatshot': Icons.whatshot,
  'water': Icons.water_drop_outlined,
  'snow': Icons.ac_unit,
  'eco': Icons.eco_outlined,
  'park': Icons.park_outlined,
  'flower': Icons.filter_vintage_outlined,
  'sun': Icons.wb_sunny_outlined,
  'moon': Icons.nightlight_outlined,
  'cloud': Icons.cloud_outlined,
  'storm': Icons.thunderstorm_outlined,
  'star': Icons.star_outline,
  'heart': Icons.favorite_border,
  'diamond': Icons.diamond_outlined,
  'auto_awesome': Icons.auto_awesome_outlined,
  'shield': Icons.shield_outlined,
  'security': Icons.security,
  'lock': Icons.lock_outline,
  'key': Icons.key_outlined,
  'rocket': Icons.rocket_launch_outlined,
  'gamepad': Icons.sports_esports_outlined,
  'game': Icons.videogame_asset_outlined,
  'casino': Icons.casino_outlined,
  'extension': Icons.extension_outlined,
  'psychology': Icons.psychology_outlined,
  'science': Icons.science_outlined,
  'biotech': Icons.biotech_outlined,
  'virus': Icons.coronavirus_outlined,
  'healing': Icons.healing_outlined,
  'medical': Icons.medical_services_outlined,
  'martial': Icons.sports_martial_arts,
  'gavel': Icons.gavel,
  'hardware': Icons.hardware_outlined,
  'handyman': Icons.handyman_outlined,
  'pets': Icons.pets,
  'rabbit': Icons.cruelty_free_outlined,
  'nature': Icons.emoji_nature_outlined,
  'radar': Icons.radar,
  'target': Icons.gps_fixed,
  'track': Icons.track_changes,
  'infinity': Icons.all_inclusive,
  'loop': Icons.loop,
  'repeat': Icons.repeat,
  'shuffle': Icons.shuffle,
  'sync': Icons.sync,
  'swap': Icons.swap_horiz,
  'speed': Icons.speed,
  'timer': Icons.timer_outlined,
  'hourglass': Icons.hourglass_empty,
  'alarm': Icons.alarm,
  'trending': Icons.trending_up,
  'insights': Icons.insights,
  'chart': Icons.bar_chart,
  'pie': Icons.pie_chart_outline,
  'trophy': Icons.emoji_events_outlined,
  'medal': Icons.military_tech_outlined,
  'premium': Icons.workspace_premium_outlined,
  'flag': Icons.flag_outlined,
  'pin': Icons.push_pin_outlined,
  'bookmark': Icons.bookmark_border,
  'lightbulb': Icons.lightbulb_outline,
  'book': Icons.book_outlined,
  'school': Icons.school_outlined,
  'music': Icons.music_note_outlined,
  'headphones': Icons.headphones_outlined,
  'camera': Icons.camera_alt_outlined,
  'palette': Icons.palette_outlined,
  'brush': Icons.brush_outlined,
  'visibility': Icons.visibility_outlined,
  'face': Icons.face_outlined,
  'smile': Icons.sentiment_satisfied_alt_outlined,
  'anchor': Icons.anchor,
  'flight': Icons.flight_outlined,
  'car': Icons.directions_car_outlined,
  'train': Icons.train_outlined,
  'map': Icons.map_outlined,
  'explore': Icons.explore_outlined,
  'public': Icons.public,
  'wifi': Icons.wifi,
  'battery': Icons.battery_charging_full,
  'power': Icons.power_settings_new,
  'coffee': Icons.local_cafe_outlined,
  'cake': Icons.cake_outlined,
  'pizza': Icons.local_pizza_outlined,
  'icecream': Icons.icecream_outlined,
  'cart': Icons.shopping_cart_outlined,
  'gift': Icons.redeem_outlined,
  'home': Icons.home_outlined,
};

/// The icon for [key], or the default file icon for an unknown key.
IconData fileIconOf(String key) =>
    fileIcons[key] ?? fileIcons[defaultFileIcon]!;

/// Icon colours a program file can have, by [SavedFile.color]. Index 0
/// follows the theme's accent colour.
const List<Color?> fileColors = [
  null,
  Color(0xFFE53935), // red
  Color(0xFFFB8C00), // orange
  Color(0xFFFDD835), // yellow
  Color(0xFF43A047), // green
  Color(0xFF00ACC1), // cyan
  Color(0xFF1E88E5), // blue
  Color(0xFF8E24AA), // purple
  Color(0xFFD81B60), // pink
  Color(0xFF8D6E63), // brown
  Color(0xFF9E9E9E), // grey
];

/// The colour for index [i], with [accent] for index 0 or an unknown index.
Color fileColorOf(int i, Color accent) =>
    (i > 0 && i < fileColors.length ? fileColors[i] : null) ?? accent;
