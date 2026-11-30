import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import '../api/models.dart';

/// Reproductor global con cola, en segundo plano y con controles en la
/// notificación y la pantalla de bloqueo.
class PlayerController {
  PlayerController._();

  static final instance = PlayerController._();

  final player = AudioPlayer();
  List<Track> _queue = const [];

  List<Track> get queue => _queue;

  Track? get current {
    final i = player.currentIndex;
    return i != null && i < _queue.length ? _queue[i] : null;
  }

  Stream<Track?> get currentStream =>
      player.currentIndexStream.map((i) => i != null && i < _queue.length ? _queue[i] : null);

  Future<void> playTracks(List<Track> tracks, {int index = 0}) async {
    final playable = tracks.where((t) => t.playable).toList();
    if (playable.isEmpty) return;
    final start = tracks[index].playable ? playable.indexOf(tracks[index]) : 0;
    _queue = playable;
    await player.setAudioSources([
      for (final t in playable)
        AudioSource.uri(
          Uri.parse(t.src!),
          tag: MediaItem(
            id: '${t.id}',
            title: t.name,
            artist: t.artistNames,
            album: t.album?.name,
            duration: t.durationMs > 0 ? t.duration : null,
            artUri: t.artwork != null ? Uri.parse(t.artwork!) : null,
          ),
        ),
    ], initialIndex: start < 0 ? 0 : start);
    await player.play();
  }

  Future<void> togglePlay() => player.playing ? player.pause() : player.play();
}
