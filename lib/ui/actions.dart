import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../api/account.dart';
import '../api/api.dart';
import '../api/models.dart';
import '../player/player.dart';
import 'login_screen.dart';
import 'widgets/artwork.dart';
import 'widgets/cards.dart';

void showMessage(BuildContext context, String text) {
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating));
}

/// Abre el inicio de sesión si hace falta. Devuelve true si hay sesión.
Future<bool> requireLogin(BuildContext context) async {
  if (Account.instance.loggedIn) return true;
  final ok = await Navigator.of(
    context,
    rootNavigator: true,
  ).push<bool>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => const LoginScreen()));
  return ok == true && Account.instance.loggedIn;
}

Future<void> toggleLike(BuildContext context, String type, int id) async {
  if (!await requireLogin(context)) return;
  try {
    await Account.instance.toggleLike(type, id);
  } catch (e) {
    if (context.mounted) showMessage(context, '$e');
  }
}

void share(String title, String url) => SharePlus.instance.share(ShareParams(text: '$title\n$url'));

/// Botón de corazón que refleja el estado de la cuenta.
class LikeButton extends StatelessWidget {
  const LikeButton({super.key, required this.type, required this.id, this.size});

  final String type;
  final int id;
  final double? size;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Account.instance,
    builder: (context, _) {
      final liked = Account.instance.isLiked(type, id);
      return IconButton(
        iconSize: size,
        tooltip: liked ? 'Quitar de Me gusta' : 'Me gusta',
        icon: Icon(
          liked ? Icons.favorite : Icons.favorite_border,
          color: liked ? Theme.of(context).colorScheme.primary : null,
        ),
        onPressed: () => toggleLike(context, type, id),
      );
    },
  );
}

/// Menú de opciones de una pista.
Future<void> showTrackMenu(BuildContext context, Track t, {Playlist? fromPlaylist, VoidCallback? onRemoved}) {
  final ctl = PlayerController.instance;
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    showDragHandle: true,
    builder: (sheet) {
      void close() => Navigator.pop(sheet);
      return SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Artwork(t.artwork, size: 48),
                title: Text(t.name, maxLines: 2, overflow: TextOverflow.ellipsis),
                subtitle: Text(t.artistNames, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              const Divider(),
              ListenableBuilder(
                listenable: Account.instance,
                builder: (_, _) {
                  final liked = Account.instance.isLiked('track', t.id);
                  return ListTile(
                    leading: Icon(liked ? Icons.favorite : Icons.favorite_border),
                    title: Text(liked ? 'Quitar de Me gusta' : 'Me gusta'),
                    onTap: () {
                      close();
                      toggleLike(context, 'track', t.id);
                    },
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.playlist_play),
                title: const Text('Reproducir a continuación'),
                onTap: () {
                  close();
                  ctl.playNext([t]);
                  showMessage(context, 'Sonará a continuación');
                },
              ),
              ListTile(
                leading: const Icon(Icons.queue_music),
                title: const Text('Añadir a la cola'),
                onTap: () {
                  close();
                  ctl.addToQueue([t]);
                  showMessage(context, 'Añadida a la cola');
                },
              ),
              ListTile(
                leading: const Icon(Icons.playlist_add),
                title: const Text('Añadir a una lista'),
                onTap: () {
                  close();
                  addToPlaylist(context, [t]);
                },
              ),
              if (fromPlaylist != null && fromPlaylist.ownerId == Account.instance.user?.id)
                ListTile(
                  leading: const Icon(Icons.playlist_remove),
                  title: const Text('Quitar de esta lista'),
                  onTap: () async {
                    close();
                    try {
                      await SpotycaiApi.instance.removeFromPlaylist(fromPlaylist.id, [t.id]);
                      onRemoved?.call();
                    } catch (e) {
                      if (context.mounted) showMessage(context, '$e');
                    }
                  },
                ),
              if (t.album != null && t.album!.id > 0)
                ListTile(
                  leading: const Icon(Icons.album),
                  title: const Text('Ir al disco'),
                  onTap: () {
                    close();
                    openAlbum(context, t.album!);
                  },
                ),
              for (final a in t.artists)
                ListTile(
                  leading: const Icon(Icons.person),
                  title: Text('Ir a ${a.name}', maxLines: 1, overflow: TextOverflow.ellipsis),
                  onTap: () {
                    close();
                    openArtist(context, a);
                  },
                ),
              ListTile(
                leading: const Icon(Icons.share),
                title: const Text('Compartir'),
                onTap: () {
                  close();
                  share(t.name, t.webUrl);
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Elige (o crea) una lista y le añade las pistas.
Future<void> addToPlaylist(BuildContext context, List<Track> tracks) async {
  if (!await requireLogin(context) || !context.mounted) return;
  final api = SpotycaiApi.instance;
  final chosen = await showModalBottomSheet<Playlist>(
    context: context,
    useRootNavigator: true,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      builder: (_, scroll) => FutureBuilder<Paged<Playlist>>(
        future: api.myPlaylists(),
        builder: (_, snap) {
          if (snap.hasError) return Center(child: Text('${snap.error}'));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final lists = snap.data!.items.where(
            (p) => p.ownerId == null || p.ownerId == Account.instance.user?.id,
          );
          return ListView(
            controller: scroll,
            children: [
              ListTile(
                leading: const Icon(Icons.add),
                title: const Text('Nueva lista'),
                onTap: () async {
                  final p = await createPlaylistDialog(sheet);
                  if (p != null && sheet.mounted) Navigator.pop(sheet, p);
                },
              ),
              for (final p in lists)
                ListTile(
                  leading: Artwork(p.image, size: 44),
                  title: Text(p.name),
                  onTap: () => Navigator.pop(sheet, p),
                ),
            ],
          );
        },
      ),
    ),
  );
  if (chosen == null) return;
  try {
    await api.addToPlaylist(chosen.id, [for (final t in tracks) t.id]);
    if (context.mounted) showMessage(context, 'Añadido a "${chosen.name}"');
  } catch (e) {
    if (context.mounted) showMessage(context, '$e');
  }
}

Future<Playlist?> createPlaylistDialog(BuildContext context) async {
  final name = TextEditingController();
  var isPublic = false;
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialog) => StatefulBuilder(
      builder: (dialog, setState) => AlertDialog(
        title: const Text('Nueva lista'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Nombre'),
              onSubmitted: (_) => Navigator.pop(dialog, true),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Pública'),
              value: isPublic,
              onChanged: (v) => setState(() => isPublic = v),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Crear')),
        ],
      ),
    ),
  );
  final n = name.text.trim();
  name.dispose();
  if (ok != true || n.isEmpty) return null;
  try {
    return await SpotycaiApi.instance.createPlaylist(n, isPublic: isPublic);
  } catch (e) {
    if (context.mounted) showMessage(context, '$e');
    return null;
  }
}
