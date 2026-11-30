import 'package:flutter/material.dart';

import '../../api/models.dart';
import '../../player/player.dart';
import '../album_screen.dart';
import '../artist_screen.dart';
import '../channel_screen.dart';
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
  const TrackTile({super.key, required this.tracks, required this.index, this.showArtwork = true});

  final List<Track> tracks;
  final int index;
  final bool showArtwork;

  @override
  Widget build(BuildContext context) {
    final t = tracks[index];
    final ctl = PlayerController.instance;
    return StreamBuilder<Track?>(
      stream: ctl.currentStream,
      initialData: ctl.current,
      builder: (context, snap) {
        final playing = snap.data?.id == t.id;
        final color = playing ? Theme.of(context).colorScheme.primary : null;
        return ListTile(
          enabled: t.playable,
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
          subtitle: Text(t.artistNames, maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: Text(
            t.durationMs > 0 ? formatDuration(t.duration) : '',
            style: const TextStyle(color: Colors.white60),
          ),
          onTap: () => ctl.playTracks(tracks, index: index),
        );
      },
    );
  }
}

/// Muestra un elemento de canal con su tarjeta correspondiente.
Widget contentCard(ContentItem item) => switch (item) {
  AlbumItem(:final album) => AlbumCard(album),
  ArtistItem(:final artist) => ArtistCard(artist),
  GenreItem(:final genre) => GenreCard(genre),
  TrackItem(:final track) => AlbumCard(
    Album(id: track.album?.id ?? 0, name: track.name, artists: track.artists, image: track.artwork),
  ),
  ChannelItem(:final channel) => ListTile(title: Text(channel.name)),
};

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
        height: itemWidth + 62,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          children: [for (final c in children) SizedBox(width: itemWidth, child: c)],
        ),
      ),
    ],
  );
}
