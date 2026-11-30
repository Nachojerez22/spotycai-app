import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';

import '../api/account.dart';
import '../api/api.dart';
import '../api/models.dart';

/// Servicio de audio de Android: reproducción con la pantalla apagada,
/// notificación, auriculares/Bluetooth y Android Auto.
///
/// Árbol que ve Android Auto (ids de [MediaItem]):
/// `root`
/// `├─ ch:novedades, ch:discos-destacados, ch:pistas-destacadas, ch:modalidades`
/// `├─ lib:liked, lib:playlists            (con sesión iniciada)`
/// `ch:<slug>[|restricción] → discos, autores, modalidades o pistas`
/// `album:<id>  → pistas      artist:<id> → pistas populares + discos`
/// `playlist:<id> → pistas`
/// Las pistas se publican como `play:<contexto>:<índice>` para reproducir el
/// disco/lista entero desde esa pista.
class SpotycaiAudioHandler extends BaseAudioHandler with QueueHandler, SeekHandler {
  SpotycaiAudioHandler() {
    _init();
  }

  final player = AudioPlayer();
  final _api = SpotycaiApi.instance;

  List<Track> _tracks = [];
  List<Track> get tracks => _tracks;

  /// Pistas de cada nodo que ha abierto Android Auto, para reproducirlas.
  final _contexts = <String, List<Track>>{};

  Future<void> _init() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());
    // Pausa al desconectar los auriculares o el Bluetooth.
    session.becomingNoisyEventStream.listen((_) => player.pause());

    player.playbackEventStream.listen((_) => _broadcastState());
    player.shuffleModeEnabledStream.listen((_) => _broadcastState());
    player.loopModeStream.listen((_) => _broadcastState());
    player.currentIndexStream.listen((i) {
      if (i != null && i < queue.value.length) mediaItem.add(queue.value[i]);
    });
    player.durationStream.listen((d) {
      final item = mediaItem.value;
      if (d != null && item != null && item.duration != d) mediaItem.add(item.copyWith(duration: d));
    });
  }

  void _broadcastState() {
    final playing = player.playing;
    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          MediaControl.skipToPrevious,
          if (playing) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
          MediaAction.setShuffleMode,
          MediaAction.setRepeatMode,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: switch (player.processingState) {
          ProcessingState.idle => AudioProcessingState.idle,
          ProcessingState.loading => AudioProcessingState.loading,
          ProcessingState.buffering => AudioProcessingState.buffering,
          ProcessingState.ready => AudioProcessingState.ready,
          ProcessingState.completed => AudioProcessingState.completed,
        },
        playing: playing,
        updatePosition: player.position,
        bufferedPosition: player.bufferedPosition,
        speed: player.speed,
        queueIndex: player.currentIndex,
        shuffleMode: player.shuffleModeEnabled ? AudioServiceShuffleMode.all : AudioServiceShuffleMode.none,
        repeatMode: switch (player.loopMode) {
          LoopMode.off => AudioServiceRepeatMode.none,
          LoopMode.one => AudioServiceRepeatMode.one,
          LoopMode.all => AudioServiceRepeatMode.all,
        },
      ),
    );
  }

  static MediaItem toMediaItem(Track t, {String? id}) => MediaItem(
    id: id ?? 'track:${t.id}',
    title: t.name,
    artist: t.artistNames,
    album: t.album?.name,
    duration: t.durationMs > 0 ? t.duration : null,
    artUri: t.artwork != null ? Uri.tryParse(t.artwork!) : null,
    playable: true,
    extras: {'trackId': t.id},
  );

  AudioSource _source(Track t) => AudioSource.uri(Uri.parse(t.src!), tag: t.id);

  // ------------------------------------------------------------------ Cola

  /// Cola recordada de la última vez, que aún no se ha cargado en el
  /// reproductor: se carga al pulsar play. (Prepararla sin cargar con
  /// `preload: false` hacía que el primer play no sonara.)
  ({int index, Duration position})? _pending;

  Future<void> playTracks(List<Track> tracks, {int index = 0}) async {
    final playable = tracks.where((t) => t.playable).toList();
    if (playable.isEmpty) return;
    var start = index < tracks.length ? playable.indexOf(tracks[index]) : 0;
    if (start < 0) start = 0;
    _pending = null;
    _tracks = playable;
    queue.add([for (final t in playable) toMediaItem(t)]);
    mediaItem.add(queue.value[start]);
    await player.setShuffleModeEnabled(false);
    await player.setAudioSources([for (final t in playable) _source(t)], initialIndex: start);
    _startPlaying();
  }

  /// Muestra la última cola (mini reproductor, notificación) sin cargarla.
  void restore(List<Track> tracks, {int index = 0, Duration position = Duration.zero}) {
    final playable = tracks.where((t) => t.playable).toList();
    if (playable.isEmpty) return;
    final i = index.clamp(0, playable.length - 1);
    _tracks = playable;
    _pending = (index: i, position: position);
    queue.add([for (final t in playable) toMediaItem(t)]);
    mediaItem.add(queue.value[i]);
  }

  /// Índice de la pista actual, también cuando la cola está sin cargar.
  int? get currentIndex => _pending?.index ?? player.currentIndex;

  Future<void> _loadPending() async {
    final p = _pending;
    if (p == null) return;
    _pending = null;
    await player.setAudioSources(
      [for (final t in _tracks) _source(t)],
      initialIndex: p.index,
      initialPosition: p.position,
    );
  }

  Future<void> addTracks(List<Track> tracks, {bool next = false}) async {
    final add = tracks.where((t) => t.playable).toList();
    if (add.isEmpty) return;
    if (_tracks.isEmpty) return playTracks(add);
    await _loadPending();
    var at = next ? (player.currentIndex ?? -1) + 1 : _tracks.length;
    for (final t in add) {
      _tracks.insert(at, t);
      await player.insertAudioSource(at, _source(t));
      at++;
    }
    _tracks = [..._tracks];
    queue.add([for (final t in _tracks) toMediaItem(t)]);
  }

  Future<void> removeAt(int index) async {
    if (index < 0 || index >= _tracks.length) return;
    await _loadPending();
    _tracks = [..._tracks]..removeAt(index);
    await player.removeAudioSourceAt(index);
    queue.add([for (final t in _tracks) toMediaItem(t)]);
  }

  @override
  Future<void> play() async {
    await _loadPending();
    _startPlaying();
  }

  /// `AudioPlayer.play()` no termina hasta que se pausa o acaba la cola, así
  /// que no se espera: si se esperara, lo que viene detrás (activar el
  /// aleatorio, responder a Android Auto...) se quedaría bloqueado.
  void _startPlaying() {
    unawaited(player.play().catchError((Object _) {}));
  }

  @override
  Future<void> pause() => player.pause();

  @override
  Future<void> stop() async {
    await player.stop();
    await super.stop();
  }

  @override
  Future<void> seek(Duration position) => player.seek(position);

  @override
  Future<void> skipToNext() async {
    final p = _pending;
    if (p != null) {
      if (p.index < _tracks.length - 1) await skipToQueueItem(p.index + 1);
      return;
    }
    await player.seekToNext();
  }

  @override
  Future<void> skipToPrevious() async {
    final p = _pending;
    if (p != null) {
      await skipToQueueItem(p.index > 0 ? p.index - 1 : 0);
      return;
    }
    if (player.position > const Duration(seconds: 3) || !player.hasPrevious) {
      await player.seek(Duration.zero);
    } else {
      await player.seekToPrevious();
    }
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    if (index < 0 || index >= _tracks.length) return;
    if (_pending != null) {
      _pending = (index: index, position: Duration.zero);
      mediaItem.add(queue.value[index]);
      return play();
    }
    await player.seek(Duration.zero, index: index);
    _startPlaying();
  }

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode shuffleMode) async {
    await _loadPending();
    final enable = shuffleMode != AudioServiceShuffleMode.none;
    if (enable) await player.shuffle();
    await player.setShuffleModeEnabled(enable);
  }

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) => player.setLoopMode(switch (repeatMode) {
    AudioServiceRepeatMode.none => LoopMode.off,
    AudioServiceRepeatMode.one => LoopMode.one,
    _ => LoopMode.all,
  });

  @override
  Future<void> onTaskRemoved() async {
    // Al quitar la app de recientes, se para solo si no está sonando.
    if (!player.playing) await stop();
  }

  // ------------------------------------------------------ Android Auto

  static MediaItem _folder(String id, String title, {String? art, String? subtitle}) => MediaItem(
    id: id,
    title: title,
    artist: subtitle,
    playable: false,
    artUri: art != null ? Uri.tryParse(art) : null,
  );

  List<MediaItem> _playableList(String ctx, List<Track> tracks) {
    final playable = tracks.where((t) => t.playable).toList();
    _contexts[ctx] = playable;
    return [for (var i = 0; i < playable.length; i++) toMediaItem(playable[i], id: 'play:$ctx:$i')];
  }

  @override
  Future<List<MediaItem>> getChildren(String parentMediaId, [Map<String, dynamic>? options]) async {
    try {
      return await _children(parentMediaId);
    } catch (_) {
      return const [];
    }
  }

  Future<List<MediaItem>> _children(String id) async {
    if (id == AudioService.browsableRootId) {
      return [
        _folder('ch:novedades', 'Novedades'),
        _folder('ch:discos-destacados', 'Discos destacados'),
        _folder('ch:pistas-destacadas', 'Pistas destacadas'),
        _folder('ch:modalidades', 'Modalidades'),
        if (Account.instance.loggedIn) ...[
          _folder('lib:liked', 'Me gusta'),
          _folder('lib:playlists', 'Mis listas'),
        ],
      ];
    }
    if (id == AudioService.recentRootId) return queue.value;

    final colon = id.indexOf(':');
    final kind = colon < 0 ? id : id.substring(0, colon);
    final arg = colon < 0 ? '' : id.substring(colon + 1);

    switch (kind) {
      case 'ch':
        final parts = arg.split('|');
        final ch = await _api.channel(parts[0], restriction: parts.length > 1 ? parts[1] : null);
        return _channelItems(id, ch);
      case 'album':
        final a = await _api.album(int.parse(arg));
        return _playableList(id, a.tracks);
      case 'artist':
        final d = await _api.artist(int.parse(arg));
        return [
          ..._playableList(id, d.topTracks),
          for (final a in d.albums.items)
            _folder('album:${a.id}', a.name, art: a.image, subtitle: a.artistNames),
        ];
      case 'playlist':
        final p = await _api.playlistTracks(int.parse(arg));
        return _playableList(id, p.items);
      case 'lib':
        if (arg == 'liked') return _playableList(id, (await _api.likedTracks()).items);
        if (arg == 'playlists') {
          return [
            for (final p in (await _api.myPlaylists()).items)
              _folder('playlist:${p.id}', p.name, art: p.image),
          ];
        }
    }
    return const [];
  }

  List<MediaItem> _channelItems(String id, Channel ch) {
    final tracks = ch.content.items.whereType<TrackItem>().map((i) => i.track).toList();
    if (tracks.isNotEmpty) return _playableList(id, tracks);
    return [
      for (final item in ch.content.items)
        ?switch (item) {
          AlbumItem(:final album) => _folder(
            'album:${album.id}',
            album.name,
            art: album.image,
            subtitle: album.artistNames,
          ),
          ArtistItem(:final artist) => _folder('artist:${artist.id}', artist.name, art: artist.image),
          GenreItem(:final genre) => _folder('ch:genre|${genre.name}', genre.displayName, art: genre.image),
          ChannelItem(:final channel) => _folder(
            'ch:${channel.slug}${channel.restriction != null ? '|${channel.restriction}' : ''}',
            channel.name,
          ),
          PlaylistItem(:final playlist) => _folder(
            'playlist:${playlist.id}',
            playlist.name,
            art: playlist.image,
          ),
          TrackItem() => null,
        },
    ];
  }

  @override
  Future<void> playFromMediaId(String mediaId, [Map<String, dynamic>? extras]) async {
    if (mediaId.startsWith('play:')) {
      final last = mediaId.lastIndexOf(':');
      final ctx = mediaId.substring(5, last);
      final index = int.tryParse(mediaId.substring(last + 1)) ?? 0;
      var tracks = _contexts[ctx];
      if (tracks == null) {
        await _children(ctx);
        tracks = _contexts[ctx];
      }
      if (tracks != null && tracks.isNotEmpty) await playTracks(tracks, index: index);
      return;
    }
    if (mediaId.startsWith('track:')) {
      final i = queue.value.indexWhere((m) => m.id == mediaId);
      if (i >= 0) await skipToQueueItem(i);
    }
  }

  @override
  Future<List<MediaItem>> search(String query, [Map<String, dynamic>? extras]) async {
    try {
      final r = await _api.search(query);
      return _playableList('search:$query', r.tracks);
    } catch (_) {
      return const [];
    }
  }

  /// "Ok Google, pon `algo` en Spotycai".
  @override
  Future<void> playFromSearch(String query, [Map<String, dynamic>? extras]) async {
    if (query.trim().isEmpty) {
      if (_tracks.isNotEmpty) return play();
      final ch = await _api.channel('pistas-destacadas');
      return playTracks(ch.content.items.whereType<TrackItem>().map((i) => i.track).toList());
    }
    final r = await _api.search(query);
    if (r.tracks.isNotEmpty) {
      await playTracks(r.tracks);
    } else if (r.albums.isNotEmpty) {
      final a = await _api.album(r.albums.first.id);
      await playTracks(a.tracks);
    } else if (r.artists.isNotEmpty) {
      final d = await _api.artist(r.artists.first.id);
      await playTracks(d.topTracks);
    }
  }
}
