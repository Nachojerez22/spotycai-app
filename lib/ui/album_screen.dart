import 'package:flutter/material.dart';

import '../api/api.dart';
import '../api/models.dart';
import '../player/player.dart';
import 'actions.dart';
import 'widgets/artwork.dart';
import 'widgets/cards.dart';
import 'widgets/states.dart';

class AlbumScreen extends StatelessWidget {
  const AlbumScreen({super.key, required this.album});

  final Album album;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      actions: [
        LikeButton(type: 'album', id: album.id),
        IconButton(icon: const Icon(Icons.share), onPressed: () => share(album.name, album.webUrl)),
      ],
    ),
    body: AsyncView<Album>(
      load: () => SpotycaiApi.instance.album(album.id),
      builder: (context, a) {
        final text = Theme.of(context).textTheme;
        return ListView(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 48),
              child: AspectRatio(aspectRatio: 1, child: Artwork(a.image, radius: 10)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Text(a.name, style: text.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Wrap(
                children: [
                  for (final ar in a.artists)
                    TextButton(onPressed: () => openArtist(context, ar), child: Text(ar.name)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      [
                        if (a.releaseDate != null) '${a.releaseDate!.year}',
                        '${a.tracks.length} pistas',
                      ].join(' · '),
                      style: text.bodyMedium?.copyWith(color: Colors.white60),
                    ),
                  ),
                  PopupMenuButton<String>(
                    enabled: a.tracks.isNotEmpty,
                    onSelected: (v) {
                      final ctl = PlayerController.instance;
                      switch (v) {
                        case 'next':
                          ctl.playNext(a.tracks);
                          showMessage(context, 'Sonará a continuación');
                        case 'queue':
                          ctl.addToQueue(a.tracks);
                          showMessage(context, 'Añadido a la cola');
                        case 'playlist':
                          addToPlaylist(context, a.tracks);
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'next', child: Text('Reproducir a continuación')),
                      PopupMenuItem(value: 'queue', child: Text('Añadir a la cola')),
                      PopupMenuItem(value: 'playlist', child: Text('Añadir a una lista')),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.shuffle),
                    onPressed: a.tracks.isEmpty
                        ? null
                        : () async {
                            await PlayerController.instance.playTracks(a.tracks);
                            await PlayerController.instance.setShuffle(true);
                          },
                  ),
                  IconButton.filled(
                    iconSize: 32,
                    icon: const Icon(Icons.play_arrow),
                    onPressed: a.tracks.isEmpty ? null : () => PlayerController.instance.playTracks(a.tracks),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < a.tracks.length; i++)
              TrackTile(tracks: a.tracks, index: i, showArtwork: false),
            const SizedBox(height: 24),
          ],
        );
      },
    ),
  );
}
