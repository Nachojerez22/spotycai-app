import 'package:flutter/material.dart';

import '../api/account.dart';
import '../api/api.dart';
import '../api/models.dart';
import '../player/player.dart';
import 'actions.dart';
import 'widgets/artwork.dart';
import 'widgets/cards.dart';
import 'widgets/states.dart';

class PlaylistScreen extends StatefulWidget {
  const PlaylistScreen({super.key, required this.playlist});

  final Playlist playlist;

  @override
  State<PlaylistScreen> createState() => _PlaylistScreenState();
}

class _PlaylistScreenState extends State<PlaylistScreen> {
  late Future<List<Track>> _future = _load();

  /// Carga todas las páginas de la lista (las listas suelen ser cortas).
  Future<List<Track>> _load() async {
    final api = SpotycaiApi.instance;
    final all = <Track>[];
    int? page = 1;
    while (page != null && all.length < 1000) {
      final p = await api.playlistTracks(widget.playlist.id, page: page);
      all.addAll(p.items);
      page = p.nextPage;
    }
    return all;
  }

  void _reload() => setState(() => _future = _load());

  bool get _mine => widget.playlist.ownerId != null && widget.playlist.ownerId == Account.instance.user?.id;

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Borrar lista'),
        content: Text('¿Seguro que quieres borrar "${widget.playlist.name}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Borrar')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await SpotycaiApi.instance.deletePlaylist(widget.playlist.id);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showMessage(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.playlist;
    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(icon: const Icon(Icons.share), onPressed: () => share(p.name, p.webUrl)),
          if (_mine)
            IconButton(icon: const Icon(Icons.delete_outline), tooltip: 'Borrar', onPressed: _delete),
        ],
      ),
      body: FutureBuilder<List<Track>>(
        future: _future,
        builder: (context, snap) {
          if (snap.hasError) return ErrorView(onRetry: _reload, message: '${snap.error}');
          if (!snap.hasData) return const LoadingView();
          final tracks = snap.data!;
          final text = Theme.of(context).textTheme;
          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView(
              children: [
                Center(child: Artwork(p.image ?? tracks.firstOrNull?.artwork, size: 200, radius: 10)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: Text(p.name, style: text.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          [if (p.ownerName != null) p.ownerName!, '${tracks.length} pistas'].join(' · '),
                          style: text.bodyMedium?.copyWith(color: Colors.white60),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.shuffle),
                        onPressed: tracks.isEmpty
                            ? null
                            : () async {
                                await PlayerController.instance.playTracks(tracks);
                                await PlayerController.instance.setShuffle(true);
                              },
                      ),
                      IconButton.filled(
                        iconSize: 32,
                        icon: const Icon(Icons.play_arrow),
                        onPressed: tracks.isEmpty ? null : () => PlayerController.instance.playTracks(tracks),
                      ),
                    ],
                  ),
                ),
                if (p.description != null)
                  Padding(padding: const EdgeInsets.all(16), child: Text(p.description!)),
                if (tracks.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Text(
                      'Esta lista está vacía. Añade pistas desde el menú ⋮ de cualquier copla.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                for (var i = 0; i < tracks.length; i++)
                  TrackTile(tracks: tracks, index: i, playlist: p, onRemoved: _reload),
                const SizedBox(height: 24),
              ],
            ),
          );
        },
      ),
    );
  }
}
