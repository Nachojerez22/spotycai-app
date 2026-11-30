import 'package:flutter/material.dart';

import '../api/api.dart';
import '../api/models.dart';
import '../player/player.dart';
import 'actions.dart';
import 'widgets/artwork.dart';
import 'widgets/cards.dart';
import 'widgets/states.dart';

class ArtistScreen extends StatelessWidget {
  const ArtistScreen({super.key, required this.artist});

  final ArtistRef artist;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(artist.name),
      actions: [
        LikeButton(type: 'artist', id: artist.id),
        IconButton(
          icon: const Icon(Icons.share),
          onPressed: () => share(artist.name, 'https://play.spotycai.com/artist/${artist.id}'),
        ),
      ],
    ),
    body: AsyncView<ArtistDetail>(
      load: () => SpotycaiApi.instance.artist(artist.id),
      builder: (context, d) => _ArtistBody(detail: d),
    ),
  );
}

class _ArtistBody extends StatefulWidget {
  const _ArtistBody({required this.detail});

  final ArtistDetail detail;

  @override
  State<_ArtistBody> createState() => _ArtistBodyState();
}

class _ArtistBodyState extends State<_ArtistBody> {
  late final _albums = [...widget.detail.albums.items];
  late int? _next = widget.detail.albums.nextPage;
  bool _loadingMore = false;

  Future<void> _more() async {
    if (_next == null || _loadingMore) return;
    setState(() => _loadingMore = true);
    try {
      final p = await SpotycaiApi.instance.artistAlbums(widget.detail.artist.id, page: _next!);
      setState(() {
        _albums.addAll(p.items);
        _next = p.nextPage;
      });
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.detail;
    final text = Theme.of(context).textTheme;
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            children: [
              const SizedBox(height: 8),
              Artwork(d.artist.image, size: 160, circle: true),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  d.artist.name,
                  textAlign: TextAlign.center,
                  style: text.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              Wrap(
                spacing: 8,
                children: [
                  for (final g in d.genres)
                    ActionChip(label: Text(g.displayName), onPressed: () => openGenre(context, g)),
                ],
              ),
              if (d.description != null)
                Padding(padding: const EdgeInsets.all(16), child: Text(d.description!)),
              if (d.topTracks.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: FilledButton.icon(
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Reproducir'),
                    onPressed: () => PlayerController.instance.playTracks(d.topTracks),
                  ),
                ),
            ],
          ),
        ),
        if (d.topTracks.isNotEmpty) ...[
          _header('Pistas populares'),
          SliverList.builder(
            itemCount: d.topTracks.length > 5 ? 5 : d.topTracks.length,
            itemBuilder: (_, i) => TrackTile(tracks: d.topTracks, index: i),
          ),
        ],
        if (_albums.isNotEmpty) ...[
          _header('Discos'),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 200,
                childAspectRatio: 0.72,
              ),
              itemCount: _albums.length,
              itemBuilder: (_, i) => AlbumCard(_albums[i]),
            ),
          ),
          if (_next != null)
            SliverToBoxAdapter(
              child: Center(
                child: _loadingMore
                    ? const Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator())
                    : TextButton(onPressed: _more, child: const Text('Cargar más discos')),
              ),
            ),
        ],
        if (d.similar.isNotEmpty)
          SliverToBoxAdapter(
            child: Section(title: 'Autores similares', children: [for (final a in d.similar) ArtistCard(a)]),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }

  Widget _header(String t) => SliverToBoxAdapter(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Text(t, style: Theme.of(context).textTheme.titleLarge),
    ),
  );
}
