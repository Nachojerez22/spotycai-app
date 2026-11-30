import 'package:flutter/material.dart';

import '../api/api.dart';
import '../api/models.dart';
import '../player/player.dart';
import 'widgets/artwork.dart';
import 'widgets/cards.dart';
import 'widgets/states.dart';

class AlbumScreen extends StatelessWidget {
  const AlbumScreen({super.key, required this.album});

  final Album album;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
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
