import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

/// ID-only data transfer (引き継ぎ, spec on Notion, 5.7).
///
/// The old device uploads its save under a fresh random ID and locks itself
/// on the transfer screen. A new device that enters the ID downloads the
/// data, writes it over its own, and deletes the upload, so each ID works
/// once. Entering the same ID on the old device deletes the upload and
/// unlocks it instead.

/// Characters used in transfer IDs: upper-case letters and digits without
/// the easily confused 0 O 1 I L.
const transferIdAlphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

/// Length of a transfer ID without hyphens.
const transferIdLength = 16;

/// A fresh transfer ID like `K7QF-M3XA-9PRT-W4HC`, from a cryptographically
/// secure random source.
String newTransferId([math.Random? random]) {
  final r = random ?? math.Random.secure();
  final chars = [
    for (var i = 0; i < transferIdLength; i++)
      transferIdAlphabet[r.nextInt(transferIdAlphabet.length)],
  ].join();
  return formatTransferId(chars);
}

/// [raw] in groups of four with hyphens.
String formatTransferId(String raw) {
  final parts = <String>[];
  for (var i = 0; i < raw.length; i += 4) {
    parts.add(raw.substring(i, math.min(i + 4, raw.length)));
  }
  return parts.join('-');
}

/// Cleans up a typed or pasted ID: full-width to half-width, upper case,
/// hyphens and spaces optional. Returns the hyphenated ID, or null if it
/// cannot be a transfer ID.
String? normalizeTransferId(String input) {
  final buf = StringBuffer();
  for (final rune in input.runes) {
    var c = rune;
    // Full-width ASCII (！ to ～) to half-width.
    if (c >= 0xFF01 && c <= 0xFF5E) c -= 0xFEE0;
    final ch = String.fromCharCode(c).toUpperCase();
    if (ch == '-' || ch == ' ' || ch == '　' || ch == 'ー') continue;
    if (ch.trim().isEmpty) continue;
    buf.write(ch);
  }
  final s = buf.toString();
  if (s.length != transferIdLength) return null;
  for (final ch in s.split('')) {
    if (!transferIdAlphabet.contains(ch)) return null;
  }
  return formatTransferId(s);
}

/// An upload waiting for its new device.
class TransferUpload {
  const TransferUpload({required this.data, required this.savedAt});

  /// The game's save data (GameState.toJson(forTransfer: true)).
  final Map<String, Object?> data;
  final DateTime savedAt;
}

/// Thrown when the server cannot be reached or refuses a request.
class TransferException implements Exception {
  const TransferException(this.message);
  final String message;
  @override
  String toString() => 'TransferException: $message';
}

/// Where uploads are kept.
abstract class TransferService {
  /// Uploads [data] under [id]. Throws [TransferException] on failure.
  Future<void> upload(String id, Map<String, Object?> data);

  /// The upload under [id], or null if there is none (wrong, used or
  /// cancelled ID). Throws [TransferException] when offline.
  Future<TransferUpload?> fetch(String id);

  /// Deletes the upload under [id] (after a restore, or a cancel).
  Future<void> delete(String id);

  /// Whether this build talks to a real server. The stub only works
  /// inside one running app.
  bool get isRemote;
}

/// Keeps uploads in memory. Stands in for Firebase until it is set up:
/// the flow works end to end on one device, but nothing reaches another
/// device.
class LocalTransferService implements TransferService {
  LocalTransferService({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final Map<String, TransferUpload> _uploads = {};

  /// When true, every call fails as if offline (for tests).
  bool offline = false;

  void _check() {
    if (offline) throw const TransferException('offline');
  }

  @override
  bool get isRemote => false;

  @override
  Future<void> upload(String id, Map<String, Object?> data) async {
    _check();
    // Round-trip through JSON so later changes to the game do not leak in.
    _uploads[id] = TransferUpload(
      data: (jsonDecode(jsonEncode(data)) as Map).cast<String, Object?>(),
      savedAt: _clock(),
    );
  }

  @override
  Future<TransferUpload?> fetch(String id) async {
    _check();
    return _uploads[id];
  }

  @override
  Future<void> delete(String id) async {
    _check();
    _uploads.remove(id);
  }
}

/// Firebase settings, passed at build time:
///
/// ```sh
/// flutter run \
///   --dart-define=FIREBASE_PROJECT_ID=your-project \
///   --dart-define=FIREBASE_API_KEY=your-web-api-key
/// ```
///
/// TODO(owner): create the Firebase project, turn on Anonymous sign-in and
/// Cloud Firestore (asia-northeast1), deploy firebase/firestore.rules, add a
/// TTL policy on `transfers.expireAt`, then build with the two defines.
/// Without them the app uses [LocalTransferService].
class FirebaseConfig {
  const FirebaseConfig({required this.projectId, required this.apiKey});

  final String projectId;
  final String apiKey;

  /// The settings from `--dart-define`, or null when they are missing.
  static FirebaseConfig? fromEnvironment() {
    const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
    const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
    if (projectId.isEmpty || apiKey.isEmpty) return null;
    return const FirebaseConfig(projectId: projectId, apiKey: apiKey);
  }
}

/// Firebase Anonymous Auth + Cloud Firestore over their REST APIs, so the
/// app needs no native Firebase SDK or config files. One document per
/// upload in `transfers/{id}`.
class FirestoreTransferService implements TransferService {
  FirestoreTransferService(this.config, {http.Client? client})
    : _client = client ?? http.Client();

  final FirebaseConfig config;
  final http.Client _client;

  /// Uploads not picked up within this time are deleted by the TTL policy.
  static const keepFor = Duration(days: 365 * 5);

  static const collection = 'transfers';

  String? _idToken;
  DateTime? _tokenExpires;

  @override
  bool get isRemote => true;

  Uri _doc(String id) => Uri.parse(
    'https://firestore.googleapis.com/v1/projects/${config.projectId}'
    '/databases/(default)/documents/$collection/${Uri.encodeComponent(id)}',
  );

  /// Signs in anonymously (once per hour) and returns the ID token.
  Future<String> _token() async {
    final token = _idToken;
    final expires = _tokenExpires;
    if (token != null && expires != null && DateTime.now().isBefore(expires)) {
      return token;
    }
    final res = await _send(
      () => _client.post(
        Uri.parse(
          'https://identitytoolkit.googleapis.com/v1/accounts:signUp'
          '?key=${config.apiKey}',
        ),
        headers: {'Content-Type': 'application/json; charset=utf-8'},
        body: jsonEncode({'returnSecureToken': true}),
      ),
    );
    if (res.statusCode != 200) {
      throw TransferException('sign-in failed: ${res.statusCode}');
    }
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final seconds = int.tryParse('${body['expiresIn']}') ?? 3600;
    _idToken = body['idToken'] as String;
    _tokenExpires = DateTime.now().add(Duration(seconds: seconds - 300));
    return _idToken!;
  }

  Future<Map<String, String>> _headers() async => {
    'Authorization': 'Bearer ${await _token()}',
    'Content-Type': 'application/json; charset=utf-8',
  };

  Future<http.Response> _send(Future<http.Response> Function() request) async {
    try {
      return await request().timeout(const Duration(seconds: 15));
    } catch (e) {
      throw TransferException('network: $e');
    }
  }

  @override
  Future<void> upload(String id, Map<String, Object?> data) async {
    final now = DateTime.now().toUtc();
    final uri = Uri.parse(
      'https://firestore.googleapis.com/v1/projects/${config.projectId}'
      '/databases/(default)/documents/$collection'
      '?documentId=${Uri.encodeComponent(id)}',
    );
    final headers = await _headers();
    final res = await _send(
      () => _client.post(
        uri,
        headers: headers,
        body: jsonEncode({
          'fields': {
            'data': {'stringValue': jsonEncode(data)},
            'createdAt': {'timestampValue': now.toIso8601String()},
            'expireAt': {'timestampValue': now.add(keepFor).toIso8601String()},
          },
        }),
      ),
    );
    if (res.statusCode != 200) {
      throw TransferException('upload failed: ${res.statusCode}');
    }
  }

  @override
  Future<TransferUpload?> fetch(String id) async {
    final headers = await _headers();
    final res = await _send(() => _client.get(_doc(id), headers: headers));
    if (res.statusCode == 404) return null;
    if (res.statusCode != 200) {
      throw TransferException('fetch failed: ${res.statusCode}');
    }
    final fields =
        (jsonDecode(res.body) as Map<String, dynamic>)['fields']
            as Map<String, dynamic>;
    final raw = (fields['data'] as Map)['stringValue'] as String;
    final created = (fields['createdAt'] as Map?)?['timestampValue'];
    return TransferUpload(
      data: (jsonDecode(raw) as Map).cast<String, Object?>(),
      savedAt: DateTime.tryParse('$created')?.toLocal() ?? DateTime.now(),
    );
  }

  @override
  Future<void> delete(String id) async {
    final headers = await _headers();
    final res = await _send(() => _client.delete(_doc(id), headers: headers));
    if (res.statusCode != 200 && res.statusCode != 404) {
      throw TransferException('delete failed: ${res.statusCode}');
    }
  }
}
