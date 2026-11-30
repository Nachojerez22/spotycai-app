import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../api/models.dart';
import '../../player/player.dart';
import '../album_screen.dart';
import '../artist_screen.dart';
import '../actions.dart';
import '../channel_screen.dart';
import '../playlist_screen.dart';
import '../theme.dart';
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
            AspectRatio(aspectRatio: 1, child: Artwork(image, circle: circle, radius: 12)),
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
  Widget build(BuildContext context) {
    final color = modalidadColor(genre.name);
    return InkWell(
      onTap: () => openGenre(context, genre),
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              AspectRatio(aspectRatio: 1, child: Artwork(genre.image, radius: 0)),
              // Velo con el color de la modalidad.
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [color.withValues(alpha: 0.15), color.withValues(alpha: 0.55), Colors.black87],
                    ),
                  ),
                ),
              ),
              Positioned(top: 0, left: 0, right: 0, child: Container(height: 5, color: color)),
              Positioned(
                left: 12,
                right: 12,
                bottom: 10,
                child: Text(
                  genre.displayName,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: kCream,
                    shadows: const [Shadow(blurRadius: 6, color: Colors.black54)],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Título de sección con una serpentina debajo.
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.onSeeAll, this.color = kGold});

  final String title;
  final VoidCallback? onSeeAll;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 20, 8, 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 4),
              CustomPaint(size: const Size(46, 8), painter: _StreamerPainter(color)),
            ],
          ),
        ),
        if (onSeeAll != null) TextButton(onPressed: onSeeAll, child: const Text('Ver todo')),
      ],
    ),
  );
}

class _StreamerPainter extends CustomPainter {
  _StreamerPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Path()..moveTo(0, size.height / 2);
    const waves = 3;
    final w = size.width / waves;
    for (var i = 0; i < waves; i++) {
      p.relativeQuadraticBezierTo(w / 4, -size.height / 2, w / 2, 0);
      p.relativeQuadraticBezierTo(w / 4, size.height / 2, w / 2, 0);
    }
    canvas.drawPath(
      p,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_StreamerPainter old) => old.color != color;
}

/// Confeti y serpentinas para los fondos de los carteles.
class ConfettiPainter extends CustomPainter {
  const ConfettiPainter({this.seed = 7, this.opacity = 0.55});

  final int seed;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(seed);
    const colors = [kGold, kCaleta, kConfetti, kCream];
    final count = (size.width * size.height / 2200).clamp(8, 60).round();
    for (var i = 0; i < count; i++) {
      final paint = Paint()
        ..color = colors[i % colors.length].withValues(alpha: opacity * (0.5 + rnd.nextDouble() / 2));
      final c = Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height);
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(rnd.nextDouble() * math.pi);
      if (i.isEven) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(-3.5, -1.8, 7, 3.6), const Radius.circular(1)),
          paint,
        );
      } else {
        canvas.drawCircle(Offset.zero, 2.2, paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(ConfettiPainter old) => old.seed != seed || old.opacity != opacity;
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
      SectionHeader(title: title, onSeeAll: onSeeAll),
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
