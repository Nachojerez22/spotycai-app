import 'dart:async';
import 'dart:convert';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/models.dart';
import 'audio_handler.dart';

/// Punto de acceso del interfaz al reproductor. Envuelve el servicio de
/// audio, recuerda la cola entre sesiones y gestiona el temporizador.
class PlayerController {
  PlayerController._();

  static final instance = PlayerController._();
  static const _prefsKey = 'last_queue';

  late final SpotycaiAudioHandler _handler;
  bool _ready = false;

  AudioPlayer get player => _handler.player;
  List<Track> get queue => _handler.tracks;

  /// Último error de reproducción, para avisar al usuario.
  final errors = StreamController<String>.broadcast();

  Future<void> init() async {
    _handler = await AudioService.init(
      builder: SpotycaiAudioHandler.new,
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.spotycai.app.audio',
        androidNotificationChannelName: 'Reproducción',
        androidNotificationIcon: 'drawable/ic_stat_music',
        androidNotificationOngoing: true,
        androidStopForegroundOnPause: true,
      ),
    );
    _ready = true;
    player.errorStream.listen((e) => errors.add('No se ha podido reproducir la pista.'));
    player.currentIndexStream.listen((_) => _save());
    player.playingStream.listen((playing) {
      if (!playing) _save();
    });
    player.currentIndexStream.listen(_onIndexChanged);
    await _restore();
  }

  Track? get current {
    if (!_ready) return null;
    final i = _handler.currentIndex;
    return i != null && i < queue.length ? queue[i] : null;
  }

  /// Índice de la pista actual en [queue] (también con la cola sin cargar).
  int? get currentIndex => _ready ? _handler.currentIndex : null;

  /// Cambia al cambiar de pista, también con la cola recordada sin cargar.
  Stream<Track?> get currentStream =>
      _ready ? _handler.mediaItem.map((_) => current).distinct() : Stream<Track?>.value(null);

  Future<void> playTracks(List<Track> tracks, {int index = 0}) async {
    try {
      await _handler.playTracks(tracks, index: index);
    } catch (e) {
      errors.add('No se ha podido reproducir. Comprueba tu conexión.');
    }
  }

  Future<void> addToQueue(List<Track> tracks) => _handler.addTracks(tracks);
  Future<void> playNext(List<Track> tracks) => _handler.addTracks(tracks, next: true);
  Future<void> removeFromQueue(int index) => _handler.removeAt(index);
  Future<void> skipTo(int index) => _handler.skipToQueueItem(index);
  Future<void> next() => _handler.skipToNext();
  Future<void> previous() => _handler.skipToPrevious();

  Future<void> togglePlay() => player.playing ? player.pause() : _handler.play();

  Future<void> setShuffle(bool enable) =>
      _handler.setShuffleMode(enable ? AudioServiceShuffleMode.all : AudioServiceShuffleMode.none);

  // ----------------------------------------------------------- Temporizador

  Timer? _sleepTimer;
  bool _stopAtEndOfTrack = false;

  /// Hora a la que se parará la música (null si no hay temporizador).
  final sleepAt = ValueNotifier<DateTime?>(null);

  /// true si se parará al acabar la pista actual.
  final sleepAtEndOfTrack = ValueNotifier<bool>(false);

  void setSleepTimer(Duration? d) {
    _sleepTimer?.cancel();
    _stopAtEndOfTrack = false;
    sleepAtEndOfTrack.value = false;
    sleepAt.value = null;
    if (d == null) return;
    sleepAt.value = DateTime.now().add(d);
    _sleepTimer = Timer(d, () {
      player.pause();
      sleepAt.value = null;
    });
  }

  void sleepAtEndOfCurrentTrack() {
    setSleepTimer(null);
    _stopAtEndOfTrack = true;
    sleepAtEndOfTrack.value = true;
  }

  int? _lastIndex;

  void _onIndexChanged(int? i) {
    if (_stopAtEndOfTrack && _lastIndex != null && i != _lastIndex) {
      player.pause();
      _stopAtEndOfTrack = false;
      sleepAtEndOfTrack.value = false;
    }
    _lastIndex = i;
  }

  // ------------------------------------------------- Recordar la última cola

  Future<void> _save() async {
    final i = player.currentIndex;
    if (queue.isEmpty || i == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        jsonEncode({
          'index': i,
          'position': player.position.inMilliseconds,
          'tracks': [for (final t in queue.take(300)) t.toJson()],
        }),
      );
    } catch (_) {}
  }

  /// Simula la cola recordada al abrir la app (para las pruebas).
  @visibleForTesting
  void debugRestore(List<Track> tracks, {int index = 0}) => _handler.restore(tracks, index: index);

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null) return;
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final tracks = (j['tracks'] as List).whereType<Map<String, dynamic>>().map(Track.fromJson).toList();
      if (tracks.isEmpty) return;
      _handler.restore(
        tracks,
        index: (j['index'] as int? ?? 0).clamp(0, tracks.length - 1),
        position: Duration(milliseconds: j['position'] as int? ?? 0),
      );
    } catch (_) {}
  }
}
