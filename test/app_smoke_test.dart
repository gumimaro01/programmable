import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/main.dart';

void main() {
  testWidgets('start a battle, see floor and retreat to result', (
    tester,
  ) async {
    await tester.pumpWidget(const ProgrammableApp());
    await tester.tap(find.text('バトル開始'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('FLOOR 1 / 1000'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.tap(find.text('帰還'));
    await tester.pumpAndSettle();
    expect(find.text('RUN COMPLETE'), findsOneWidget);
    expect(find.byType(FilledButton), findsWidgets);
  });
}
