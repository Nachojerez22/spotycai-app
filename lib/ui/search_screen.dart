import 'dart:async';

import 'package:flutter/material.dart';

import '../api/api.dart';
import '../api/models.dart';
import 'widgets/cards.dart';
import 'widgets/states.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  String _query = '';
  Future<SearchResults>? _future;

  void _onChanged(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      final query = q.trim();
      if (query == _query) return;
      setState(() {
        _query = query;
        _future = query.length < 2 ? null : SpotycaiApi.instance.search(query);
      });
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: TextField(
        controller: _controller,
        autofocus: false,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: 'Buscar autores, discos y coplas',
          border: InputBorder.none,
          suffixIcon: IconButton(
            icon: const Icon(Icons.clear),
            onPressed: () {
              _controller.clear();
              _onChanged('');
            },
          ),
        ),
        onChanged: _onChanged,
        onSubmitted: _onChanged,
      ),
    ),
    body: _future == null
        ? const Center(child: Icon(Icons.search, size: 72, color: Colors.white24))
        : FutureBuilder<SearchResults>(
            future: _future,
            builder: (context, snap) {
              if (snap.hasError) {
                return ErrorView(
                  onRetry: () => setState(() => _future = SpotycaiApi.instance.search(_query)),
                );
              }
              if (!snap.hasData) return const LoadingView();
              final r = snap.data!;
              if (r.isEmpty) return const Center(child: Text('Sin resultados'));
              return ListView(
                children: [
                  if (r.artists.isNotEmpty)
                    Section(title: 'Autores', children: [for (final a in r.artists) ArtistCard(a)]),
                  if (r.playlists.isNotEmpty)
                    Section(title: 'Listas', children: [for (final p in r.playlists) PlaylistCard(p)]),
                  if (r.albums.isNotEmpty)
                    Section(title: 'Discos', children: [for (final a in r.albums) AlbumCard(a)]),
                  if (r.tracks.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                      child: Text('Pistas', style: Theme.of(context).textTheme.titleLarge),
                    ),
                    for (var i = 0; i < r.tracks.length; i++) TrackTile(tracks: r.tracks, index: i),
                  ],
                  const SizedBox(height: 24),
                ],
              );
            },
          ),
  );
}
