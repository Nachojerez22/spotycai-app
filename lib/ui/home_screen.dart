import 'package:flutter/material.dart';

import '../api/api.dart';
import '../api/models.dart';
import 'widgets/cards.dart';
import 'widgets/states.dart';

/// Inicio: los mismos canales que el menú de la web, en filas horizontales.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  static const channels = ['novedades', 'discos-destacados', 'pistas-destacadas'];

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<List<Channel>> _future = _load();

  /// Si falla un canal se muestran los demás; solo es error si fallan todos.
  Future<List<Channel>> _load() async {
    final results = await Future.wait(
      HomeScreen.channels.map(
        (s) => SpotycaiApi.instance.channel(s).then<Channel?>((c) => c, onError: (_) => null),
      ),
    );
    final ok = results.whereType<Channel>().toList();
    if (ok.isEmpty) throw ApiException('No se ha podido cargar. Comprueba tu conexión.');
    return ok;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Image.network(
        'https://content-sca.s3.us-east-005.backblazeb2.com/branding-images/5c2fa29a-6968-4963-8945-1d852011a8b7.png',
        height: 32,
        errorBuilder: (_, _, _) => const Text('Spotycai'),
      ),
    ),
    body: FutureBuilder<List<Channel>>(
      future: _future,
      builder: (context, snap) {
        if (snap.hasError) return ErrorView(onRetry: () => setState(() => _future = _load()));
        if (!snap.hasData) return const LoadingView();
        return RefreshIndicator(
          onRefresh: () async {
            final f = _load();
            setState(() => _future = f);
            await f;
          },
          child: ListView(
            children: [for (final ch in snap.data!) _channelSection(context, ch), const SizedBox(height: 24)],
          ),
        );
      },
    ),
  );

  Widget _channelSection(BuildContext context, Channel ch) {
    if (ch.contentModel == 'track') {
      final tracks = ch.content.items.whereType<TrackItem>().map((i) => i.track).toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 8, 4),
            child: Row(
              children: [
                Expanded(child: Text(ch.name, style: Theme.of(context).textTheme.titleLarge)),
                TextButton(onPressed: () => openChannel(context, ch), child: const Text('Ver todo')),
              ],
            ),
          ),
          for (var i = 0; i < tracks.length && i < 5; i++) TrackTile(tracks: tracks, index: i),
        ],
      );
    }
    return Section(
      title: ch.name,
      onSeeAll: () => openChannel(context, ch),
      children: [for (final item in ch.content.items.take(20)) contentCard(item, ch.content.items)],
    );
  }
}
