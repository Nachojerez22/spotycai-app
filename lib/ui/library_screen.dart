import 'package:flutter/material.dart';

import '../api/account.dart';
import '../api/api.dart';
import '../api/models.dart';
import '../player/player.dart';
import 'actions.dart';
import 'playlist_screen.dart';
import 'widgets/artwork.dart';
import 'widgets/cards.dart';
import 'widgets/paged_list.dart';

/// Biblioteca del usuario: Me gusta, discos, autores y listas.
class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Account.instance,
    builder: (context, _) {
      final account = Account.instance;
      if (!account.loggedIn) return const _LoggedOut();
      final user = account.user;
      return DefaultTabController(
        length: 4,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Biblioteca'),
            actions: [
              PopupMenuButton<String>(
                icon: CircleAvatar(
                  radius: 16,
                  backgroundColor: Colors.white12,
                  foregroundImage: user?.image != null ? NetworkImage(user!.image!) : null,
                  child: Text(user?.name.characters.first.toUpperCase() ?? '?'),
                ),
                itemBuilder: (_) => [
                  PopupMenuItem(
                    enabled: false,
                    child: Text(
                      user?.email ?? user?.name ?? '',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ),
                  const PopupMenuItem(value: 'logout', child: Text('Cerrar sesión')),
                ],
                onSelected: (v) async {
                  if (v == 'logout') await account.logout();
                },
              ),
              const SizedBox(width: 8),
            ],
            bottom: const TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: [
                Tab(text: 'Me gusta'),
                Tab(text: 'Listas'),
                Tab(text: 'Discos'),
                Tab(text: 'Autores'),
              ],
            ),
          ),
          body: const TabBarView(children: [_LikedTracks(), _Playlists(), _LikedAlbums(), _LikedArtists()]),
        ),
      );
    },
  );
}

class _LoggedOut extends StatelessWidget {
  const _LoggedOut();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Biblioteca')),
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.library_music, size: 72, color: Colors.white24),
            const SizedBox(height: 16),
            const Text(
              'Inicia sesión para guardar tus coplas favoritas, seguir a tus autores y hacer tus propias listas.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton(onPressed: () => requireLogin(context), child: const Text('Iniciar sesión')),
          ],
        ),
      ),
    ),
  );
}

class _LikedTracks extends StatelessWidget {
  const _LikedTracks();

  @override
  Widget build(BuildContext context) => PagedList<Track>(
    load: (page) => SpotycaiApi.instance.likedTracks(page: page),
    empty: 'Pulsa el corazón en cualquier pista para guardarla aquí.',
    header: (items) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Row(
        children: [
          Expanded(child: Text('${items.length} pistas')),
          IconButton(
            tooltip: 'Aleatorio',
            icon: const Icon(Icons.shuffle),
            onPressed: () async {
              final ctl = PlayerController.instance;
              await ctl.playTracks(items, index: 0);
              await ctl.setShuffle(true);
            },
          ),
          IconButton.filled(
            icon: const Icon(Icons.play_arrow),
            onPressed: () => PlayerController.instance.playTracks(items),
          ),
        ],
      ),
    ),
    itemBuilder: (context, items, i) => TrackTile(tracks: items, index: i),
  );
}

class _Playlists extends StatefulWidget {
  const _Playlists();

  @override
  State<_Playlists> createState() => _PlaylistsState();
}

class _PlaylistsState extends State<_Playlists> {
  var _key = UniqueKey();

  @override
  Widget build(BuildContext context) => PagedList<Playlist>(
    key: _key,
    load: (page) => SpotycaiApi.instance.myPlaylists(page: page),
    empty: 'Aún no tienes listas.',
    header: (_) => ListTile(
      leading: const CircleAvatar(child: Icon(Icons.add)),
      title: const Text('Nueva lista'),
      onTap: () async {
        final p = await createPlaylistDialog(context);
        if (p != null) setState(() => _key = UniqueKey());
      },
    ),
    itemBuilder: (context, items, i) {
      final p = items[i];
      return ListTile(
        leading: Artwork(p.image, size: 52),
        title: Text(p.name),
        subtitle: Text(p.isPublic ? 'Pública' : 'Privada'),
        onTap: () async {
          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => PlaylistScreen(playlist: p)));
          if (mounted) setState(() => _key = UniqueKey());
        },
      );
    },
  );
}

class _LikedAlbums extends StatelessWidget {
  const _LikedAlbums();

  @override
  Widget build(BuildContext context) => PagedList<Album>(
    load: (page) => SpotycaiApi.instance.likedAlbums(page: page),
    empty: 'Los discos que marques con el corazón aparecerán aquí.',
    itemBuilder: (context, items, i) {
      final a = items[i];
      return ListTile(
        leading: Artwork(a.image, size: 52),
        title: Text(a.name),
        subtitle: Text(a.artistNames),
        onTap: () => openAlbum(context, a),
      );
    },
  );
}

class _LikedArtists extends StatelessWidget {
  const _LikedArtists();

  @override
  Widget build(BuildContext context) => PagedList<ArtistRef>(
    load: (page) => SpotycaiApi.instance.likedArtists(page: page),
    empty: 'Los autores que sigas aparecerán aquí.',
    itemBuilder: (context, items, i) {
      final a = items[i];
      return ListTile(
        leading: Artwork(a.image, size: 52, circle: true),
        title: Text(a.name),
        onTap: () => openArtist(context, a),
      );
    },
  );
}
