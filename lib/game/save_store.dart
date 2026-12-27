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
  if (raw == null) {
    return state
      ..needsTutorial = true
      ..needsChipTutorial = true;
  }
  try {
    state.restore((jsonDecode(raw) as Map).cast<String, Object?>());
  } catch (e) {
    debugPrint('Could not load save data, starting a new game: $e');
    if (store is PrefsSaveStore) {
      try {
        await store.keepBroken(raw);
      } catch (e) {
        debugPrint('Could not keep the broken save: $e');
      }
    }
    return GameState();
  }
  return state;
}

/// Loads the game from [store] for app startup, and never fails.
///
/// If the device storage cannot be used (Safari throws when website data
/// is blocked) or does not answer within [timeout], the game starts as a
/// new game kept in memory, so the app still opens instead of a blank page.
Future<(GameState, SaveStore)> openGame(
  SaveStore store, {
  Duration timeout = const Duration(seconds: 3),
}) async {
  try {
    return (await loadGame(store).timeout(timeout), store);
  } catch (e) {
    debugPrint('Device storage is not available, not saving: $e');
    return (GameState(), MemorySaveStore());
  }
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
