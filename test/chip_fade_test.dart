import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/main.dart';

void main() {
  testWidgets('chip routes fade through opaque black in both directions', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    await t.pumpWidget(RepaintBoundary(key: key, child: ProgrammableApp()));
    await t.tap(find.text('チップ一覧'));
    await t.pumpAndSettle();

    Future<void> checkFade(String label) async {
      await t.pump();
      await t.pump(const Duration(milliseconds: 150));
      final boundary =
          key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final pixel = await t.runAsync(() async {
        final image = await boundary.toImage();
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        final rgba = data!.getUint32((image.width * 400 + 195) * 4);
        image.dispose();
        return rgba;
      });
      expect(pixel, 0x000000ff, reason: label);
      await t.pumpAndSettle();
    }

    for (final id in ['synthesize', 'archive']) {
      await t.tap(find.byKey(Key(id)));
      await checkFade('open $id');
      await t.pageBack();
      await checkFade('close $id');
    }
  });
}
