import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../battle/balance.dart';

/// Placeholder enemy silhouette drawn with simple vector shapes.
/// Bigger for bosses; flashes when hit.
class EnemyPainter extends CustomPainter {
  EnemyPainter({
    required this.floor,
    required this.rank,
    required this.hitFlash,
  });

  final int floor;
  final EnemyRank rank;
  final double hitFlash;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = switch (rank) {
      EnemyRank.normal => 0.28,
      EnemyRank.midBoss => 0.36,
      EnemyRank.boss => 0.44,
    };
    final r = math.min(size.width, size.height) * scale;
    final c = size.center(Offset.zero);
    final shake = hitFlash * 4 * math.sin(hitFlash * 40);
    final center = c.translate(shake, 0);

    // Body: polygon whose side count changes with the floor.
    final sides = 5 + floor % 4;
    final path = Path();
    for (var i = 0; i < sides; i++) {
      final a = -math.pi / 2 + i * 2 * math.pi / sides;
      final p = center + Offset(math.cos(a), math.sin(a)) * r;
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    path.close();
    final body = Color.lerp(
      const Color(0xFF333333),
      Colors.white,
      hitFlash * 0.6,
    )!;
    canvas.drawPath(path, Paint()..color = body);

    // Eyes.
    final eye = Paint()..color = Colors.white;
    canvas.drawRect(
      Rect.fromCenter(
        center: center.translate(-r * 0.3, -r * 0.1),
        width: r * 0.22,
        height: r * 0.1,
      ),
      eye,
    );
    canvas.drawRect(
      Rect.fromCenter(
        center: center.translate(r * 0.3, -r * 0.1),
        width: r * 0.22,
        height: r * 0.1,
      ),
      eye,
    );
  }

  @override
  bool shouldRepaint(EnemyPainter old) =>
      old.floor != floor || old.rank != rank || old.hitFlash != hitFlash;
}
