import 'package:flutter/widgets.dart';

import 'sounds.dart';

export 'sounds.dart'
    show
        Sfx,
        Bgm,
        revealFor,
        downFor,
        defeatHold,
        alertFor,
        alertSeconds,
        battleMusic,
        blastsFor,
        vanishSeconds;

/// Plays the sounds: the part that talks to the audio engine. The game
/// uses [SoLoudSoundBackend] (sound_backend.dart); tests run without one.
abstract class SoundBackend {
  /// Starts the engine and gets the sound effects ready.
  Future<void> start();

  /// Plays [s], after [delay] if given.
  void play(Sfx s, {Duration delay = Duration.zero});

  /// Cross-fades to [track], or fades out with null.
  void music(Bgm? track);

  /// Pauses / resumes everything (app sent to the background and back).
  void suspend(bool paused);

  /// Music and effect loudness, 0..1 (設定 → 音量).
  void volumes({required double bgm, required double se});
}

/// The game's sound: effects, the music for the screen on top, and the
/// BGM / 効果音 switches (設定 → サウンド).
///
/// Nothing plays until [unlock], called on the player's first touch
/// (browsers and iPhone Safari allow no sound before one).
class Sound {
  Sound({this.backend, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  /// The sound used by every screen. Silent until main() gives it a backend.
  static Sound instance = Sound();

  /// Shorthand for `Sound.instance.play(s)`.
  static void fx(Sfx s) => instance.play(s);

  SoundBackend? backend;
  final DateTime Function() _clock;

  bool _unlocked = false;
  bool _paused = false;
  bool _bgmOn = true;

  bool get unlocked => _unlocked;

  bool get bgmOn => _bgmOn;
  set bgmOn(bool v) {
    if (_bgmOn == v) return;
    _bgmOn = v;
    _updateMusic();
  }

  bool seOn = true;

  double _bgmVolume = 1, _seVolume = 1;
  double get bgmVolume => _bgmVolume;
  double get seVolume => _seVolume;

  /// Sets the music and effect loudness (0..1).
  void setVolumes({required double bgm, required double se}) {
    if (bgm == _bgmVolume && se == _seVolume) return;
    _bgmVolume = bgm;
    _seVolume = se;
    if (_unlocked) backend?.volumes(bgm: bgm, se: se);
  }

  /// The last effects played, newest last (for tests and debugging).
  final List<Sfx> played = [];

  /// Music now asked for (after the switches), or null for silence.
  Bgm? playing;

  final Map<Sfx, DateTime> _last = {};
  DateTime? _lastAny;

  /// The shortest gap between two plays of one effect. Battle hits and the
  /// gacha typing can fire every frame; this keeps them from buzzing.
  static const Map<Sfx, Duration> minGap = {
    Sfx.typeTick: Duration(milliseconds: 55),
    Sfx.hit: Duration(milliseconds: 80),
    Sfx.heavyHit: Duration(milliseconds: 110),
    Sfx.chipRun: Duration(milliseconds: 120),
    Sfx.timeWarn: Duration(milliseconds: 500),
    Sfx.comboBig: Duration(milliseconds: 400),
    Sfx.comboMax: Duration(milliseconds: 1500),
  };

  /// The rising steps of the combo share one gap: a fast program takes
  /// several of them a second.
  static const Set<Sfx> _comboSteps = {
    Sfx.comboUp1,
    Sfx.comboUp2,
    Sfx.comboUp3,
    Sfx.comboUp4,
  };
  DateTime? _lastComboStep;

  /// Small interface blips. They are dropped when another effect has just
  /// played, so opening the gacha screen right after its button does not
  /// stack a click on top of the charge-up.
  static const Set<Sfx> minor = {Sfx.tap, Sfx.open, Sfx.back, Sfx.tab};

  /// Plays [s] now, or after [delay] (to let an earlier sound finish).
  void play(Sfx s, {Duration delay = Duration.zero}) {
    if (!seOn || _paused) return;
    final now = _clock();
    final gap =
        minGap[s] ??
        (s.cue == null
            ? const Duration(milliseconds: 40)
            : const Duration(milliseconds: 85));
    final last = _last[s];
    if (last != null && now.difference(last) < gap) return;
    if (_comboSteps.contains(s)) {
      final step = _lastComboStep;
      if (step != null &&
          now.difference(step) < const Duration(milliseconds: 160)) {
        return;
      }
      _lastComboStep = now;
    }
    if (minor.contains(s) &&
        _lastAny != null &&
        now.difference(_lastAny!) < const Duration(milliseconds: 150)) {
      return;
    }
    _last[s] = now;
    _lastAny = now;
    played.add(s);
    if (played.length > 64) played.removeAt(0);
    if (!_unlocked) return;
    if (_ready) {
      backend?.play(s, delay: delay);
    } else {
      // The engine is still starting (the first tap on the web): play it
      // once the effects are loaded, unless that takes too long.
      _waiting.add((s, now));
    }
  }

  /// Whether the engine has started and the effects are loaded.
  bool _ready = false;
  final List<(Sfx, DateTime)> _waiting = [];

  /// Effects asked for while starting are dropped if older than this.
  static const Duration maxWait = Duration(milliseconds: 1500);

  /// Starts the engine and the music: at launch on phones, after the
  /// player's first touch on the web.
  Future<void> unlock() async {
    if (_unlocked) return;
    _unlocked = true;
    try {
      await backend?.start();
      backend?.volumes(bgm: _bgmVolume, se: _seVolume);
    } catch (e) {
      // No sound is better than no game.
      debugPrint('Sound could not start: $e');
      backend = null;
    }
    _ready = true;
    final now = _clock();
    for (final (s, at) in _waiting) {
      if (!_paused && now.difference(at) <= maxWait) backend?.play(s);
    }
    _waiting.clear();
    _sentMusic = null;
    _updateMusic();
  }

  /// App to the background (true) and back (false).
  void suspend(bool paused) {
    if (_paused == paused) return;
    _paused = paused;
    if (_unlocked) backend?.suspend(paused);
  }

  // ---- music zones ----------------------------------------------------------

  final List<(Object, Bgm?)> _zones = [];
  Bgm? _sentMusic;

  /// The music the newest [BgmZone] on screen asks for.
  Bgm? get wanted => _zones.isEmpty ? null : _zones.last.$2;

  void enterZone(Object owner, Bgm? track) {
    _zones.add((owner, track));
    _updateMusic();
  }

  void updateZone(Object owner, Bgm? track) {
    final i = _zones.indexWhere((z) => identical(z.$1, owner));
    if (i < 0) return;
    _zones[i] = (owner, track);
    _updateMusic();
  }

  void leaveZone(Object owner) {
    _zones.removeWhere((z) => identical(z.$1, owner));
    _updateMusic();
  }

  void _updateMusic() {
    playing = _bgmOn ? wanted : null;
    if (!_unlocked || playing == _sentMusic) return;
    _sentMusic = playing;
    backend?.music(playing);
  }
}

/// For a screen's [State]: plays [music] while this screen is the newest
/// one asking for music, and the music of the screen under it again when it
/// closes. Call [musicChanged] when [music] changes.
mixin MusicZone<T extends StatefulWidget> on State<T> {
  /// The loop for this screen, or null for silence.
  Bgm? get music;

  @override
  void initState() {
    super.initState();
    Sound.instance.enterZone(this, music);
  }

  void musicChanged() => Sound.instance.updateZone(this, music);

  @override
  void dispose() {
    Sound.instance.leaveZone(this);
    super.dispose();
  }
}

/// Opening and closing screens, dialogs and sheets go "pi" / "po".
class SoundNavigatorObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute != null) Sound.fx(Sfx.open);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    Sound.fx(Sfx.back);
  }
}

/// Sits above the whole app: starts the sound on the first touch, keeps the
/// switches in step with the settings and pauses with the app.
class SoundBridge extends StatefulWidget {
  const SoundBridge({
    super.key,
    required this.bgmOn,
    required this.seOn,
    this.bgmVolume = 1,
    this.seVolume = 1,
    required this.child,
  });
  final bool bgmOn, seOn;
  final double bgmVolume, seVolume;
  final Widget child;

  @override
  State<SoundBridge> createState() => _SoundBridgeState();
}

class _SoundBridgeState extends State<SoundBridge> {
  late final AppLifecycleListener _life = AppLifecycleListener(
    onHide: () => Sound.instance.suspend(true),
    onShow: () => Sound.instance.suspend(false),
  );

  @override
  void initState() {
    super.initState();
    _life;
    _sync();
  }

  @override
  void didUpdateWidget(SoundBridge old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    Sound.instance
      ..bgmOn = widget.bgmOn
      ..seOn = widget.seOn
      ..setVolumes(bgm: widget.bgmVolume, se: widget.seVolume);
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (_) => Sound.instance.unlock(),
    child: widget.child,
  );
}
