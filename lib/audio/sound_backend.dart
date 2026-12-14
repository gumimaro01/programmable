import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_soloud/flutter_soloud.dart';

import 'sound.dart';
import 'sounds.dart';

/// Plays the synthesized sounds through SoLoud (flutter_soloud, MIT /
/// zlib): low-latency effects and gapless music loops on Android, iOS
/// and the web build.
class SoLoudSoundBackend implements SoundBackend {
  /// Loudness of the music under the effects.
  static const double musicVolume = 0.45;
  static const double effectVolume = 0.9;
  static const Duration fadeIn = Duration(milliseconds: 1200);
  static const Duration fadeOut = Duration(milliseconds: 700);

  /// Voices that may sound at once. SoLoud's default of 16 fills up in a
  /// boss fight (hits, chips and blasts overlap), and then it silenced the
  /// music to make room.
  static const int maxVoices = 48;

  final _soloud = SoLoud.instance;
  final Map<Sfx, AudioSource> _effects = {};
  final Map<Bgm, AudioSource> _loops = {};
  final Map<Bgm, Future<AudioSource>> _loading = {};
  Bgm? _target;
  SoundHandle? _handle;
  Bgm? _handleTrack;
  double _bgm = 1, _se = 1;

  double get _musicLevel => musicVolume * _bgm;

  @override
  void volumes({required double bgm, required double se}) {
    _bgm = bgm;
    _se = se;
    final h = _handle;
    if (h == null || !_soloud.isInitialized) return;
    if (_soloud.getIsValidVoiceHandle(h)) _soloud.setVolume(h, _musicLevel);
  }

  @override
  Future<void> start() async {
    if (!_soloud.isInitialized) await _soloud.init(bufferSize: 1024);
    _soloud.setMaxActiveVoiceCount(maxVoices);
    // All effects are a few hundred KB together; make them off the UI
    // thread, then load them into the engine.
    final wavs = await compute(_renderAllEffects, null);
    for (final e in wavs.entries) {
      _effects[e.key] = await _soloud.loadMem('se_${e.key.name}.wav', e.value);
    }
  }

  @override
  void play(Sfx s, {Duration delay = Duration.zero}) {
    if (delay > Duration.zero) {
      Timer(delay, () => play(s));
      return;
    }
    final src = _effects[s];
    if (src == null || !_soloud.isInitialized) return;
    try {
      if (_se <= 0) return;
      _soloud.play(src, volume: effectVolume * _se);
    } catch (e) {
      debugPrint('Sound effect $s failed: $e');
    }
  }

  @override
  void music(Bgm? track) {
    _target = track;
    unawaited(_switch(track));
  }

  Future<void> _switch(Bgm? track) async {
    if (!_soloud.isInitialized) return;
    if (track == _handleTrack && _handle != null) return;
    _fadeOutCurrent();
    if (track == null) return;
    final AudioSource src;
    try {
      src = await _load(track);
    } catch (e) {
      debugPrint('Music $track failed: $e');
      return;
    }
    // Another screen may have asked for other music while this one loaded.
    if (_target != track || _handleTrack == track) return;
    _fadeOutCurrent();
    final h = _soloud.play(src, volume: 0, looping: true);
    // The music is never stopped or muted to make room for effects.
    _soloud.setProtectVoice(h, true);
    _soloud.fadeVolume(h, _musicLevel, fadeIn);
    _handle = h;
    _handleTrack = track;
  }

  void _fadeOutCurrent() {
    final h = _handle;
    if (h == null) return;
    _handle = null;
    _handleTrack = null;
    if (!_soloud.getIsValidVoiceHandle(h)) return;
    _soloud.setProtectVoice(h, false);
    _soloud.fadeVolume(h, 0, fadeOut);
    _soloud.scheduleStop(h, fadeOut);
  }

  Future<AudioSource> _load(Bgm track) {
    final ready = _loops[track];
    if (ready != null) return Future.value(ready);
    return _loading[track] ??= () async {
      final wav = await compute(renderBgm, track);
      final src = await _soloud.loadMem('bgm_${track.name}.wav', wav);
      _loops[track] = src;
      _loading.remove(track);
      return src;
    }();
  }

  @override
  void suspend(bool paused) {
    final h = _handle;
    if (h == null || !_soloud.isInitialized) return;
    if (_soloud.getIsValidVoiceHandle(h)) _soloud.setPause(h, paused);
  }
}

Map<Sfx, Uint8List> _renderAllEffects(void _) => {
  for (final s in Sfx.values) s: renderSfx(s),
};
