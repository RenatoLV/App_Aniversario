import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'opening_bag.dart';

enum GameSfx {
  kitten('kitten.mp3', .62, 1500),
  paper('paper.wav', .55, 300),
  reveal('reveal.wav', .55, 500),
  packCrinkle('pack_crinkle.wav', .42, 180),
  packTear('pack_tear.wav', .58, 250),
  packClaw('pack_claw.wav', .55, 250),
  packPop('pack_pop.wav', .55, 250),
  packShake('pack_shake.wav', .45, 400),
  packWhoosh('pack_whoosh.wav', .4, 200),
  packRiffle('pack_riffle.wav', .5, 500),
  packOmen('pack_omen.wav', .6, 1200),
  celestialRise('celestial_rise.wav', .62, 1500),
  celestialEclipse('celestial_eclipse.wav', .7, 1500),
  celestialComet('celestial_comet.wav', .7, 1500),
  celestialCat('celestial_cat.wav', .7, 1500),
  celestialPortal('celestial_portal.wav', .7, 1500),
  celestialGate('celestial_gate.wav', .7, 1500),
  marusCardVictory('marus_card_victory.mp3', .7, 1000),
  marusLauncher('marus_launcher.wav', .26, 120),
  marusHarvest('marus_harvest.wav', .50, 100),
  marusBite('marus_bite.wav', .22, 260),
  marusArmor('marus_armor.wav', .38, 100),
  marusDefeat('marus_defeat.wav', .30, 220),
  marusSun('marus_sun.wav', .32, 300),
  marusSunTuna('marus_sun_tuna.wav', .42, 600),
  marusIceShot('marus_ice_shot.wav', .23, 140),
  marusIceHit('marus_ice_hit.wav', .28, 160),
  marusFreeze('marus_freeze.wav', .34, 400),
  marusCatapult('marus_catapult.wav', .30, 220),
  marusCroquette('marus_croquette.wav', .30, 180),
  marusLaserStart('marus_laser_start.wav', .24, 400),
  marusLaserBeam('marus_laser_beam.wav', .12, 0),
  marusLaserEnd('marus_laser_end.wav', .20, 400),
  place('place.wav', .35, 90),
  clear('clear.wav', .48, 180),
  coin('coin.wav', .35, 100),
  jump('jump.wav', .22, 220),
  spring('spring.wav', .42, 500),
  rocket('rocket.wav', .4, 700),
  abduction('abduction.wav', .45, 1000),
  casinoSpin('casino_spin.wav', .60, 300),
  casinoStop('casino_stop.wav', .36, 50),
  casinoPayout('casino_payout.wav', .50, 700),
  spaceShoot('space_shoot.wav', .22, 95),
  spaceLaser('space_laser.wav', .26, 140),
  spaceExplosion('space_explosion.wav', .34, 90),
  spacePower('space_power.wav', .42, 160),
  spaceBossWarn('space_boss_warn.wav', .46, 800),
  spaceBossDown('space_boss_down.wav', .54, 600),
  bomberDrop('bomber_drop.wav', .4, 90),
  bomberBlast('bomber_blast.wav', .5, 120),
  bomberPower('bomber_power.wav', .45, 150),
  bomberHit('bomber_hit.wav', .5, 250),
  footballKick('football_kick.wav', .5, 150),
  footballPost('football_post.wav', .45, 250),
  footballGoal('football_goal.wav', .5, 600),
  footballSave('football_save.wav', .5, 250),
  scratch('scratch.wav', .28, 260),
  error('error.wav', .35, 300),
  combo('combo.wav', .45, 400);

  final String file;
  final double gain;
  final int cooldownMs;
  const GameSfx(this.file, this.gain, this.cooldownMs);
}

/// Four dedicated combat voices; no unbounded queue or delayed sonic backlog.
class CombatVoiceRequest {
  const CombatVoiceRequest(this.slot, this.effect, this.rate, this.gain);
  final int slot;
  final GameSfx effect;
  final double rate, gain;
  String get asset => rate == 1
      ? effect.file
      : effect.file.replaceFirst('.wav', rate < 1 ? '_low.wav' : '_high.wav');
}

class CombatSfxLimiter {
  CombatSfxLimiter({math.Random? random}) : random = random ?? math.Random();
  final math.Random random;
  final _ends = List<int>.filled(4, 0);
  final _priorities = List<int>.filled(4, -1);
  final _last = <GameSfx, int>{};
  final _starts = <int>[];
  bool beamReserved = false;
  void reserveBeam(bool value) {
    beamReserved = value;
    _ends[3] = 0;
    _priorities[3] = -1;
  }

  static const priorities = {
    GameSfx.marusLauncher: 0,
    GameSfx.marusBite: 1,
    GameSfx.marusArmor: 2,
    GameSfx.marusDefeat: 3,
    GameSfx.marusHarvest: 4,
    GameSfx.marusSun: 2,
    GameSfx.marusSunTuna: 4,
    GameSfx.marusIceShot: 0,
    GameSfx.marusIceHit: 2,
    GameSfx.marusFreeze: 3,
    GameSfx.marusCatapult: 0,
    GameSfx.marusCroquette: 2,
    GameSfx.marusLaserStart: 1,
    GameSfx.marusLaserEnd: 1,
  };
  static const durations = {
    GameSfx.marusLauncher: 293,
    GameSfx.marusHarvest: 351,
    GameSfx.marusBite: 273,
    GameSfx.marusArmor: 243,
    GameSfx.marusDefeat: 779,
    GameSfx.marusSun: 500,
    GameSfx.marusSunTuna: 800,
    GameSfx.marusIceShot: 350,
    GameSfx.marusIceHit: 300,
    GameSfx.marusFreeze: 600,
    GameSfx.marusCatapult: 480,
    GameSfx.marusCroquette: 220,
    GameSfx.marusLaserStart: 300,
    GameSfx.marusLaserEnd: 300,
  };
  List<CombatVoiceRequest> select(
    Iterable<GameSfx> events,
    int now, {
    bool audible = true,
  }) {
    if (!audible) {
      reset();
      return const [];
    }
    _starts.removeWhere((t) => now - t >= 1000);
    final ordered = events.where(priorities.containsKey).toSet().toList()
      ..sort((a, b) => priorities[b]!.compareTo(priorities[a]!));
    final accepted = <CombatVoiceRequest>[];
    for (final cue in ordered) {
      if (accepted.length >= 2 || _starts.length >= 10) break;
      if (now - (_last[cue] ?? -10000) < cue.cooldownMs) continue;
      final voiceCount = beamReserved ? 3 : 4;
      var slot = -1;
      for (var i = 0; i < voiceCount; i++) {
        if (_ends[i] <= now) {
          slot = i;
          break;
        }
      }
      if (slot < 0) {
        slot = 0;
        for (var i = 1; i < voiceCount; i++) {
          if (_priorities[i] < _priorities[slot]) slot = i;
        }
        if (_priorities[slot] >= priorities[cue]!) continue;
      }
      final rate = const [.97, 1.0, 1.03][random.nextInt(3)];
      final gain = cue.gain * (.92 + random.nextDouble() * .16);
      _ends[slot] = now + (durations[cue]! / rate).ceil() + 40;
      _priorities[slot] = priorities[cue]!;
      _last[cue] = now;
      _starts.add(now);
      accepted.add(CombatVoiceRequest(slot, cue, rate, gain));
    }
    return accepted;
  }

  void reset() {
    beamReserved = false;
    _ends.fillRange(0, 4, 0);
    _priorities.fillRange(0, 4, -1);
    _last.clear();
    _starts.clear();
  }
}

/// Players ask the system for their position on every frame while they sound.
/// Nothing here shows it.
AudioPlayer _newPlayer() => AudioPlayer()..positionUpdater = null;

class _CombatVoice {
  final player = _newPlayer();
  int revision = 0;
  double gain = 0;
  Future<void> queue = Future.value();
}

/// Local assets, independent SFX/music volumes, and cancellable music fades.
/// No audio objects are created until the app initializes and receives a tap.
class GameAudio with WidgetsBindingObserver {
  static final instance = GameAudio();
  final changes = ValueNotifier(0);
  final meows = MeowRotation();
  SharedPreferences? _prefs;
  final Map<GameSfx, AudioPlayer> _effects = {};
  final _combatLimiter = CombatSfxLimiter();
  final _combatVoices = <int, _CombatVoice>{};
  bool _laserActive = false;
  final Map<GameSfx, int> _lastEffect = {};
  final Map<String, List<String>> _tracks = {};
  final Map<String, OpeningBag<String>> _songs = {};
  final Map<String, String> _song = {};
  String? _lastSong;
  final Set<AudioPlayer> _musicPlayers = {};
  final Stopwatch _clock = Stopwatch()..start();
  AudioPlayer? _music;
  String? _musicAsset;
  String _scene = 'menu';
  double _currentGain = 0;
  int _revision = 0;
  bool _unlocked = false, _background = false, _paused = false;
  bool effectsEnabled = true, musicEnabled = true;
  double effectsVolume = .8, musicVolume = .3;
  Future<void> _musicQueue = Future.value();

  /// Completes the currently queued transition, including native preparation.
  /// Useful for callers that must verify lifecycle changes without guessing delays.
  Future<void> get musicSettled => _musicQueue;

  Future<void> initialize(SharedPreferences prefs) async {
    _prefs = prefs;
    effectsEnabled = prefs.getBool('audio.effects') ?? true;
    musicEnabled = prefs.getBool('audio.music') ?? true;
    effectsVolume = (prefs.getDouble('audio.effectsVolume') ?? .8).clamp(0, 1);
    musicVolume = (prefs.getDouble('audio.musicVolume') ?? .3).clamp(0, 1);
    WidgetsBinding.instance.addObserver(this);
    if (!kIsWeb) {
      await _safe(
        () => AudioPlayer.global.setAudioContext(
          AudioContextConfig(
            focus: AudioContextConfigFocus.mixWithOthers,
          ).build(),
        ),
      );
    }
    try {
      final manifest =
          jsonDecode(
                await rootBundle.loadString('assets/audio/music/tracks.json'),
              )
              as Map<String, dynamic>;
      for (final entry in manifest.entries) {
        final values = entry.value is List
            ? (entry.value as List).whereType<String>().toList()
            : entry.value is String && (entry.value as String).isNotEmpty
            ? [entry.value as String]
            : <String>[];
        if (values.isNotEmpty) {
          _tracks[entry.key] = [
            for (final value in values) 'audio/music/$value',
          ];
          _songs[entry.key] = OpeningBag(
            _tracks[entry.key]!,
            prefs: prefs,
            key: 'audio.songs.${entry.key}',
          );
        }
      }
    } catch (_) {
      // Music is optional until the user supplies their tracks.
    }
    _nextSong();
  }

  /// The song chosen for the current scene; null when it has no music.
  @visibleForTesting
  String? get song => _song[_scene];

  /// Another song for this scene, also different from the last one heard.
  void _nextSong() {
    final bag = _songs[_scene];
    if (bag != null) _lastSong = _song[_scene] = bag.next(avoid: _lastSong);
  }

  /// A browser may refuse the first touch; the next one tries again.
  bool _musicRefused = false;

  void unlock() {
    if (_prefs == null) return;
    if (_unlocked) {
      if (_musicRefused) _queueMusic();
      return;
    }
    _unlocked = true;
    // Only the browser needs a sound inside the first touch.
    if (kIsWeb) play(GameSfx.place);
    _queueMusic();
  }

  bool get combatAudible =>
      _prefs != null &&
      _unlocked &&
      effectsEnabled &&
      effectsVolume > 0 &&
      !_background &&
      !_paused;

  void playCombat(Iterable<GameSfx> events) {
    final requests = _combatLimiter.select(
      events,
      _clock.elapsedMilliseconds,
      audible: combatAudible,
    );
    for (final r in requests) {
      final v = _combatVoices.putIfAbsent(r.slot, _CombatVoice.new);
      final revision = ++v.revision;
      v.gain = r.gain;
      v.queue = v.queue.then(
        (_) => _voice(() async {
          if (revision != v.revision || !combatAudible) return;
          await v.player.stop();
          await v.player.setReleaseMode(ReleaseMode.stop);
          await v.player.setSource(AssetSource('audio/${r.asset}'));
          // Pitch is baked into the short variant; browser preservePitch cannot undo it.
          await _safe(() => v.player.setPlaybackRate(1));
          if (revision != v.revision || !combatAudible) return;
          await v.player.setVolume((effectsVolume * r.gain).clamp(0, 1));
          if (revision != v.revision || !combatAudible) return;
          await v.player.resume();
        }),
      );
    }
  }

  void stopCombat() {
    _laserActive = false;
    _combatLimiter.reset();
    for (final v in _combatVoices.values) {
      v.revision++;
      v.queue = v.queue.then((_) => _voice(v.player.stop));
    }
  }

  /// One shared beam for all firing lasers, occupying one of the four voices.
  /// Called with observed firing state; unchanged states never restart audio.
  void updateCombatLaser(bool firing) {
    final active = firing && combatAudible;
    if (active == _laserActive) return;
    _laserActive = active;
    _combatLimiter.reserveBeam(active);
    final voice = _combatVoices.putIfAbsent(3, _CombatVoice.new);
    final revision = ++voice.revision;
    voice.gain = GameSfx.marusLaserBeam.gain;
    voice.queue = voice.queue.then(
      (_) => _voice(() async {
        if (revision != voice.revision) return;
        await voice.player.stop();
        if (!active || !combatAudible) return;
        await voice.player.setReleaseMode(ReleaseMode.loop);
        await voice.player.setSource(
          AssetSource('audio/${GameSfx.marusLaserBeam.file}'),
        );
        await voice.player.setVolume(effectsVolume * voice.gain);
        if (revision == voice.revision && combatAudible) {
          await voice.player.resume();
        }
      }),
    );
  }

  void play(GameSfx effect, {Duration? position}) {
    if (CombatSfxLimiter.priorities.containsKey(effect)) {
      playCombat([effect]);
      return;
    }

    if (_prefs == null ||
        !_unlocked ||
        !effectsEnabled ||
        effectsVolume <= 0 ||
        _background ||
        _paused) {
      return;
    }
    final now = _clock.elapsedMilliseconds;
    if (position == null &&
        now - (_lastEffect[effect] ?? -10000) < effect.cooldownMs) {
      return;
    }
    _starts.removeWhere((at) => now - at > 100);
    final short = _frequent.contains(effect);
    // Beyond this nobody tells one from another, they only pile up.
    if (short && _starts.length >= 6) return;
    _starts.add(now);
    _lastEffect[effect] = now;
    if (short && _hasSoundPool) {
      unawaited(_playPooled(effect));
      return;
    }
    unawaited(
      _safe(() async {
        final player = _effects.remove(effect) ?? _newPlayer();
        _effects[effect] = player;
        _dropIdleEffects(now);
        await player.play(
          AssetSource(
            'audio/${effect == GameSfx.kitten ? meows.next() : effect.file}',
          ),
          volume: effectsVolume * effect.gain,
          position: position,
        );
      }),
    );
  }

  /// Short sounds that games repeat all the time.
  static const _frequent = {
    GameSfx.spaceShoot,
    GameSfx.spaceLaser,
    GameSfx.spaceExplosion,
    GameSfx.place,
    GameSfx.coin,
    GameSfx.bomberDrop,
    GameSfx.bomberBlast,
    GameSfx.bomberPower,
    GameSfx.jump,
    GameSfx.footballKick,
  };
  final _starts = <int>[];

  /// Android keeps these sounds decoded and starts them at once, instead of
  /// preparing a whole media player for every shot.
  bool get _hasSoundPool =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  final _pool = <GameSfx, Future<AudioPlayer>>{};

  Future<void> _playPooled(GameSfx effect) => _safe(() async {
    final loading = _pool[effect] ??= () async {
      final player = _newPlayer();
      try {
        // It must not unload itself when it stops.
        await player.setReleaseMode(ReleaseMode.stop);
        await player.setPlayerMode(PlayerMode.lowLatency);
        await player
            .setSource(AssetSource('audio/${effect.file}'))
            .timeout(const Duration(seconds: 4));
        return player;
      } catch (_) {
        unawaited(_pool.remove(effect)?.then((_) {}, onError: (_) {}));
        unawaited(player.dispose());
        rethrow;
      }
    }();
    final player = await loading;
    if (_background || _paused || !effectsEnabled) return;
    // It never says when it ends: without a stop it would stay silent.
    await player.stop();
    await player.setVolume(effectsVolume * effect.gain);
    await player.resume();
  });

  /// Back in the menu, what the game used goes away.
  void _releaseEffects() {
    final idle = [..._effects.values], pooled = [..._pool.values];
    _effects.clear();
    _pool.clear();
    for (final player in idle) {
      unawaited(_safe(player.dispose));
    }
    for (final loading in pooled) {
      unawaited(_safe(() async => (await loading).dispose()));
    }
  }

  static const maxEffectPlayers = kIsWeb ? 8 : 16;

  /// Phones and browsers allow a limited number of players: release the ones
  /// used longest ago, never one that may still be sounding.
  void _dropIdleEffects(int now) {
    for (final effect in _effects.keys.toList()) {
      if (_effects.length <= maxEffectPlayers) return;
      if (now - (_lastEffect[effect] ?? 0) < 6000) return;
      unawaited(_safe(_effects.remove(effect)!.dispose));
    }
  }

  void stopEffect(GameSfx effect) {
    final player = _effects[effect];
    if (player != null) unawaited(_safe(player.stop));
  }

  void enter(String scene) {
    if (_scene == scene) return;
    stopCombat();
    _scene = scene;
    _paused = false;
    if (scene == 'menu') {
      _releaseEffects();
    } else {
      for (final player in _effects.values) {
        unawaited(_safe(player.stop));
      }
    }
    _nextSong();
    _queueMusic();
  }

  /// Skip the current song and start the next one in this scene's rotation.
  void skipMusic() {
    final list = _tracks[_scene];
    if (list == null || list.length < 2) return;
    _nextSong();
    _musicAsset = null;
    _queueMusic();
  }

  @visibleForTesting
  bool get gamePaused => _paused;

  void pauseGame(bool paused) {
    _paused = paused;
    if (paused) _silenceNow();
    _queueMusic();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _background = state != AppLifecycleState.resumed;
    if (_background) _silenceNow();
    _queueMusic();
  }

  void _silenceNow() {
    stopCombat();
    for (final player in [..._effects.values, ..._musicPlayers]) {
      unawaited(_safe(player.pause));
    }
  }

  void configure({
    bool? effects,
    bool? music,
    double? sfxGain,
    double? musicGain,
  }) {
    final musicStateChanged = music != null && music != musicEnabled;
    effectsEnabled = effects ?? effectsEnabled;
    musicEnabled = music ?? musicEnabled;
    effectsVolume = (sfxGain ?? effectsVolume).clamp(0, 1);
    musicVolume = (musicGain ?? musicVolume).clamp(0, 1);
    if (!effectsEnabled || effectsVolume <= 0) {
      stopCombat();
      for (final player in _effects.values) {
        unawaited(_safe(player.stop));
      }
    } else {
      for (final entry in _effects.entries) {
        unawaited(
          _safe(() => entry.value.setVolume(effectsVolume * entry.key.gain)),
        );
      }
    }
    for (final v in _combatVoices.values) {
      unawaited(
        _safe(() => v.player.setVolume((effectsVolume * v.gain).clamp(0, 1))),
      );
    }
    // Changing a slider must never restart or crossfade the current song.
    // Update the active player directly and preserve its playback position.
    if (musicGain != null && _music != null && musicEnabled) {
      _currentGain = musicVolume;
      unawaited(_safe(() => _music!.setVolume(musicVolume)));
    }
    unawaited(
      _safe(() async {
        await _prefs?.setBool('audio.effects', effectsEnabled);
        await _prefs?.setBool('audio.music', musicEnabled);
        await _prefs?.setDouble('audio.effectsVolume', effectsVolume);
        await _prefs?.setDouble('audio.musicVolume', musicVolume);
      }),
    );
    changes.value++;
    if (musicStateChanged) _queueMusic();
  }

  void _queueMusic() {
    final revision = ++_revision;
    if (_prefs == null || !_unlocked) return;
    final asset = musicEnabled && !_background && !_paused
        ? _song[_scene]
        : null;
    // Serial transitions plus revision checks prevent an old screen from
    // starting its music after a faster navigation has already selected another.
    _musicRefused = false;
    _musicQueue = _musicQueue.then((_) async {
      final done = await _safe(
        () => _crossfade(asset, revision).timeout(const Duration(seconds: 12)),
      );
      if (!done && revision == _revision) _musicRefused = asset != null;
    });
  }

  /// Safari on iPhone ignores the volume, so two songs would sound together
  /// at full strength instead of fading into each other.
  static final bool _fixedVolume =
      kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  Future<void> _crossfade(String? asset, int revision) async {
    if (revision != _revision) return;
    var previous = _music;
    if (asset == null && previous == null) return;
    if (asset == null &&
        musicEnabled &&
        (_paused || _background) &&
        (_tracks[_scene]?.contains(_musicAsset) ?? false)) {
      // Pause keeps the source and its playback position. Disabling music or
      // leaving a scene still uses the ordinary disposal/crossfade below.
      await previous?.pause();
      return;
    }
    var startGain = _currentGain;
    if (asset == _musicAsset && previous != null) {
      await previous.resume();
      for (var i = 1; i <= 12 && revision == _revision; i++) {
        _currentGain = startGain + (musicVolume - startGain) * i / 12;
        await previous.setVolume(_currentGain);
        await Future<void>.delayed(const Duration(milliseconds: 35));
      }
      return;
    }
    if (_fixedVolume && previous != null) {
      await previous.dispose();
      _musicPlayers.remove(previous);
      previous = _music = null;
      _musicAsset = null;
      startGain = _currentGain = 0;
    }
    AudioPlayer? next;
    var promoted = false;
    try {
      if (asset != null) {
        next = _newPlayer();
        _musicPlayers.add(next);
        await next.setReleaseMode(
          _tracks[_scene]?.length == 1 ? ReleaseMode.loop : ReleaseMode.stop,
        );
        final player = next;
        player.onPlayerComplete.listen((_) {
          if (_music != player) return;
          final list = _tracks[_scene];
          if (list == null || list.length < 2) return;
          _nextSong();
          _musicAsset = null;
          _queueMusic();
        });
        await next.play(AssetSource(asset), volume: 0);
      }
      for (var i = 1; i <= 20; i++) {
        if (revision != _revision) return;
        final t = i / 20;
        _currentGain = startGain * (1 - t);
        await previous?.setVolume(_currentGain);
        await next?.setVolume(musicVolume * t);
        await Future<void>.delayed(const Duration(milliseconds: 35));
      }
      await previous?.dispose();
      _musicPlayers.remove(previous);
      _music = next;
      _musicAsset = asset;
      _currentGain = next == null ? 0 : musicVolume;
      promoted = true;
    } finally {
      if (!promoted && next != null) {
        _musicPlayers.remove(next);
        await next.dispose();
      }
    }
  }

  /// One stuck native call must not silence the voice for the whole match.
  Future<void> _voice(Future<void> Function() action) =>
      _safe(() => action().timeout(const Duration(seconds: 4)));

  Future<bool> _safe(Future<void> Function() action) async {
    try {
      await action();
      return true;
    } catch (error) {
      debugPrint('Audio unavailable: $error');
      return false;
    }
  }
}

class GameAudioRouteObserver extends NavigatorObserver {
  static const scenes = {
    '/': 'menu',
    '/blocks': 'blocks',
    '/wordle': 'wordle',
    '/sweet': 'sweet',
    '/leap': 'leap',
    '/space-invaders': 'space',
    '/bomber': 'bomber',
    '/goal': 'football',
    '/patio': 'menu',
    '/lucky-palace': 'casino',
    '/lucky-palace/scratch': 'casino',
    '/lucky-palace/prizes': 'casino',
  };
  void _select(Route<dynamic>? route) {
    final scene = scenes[route?.settings.name];
    if (scene != null) GameAudio.instance.enter(scene);
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _select(route);
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _select(previousRoute);
  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _select(newRoute);
}

/// Shuffle bag: all recordings are heard before reusing one, without repeats
/// at the boundary between two bags.
class MeowRotation {
  static const assets = [
    'kitten.mp3',
    'meow_tuber.mp3',
    'meow_gurdy.mp3',
    'meow_kitten_a.mp3',
    'meow_kitten_b.mp3',
    'meow_kitten_c.mp3',
    'meow_kitten_d.mp3',
    'meow_soft.wav',
    'meow_purr.wav',
    'meow_chirp.wav',
  ];
  final math.Random random;
  final List<String> _bag = [];
  String? _previous;
  MeowRotation({math.Random? random}) : random = random ?? math.Random();
  String next() {
    if (_bag.isEmpty) {
      _bag.addAll(assets);
      _bag.shuffle(random);
      if (_bag.last == _previous) {
        final first = _bag.removeAt(0);
        _bag.add(first);
      }
    }
    return _previous = _bag.removeLast();
  }
}
