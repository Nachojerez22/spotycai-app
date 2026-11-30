import 'package:flutter/material.dart';

import '../../api/models.dart';
import '../../player/player.dart';
import '../album_screen.dart';
import '../artist_screen.dart';
import '../actions.dart';
import '../channel_screen.dart';
import '../playlist_screen.dart';
import 'artwork.dart';

void openAlbum(BuildContext c, Album a) =>
    Navigator.of(c).push(MaterialPageRoute(builder: (_) => AlbumScreen(album: a)));

void openArtist(BuildContext c, ArtistRef a) =>
    Navigator.of(c).push(MaterialPageRoute(builder: (_) => ArtistScreen(artist: a)));

void openGenre(BuildContext c, Genre g) => Navigator.of(c).push(
  MaterialPageRoute(
    builder: (_) => ChannelScreen(slug: 'genre', restriction: g.name, title: g.displayName),
  ),
);

void openChannel(BuildContext c, Channel ch) => Navigator.of(c).push(
  MaterialPageRoute(
    builder: (_) => ChannelScreen(slug: ch.slug, restriction: ch.restriction, title: ch.name),
  ),
);

void openPlaylist(BuildContext c, Playlist p) =>
    Navigator.of(c).push(MaterialPageRoute(builder: (_) => PlaylistScreen(playlist: p)));

class _Card extends StatelessWidget {
  const _Card({required this.image, required this.title, this.subtitle, this.circle = false, this.onTap});

  final String? image;
  final String title;
  final String? subtitle;
  final bool circle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Column(
          crossAxisAlignment: circle ? CrossAxisAlignment.center : CrossAxisAlignment.start,
          children: [
            AspectRatio(aspectRatio: 1, child: Artwork(image, circle: circle)),
            const SizedBox(height: 6),
            Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: circle ? TextAlign.center : TextAlign.start,
              style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
            if (subtitle != null && subtitle!.isNotEmpty)
              Text(
                subtitle!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall?.copyWith(color: Colors.white60),
              ),
          ],
        ),
      ),
    );
  }
}

class AlbumCard extends StatelessWidget {
  const AlbumCard(this.album, {super.key});
  final Album album;

  @override
  Widget build(BuildContext context) => _Card(
    image: album.image,
    title: album.name,
    subtitle: album.artistNames,
    onTap: () => openAlbum(context, album),
  );
}

class ArtistCard extends StatelessWidget {
  const ArtistCard(this.artist, {super.key});
  final ArtistRef artist;

  @override
  Widget build(BuildContext context) =>
      _Card(image: artist.image, title: artist.name, circle: true, onTap: () => openArtist(context, artist));
}

class PlaylistCard extends StatelessWidget {
  const PlaylistCard(this.playlist, {super.key});
  final Playlist playlist;

  @override
  Widget build(BuildContext context) => _Card(
    image: playlist.image,
    title: playlist.name,
    subtitle: playlist.ownerName,
    onTap: () => openPlaylist(context, playlist),
  );
}

/// Pista mostrada como tarjeta (en cuadrículas y filas): al pulsar, suena.
class TrackCard extends StatelessWidget {
  const TrackCard({super.key, required this.tracks, required this.index});
  final List<Track> tracks;
  final int index;

  @override
  Widget build(BuildContext context) {
    final t = tracks[index];
    return GestureDetector(
      onLongPress: () => showTrackMenu(context, t),
      child: _Card(
        image: t.artwork,
        title: t.name,
        subtitle: t.artistNames,
        onTap: () => PlayerController.instance.playTracks(tracks, index: index),
      ),
    );
  }
}

class GenreCard extends StatelessWidget {
  const GenreCard(this.genre, {super.key});
  final Genre genre;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => openGenre(context, genre),
    borderRadius: BorderRadius.circular(8),
    child: Padding(
      padding: const EdgeInsets.all(4),
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          AspectRatio(aspectRatio: 1, child: Artwork(genre.image, radius: 8)),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Colors.black87],
                ),
              ),
            ),
          ),
          Positioned(
            left: 10,
            right: 10,
            bottom: 10,
            child: Text(
              genre.displayName,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    ),
  );
}

String formatDuration(Duration d) {
  final m = d.inMinutes;
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  return '$m:$s';
}

class TrackTile extends StatelessWidget {
  const TrackTile({
    super.key,
    required this.tracks,
    required this.index,
    this.showArtwork = true,
    this.playlist,
    this.onRemoved,
  });

  final List<Track> tracks;
  final int index;
  final bool showArtwork;

  /// Lista a la que pertenece (para poder quitar la pista de ella).
  final Playlist? playlist;
  final VoidCallback? onRemoved;

  @override
  Widget build(BuildContext context) {
    final t = tracks[index];
    final ctl = PlayerController.instance;
    void menu() => showTrackMenu(context, t, fromPlaylist: playlist, onRemoved: onRemoved);
    return StreamBuilder<Track?>(
      stream: ctl.currentStream,
      initialData: ctl.current,
      builder: (context, snap) {
        final playing = snap.data?.id == t.id;
        final color = playing ? Theme.of(context).colorScheme.primary : null;
        return ListTile(
          enabled: t.playable,
          contentPadding: const EdgeInsets.only(left: 16, right: 4),
          leading: showArtwork
              ? Artwork(t.artwork, size: 48)
              : SizedBox(
                  width: 28,
                  child: Text(
                    '${t.number ?? index + 1}',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: color ?? Colors.white60),
                  ),
                ),
          title: Text(
            t.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: color),
          ),
          subtitle: Text(
            [t.artistNames, if (t.durationMs > 0) formatDuration(t.duration)].join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: IconButton(icon: const Icon(Icons.more_vert), tooltip: 'Opciones', onPressed: menu),
          onTap: () => ctl.playTracks(tracks, index: index),
          onLongPress: menu,
        );
      },
    );
  }
}

/// Muestra un elemento de canal con su tarjeta correspondiente. [items] es
/// la lista completa, para que al pulsar una pista suene la lista entera.
Widget contentCard(ContentItem item, [List<ContentItem> items = const []]) {
  switch (item) {
    case AlbumItem(:final album):
      return AlbumCard(album);
    case ArtistItem(:final artist):
      return ArtistCard(artist);
    case GenreItem(:final genre):
      return GenreCard(genre);
    case PlaylistItem(:final playlist):
      return PlaylistCard(playlist);
    case TrackItem(:final track):
      final tracks = items.whereType<TrackItem>().map((i) => i.track).toList();
      final i = tracks.indexWhere((t) => t.id == track.id);
      return i < 0 ? TrackCard(tracks: [track], index: 0) : TrackCard(tracks: tracks, index: i);
    case ChannelItem(:final channel):
      return Builder(
        builder: (context) => ListTile(title: Text(channel.name), onTap: () => openChannel(context, channel)),
      );
  }
}

/// Fila horizontal con título y "Ver todo".
class Section extends StatelessWidget {
  const Section({
    super.key,
    required this.title,
    required this.children,
    this.onSeeAll,
    this.itemWidth = 150,
  });

  final String title;
  final List<Widget> children;
  final VoidCallback? onSeeAll;
  final double itemWidth;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 8, 4),
        child: Row(
          children: [
            Expanded(child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
            if (onSeeAll != null) TextButton(onPressed: onSeeAll, child: const Text('Ver todo')),
          ],
        ),
      ),
      SizedBox(
        // Carátula + 2 líneas de título + subtítulo + márgenes.
        height: itemWidth + 84,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          children: [for (final c in children) SizedBox(width: itemWidth, child: c)],
        ),
      ),
    ],
  );
}
