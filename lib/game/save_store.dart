import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'game_state.dart';

/// Where the save data lives. The game only saves on the device.
abstract class SaveStore {
  Future<String?> read();
  Future<void> write(String data);
  Future<void> clear();
}

/// Saves to the device with shared_preferences (NSUserDefaults on iOS,
/// SharedPreferences on Android, localStorage on the web build).
class PrefsSaveStore implements SaveStore {
  static const key = 'programmable.save';

  /// Where an unreadable save is kept, so a bug never silently erases it.
  static const brokenKey = 'programmable.save.broken';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  @override
  Future<String?> read() async => (await _prefs).getString(key);

  @override
  Future<void> write(String data) async => (await _prefs).setString(key, data);

  @override
  Future<void> clear() async => (await _prefs).remove(key);

  Future<void> keepBroken(String data) async =>
      (await _prefs).setString(brokenKey, data);
}

/// Keeps save data in memory. For tests.
class MemorySaveStore implements SaveStore {
  MemorySaveStore([this.data]);
  String? data;

  @override
  Future<String?> read() async => data;

  @override
  Future<void> write(String data) async => this.data = data;

  @override
  Future<void> clear() async => data = null;
}

/// Loads the saved game from [store], or a new game if there is none or
/// it cannot be read.
Future<GameState> loadGame(SaveStore store) async {
  final state = GameState();
  final raw = await store.read();
  if (raw == null) return state;
  try {
    state.restore((jsonDecode(raw) as Map).cast<String, Object?>());
  } catch (e) {
    debugPrint('Could not load save data, starting a new game: $e');
    if (store is PrefsSaveStore) await store.keepBroken(raw);
    return GameState();
  }
  return state;
}

/// Writes [state] to [store] every time it changes.
class GameAutosave {
  GameAutosave(this.state, this.store) {
    state.addListener(_onChange);
  }

  final GameState state;
  final SaveStore store;
  Future<void> _last = Future.value();

  void _onChange() {
    final data = jsonEncode(state.toJson());
    // Chain writes so they land in order.
    _last = _last.then((_) => store.write(data)).catchError((Object e) {
      debugPrint('Could not save: $e');
    });
  }

  /// Completes when every pending write has finished.
  Future<void> flush() => _last;

  void dispose() => state.removeListener(_onChange);
}
