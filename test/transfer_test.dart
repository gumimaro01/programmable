import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/main.dart';
import 'package:programmable/services/services.dart';
import 'package:programmable/services/transfer_service.dart';
import 'package:programmable/ui/transfer_screens.dart';

void main() {
  group('transfer IDs', () {
    test('16 characters in groups of four, no 0 O 1 I L', () {
      final r = math.Random(1);
      for (var i = 0; i < 200; i++) {
        final id = newTransferId(r);
        expect(id, matches(RegExp(r'^[A-Z2-9]{4}(-[A-Z2-9]{4}){3}$')));
        expect(id, isNot(matches(RegExp('[01OIL]'))));
      }
    });

    test('typed IDs are cleaned up', () {
      expect(normalizeTransferId('k7qf-m3xa-9prt-w4hc'), 'K7QF-M3XA-9PRT-W4HC');
      expect(normalizeTransferId('K7QFM3XA9PRTW4HC'), 'K7QF-M3XA-9PRT-W4HC');
      expect(normalizeTransferId('Ｋ７ＱＦ　Ｍ３ＸＡ ９ＰＲＴ－Ｗ４ＨＣ'), 'K7QF-M3XA-9PRT-W4HC');
      expect(normalizeTransferId('K7QF-M3XA-9PRT'), isNull);
      expect(normalizeTransferId('K7QF-M3XA-9PRT-W4H0'), isNull);
    });
  });

  group('game state', () {
    test('one upload a day', () {
      final s = GameState(clock: () => DateTime.utc(2026, 12, 10, 3));
      expect(s.transferUploadError(), isNull);
      s
        ..beginTransfer('AAAA-AAAA-AAAA-AAAA')
        ..cancelTransfer();
      expect(s.transferUploadError(), isNotNull);
    });

    test('restoring keeps this device ad removal', () {
      final old = GameState(gold: 9999, chips: 15, bestFloor: 300)
        ..setAdsRemoved(true);
      final fresh = GameState()..setAdsRemoved(false);
      fresh.restoreFromTransfer(old.toJson(forTransfer: true));
      expect(fresh.gold, 9999);
      expect(fresh.chips, 15);
      expect(fresh.bestFloor, 300);
      expect(fresh.adsRemoved, isFalse);
    });

    test('five wrong IDs lock entry for an hour', () {
      var now = DateTime.utc(2026, 12, 10, 3);
      final s = GameState(clock: () => now);
      for (var i = 0; i < 4; i++) {
        s.recordTransferFailure();
      }
      expect(s.transferInputLocked, isFalse);
      s.recordTransferFailure();
      expect(s.transferInputLocked, isTrue);
      now = now.add(const Duration(minutes: 61));
      expect(s.transferInputLocked, isFalse);
    });
  });

  group('screens', () {
    Future<void> openSettings(WidgetTester tester) async {
      await tester.tap(find.byTooltip('設定'));
      await tester.pumpAndSettle();
      // The data section is at the bottom of the settings list.
      await tester.scrollUntilVisible(
        find.byKey(const Key('transfer-start')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
    }

    testWidgets(
      'old device: confirm, upload, lock; same ID unlocks; ID then unusable',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.5;
        addTearDown(tester.view.reset);
        final server = LocalTransferService();
        final state = GameState(gold: 4321);
        await tester.pumpWidget(
          ProgrammableApp(
            state: state,
            services: AppServices(transfer: server),
          ),
        );
        await openSettings(tester);
        await tester.tap(find.text('引き継ぎ'));
        await tester.pumpAndSettle();
        expect(find.text('引き継ぎを開始しますか？'), findsOneWidget);
        await tester.tap(find.text('はい'));
        await tester.pumpAndSettle();

        final id = state.pendingTransferId!;
        expect(await server.fetch(id), isNotNull);
        expect(find.byType(TransferLockScreen), findsOneWidget);
        expect(find.byType(NavigationBar), findsNothing);
        expect(find.text(id), findsOneWidget);

        // Still locked after a restart.
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          ProgrammableApp(
            state: GameState()..restore(state.toJson()),
            services: AppServices(transfer: server),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(TransferLockScreen), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('cancelTransferField')),
          'WRON-GIDW-RONG-IDXX',
        );
        await tester.tap(find.text('この端末に戻す').last);
        await tester.pumpAndSettle();
        expect(find.text('ID が違います'), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('cancelTransferField')),
          id.toLowerCase().replaceAll('-', ''),
        );
        await tester.tap(find.text('この端末に戻す').last);
        await tester.pumpAndSettle();
        expect(find.byType(TransferLockScreen), findsNothing);
        expect(find.byType(NavigationBar), findsOneWidget);
        expect(await server.fetch(id), isNull);
      },
    );

    testWidgets('upload failure keeps the device unlocked', (tester) async {
      final server = LocalTransferService()..offline = true;
      final state = GameState();
      await tester.pumpWidget(
        ProgrammableApp(
          state: state,
          services: AppServices(transfer: server),
        ),
      );
      await openSettings(tester);
      await tester.scrollUntilVisible(
        find.text('引き継ぎ'),
        140,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('引き継ぎ'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('はい'));
      await tester.pumpAndSettle();
      expect(state.pendingTransferId, isNull);
      expect(find.text('通信できませんでした'), findsOneWidget);
    });

    testWidgets('new device: enter ID, confirm, data overwritten', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      final server = LocalTransferService();
      final old = GameState(gold: 77777, chips: 20, bestFloor: 250);
      const id = 'K7QF-M3XA-9PRT-W4HC';
      await server.upload(id, old.toJson(forTransfer: true));

      final state = GameState(gold: 1);
      await tester.pumpWidget(
        ProgrammableApp(
          state: state,
          services: AppServices(transfer: server),
        ),
      );
      await openSettings(tester);
      await tester.ensureVisible(find.text('ID を入力して引き継ぐ'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ID を入力して引き継ぐ'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('restoreIdField')),
        'AAAA-AAAA-AAAA-AAAA',
      );
      await tester.tap(find.text('確認'));
      await tester.pumpAndSettle();
      expect(find.text('この ID は使えません'), findsOneWidget);
      expect(state.transferFailures, 1);

      await tester.enterText(
        find.byKey(const Key('restoreIdField')),
        'k7qfm3xa9prtw4hc',
      );
      await tester.tap(find.text('確認'));
      await tester.pumpAndSettle();
      expect(find.textContaining('最高到達 250F'), findsOneWidget);
      expect(find.textContaining('上書き'), findsOneWidget);
      await tester.tap(find.text('引き継ぐ'));
      await tester.pumpAndSettle();
      expect(state.gold, 77777);
      expect(state.chips, 20);
      expect(await server.fetch(id), isNull);
      expect(find.byType(NavigationBar), findsOneWidget);
    });

    testWidgets('old device unlocks with a fresh game once the data is taken', (
      tester,
    ) async {
      final server = LocalTransferService();
      const id = 'K7QF-M3XA-9PRT-W4HC';
      final state = GameState(gold: 5555)..beginTransfer(id);
      await server.upload(id, state.toJson(forTransfer: true));
      await tester.pumpWidget(
        ProgrammableApp(
          state: state,
          services: AppServices(transfer: server),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('引き継ぎが終わったか確認'));
      await tester.pumpAndSettle();
      expect(find.text('まだ引き継がれていません'), findsOneWidget);

      await server.delete(id); // the new device took it
      await tester.tap(find.text('引き継ぎが終わったか確認'));
      await tester.pumpAndSettle();
      expect(find.text('引き継ぎが完了しました'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(state.pendingTransferId, isNull);
      expect(state.gold, GameState().gold);
      expect(find.byType(NavigationBar), findsOneWidget);
    });
  });

  group('Firestore REST', () {
    test('upload, fetch and delete go to transfers/{id}', () async {
      final docs = <String, String>{};
      http.Response json(String body) => http.Response.bytes(
        utf8.encode(body),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
      final client = MockClient((req) async {
        final url = req.url.toString();
        if (url.contains('accounts:signUp')) {
          expect(req.url.queryParameters['key'], 'key');
          return http.Response(
            jsonEncode({'idToken': 'tok', 'expiresIn': '3600'}),
            200,
          );
        }
        expect(req.headers['Authorization'], 'Bearer tok');
        expect(url, contains('/projects/proj/databases/(default)/documents/'));
        if (req.method == 'POST') {
          final id = req.url.queryParameters['documentId']!;
          docs[id] = req.body;
          return json(req.body);
        }
        final id = Uri.decodeComponent(req.url.pathSegments.last);
        if (req.method == 'GET') {
          final body = docs[id];
          return body == null ? http.Response('{}', 404) : json(body);
        }
        if (req.method == 'DELETE') {
          docs.remove(id);
          return http.Response('{}', 200);
        }
        return http.Response('', 400);
      });
      final service = FirestoreTransferService(
        const FirebaseConfig(projectId: 'proj', apiKey: 'key'),
        client: client,
      );
      const id = 'K7QF-M3XA-9PRT-W4HC';
      final data = GameState(gold: 42).toJson(forTransfer: true);
      await service.upload(id, data);
      final fields = (jsonDecode(docs[id]!) as Map)['fields'] as Map;
      expect(fields.keys, containsAll(['data', 'createdAt', 'expireAt']));
      final got = await service.fetch(id);
      expect(got!.data['gold'], 42);
      await service.delete(id);
      expect(await service.fetch(id), isNull);
    });

    test('server errors become TransferException', () async {
      final service = FirestoreTransferService(
        const FirebaseConfig(projectId: 'p', apiKey: 'k'),
        client: MockClient((_) async => http.Response('nope', 500)),
      );
      expect(
        service.fetch('K7QF-M3XA-9PRT-W4HC'),
        throwsA(isA<TransferException>()),
      );
    });

    test('without dart-defines the app uses the local stub', () {
      expect(FirebaseConfig.fromEnvironment(), isNull);
      expect(
        AppServices.fromEnvironment().transfer,
        isA<LocalTransferService>(),
      );
    });
  });
}
