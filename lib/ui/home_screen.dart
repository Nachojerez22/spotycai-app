import 'package:flutter/material.dart';

import '../api/api.dart';
import '../api/models.dart';
import '../player/player.dart';
import '../util/carnaval.dart';
import 'theme.dart';
import 'widgets/cards.dart';
import 'widgets/logo.dart';
import 'widgets/states.dart';

/// Inicio: cartel del Carnaval, modalidades y los canales de la web.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  static const channels = ['novedades', 'discos-destacados', 'pistas-destacadas'];

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeData {
  _HomeData(this.channels, this.modalidades);

  final List<Channel> channels;
  final List<Genre> modalidades;
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<_HomeData> _future = _load();

  /// Si falla un canal se muestran los demás; solo es error si fallan todos.
  Future<_HomeData> _load() async {
    final api = SpotycaiApi.instance;
    final results = await Future.wait([
      for (final s in HomeScreen.channels) api.channel(s).then<Channel?>((c) => c, onError: (_) => null),
      api.channel('modalidades').then<Channel?>((c) => c, onError: (_) => null),
    ]);
    final ok = results.take(HomeScreen.channels.length).whereType<Channel>().toList();
    if (ok.isEmpty) throw ApiException('No se ha podido cargar. Comprueba tu conexión.');
    final mods = results.last?.content.items.whereType<GenreItem>().map((g) => g.genre).toList() ?? [];
    return _HomeData(ok, mods);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Logo(size: 24)),
    body: FutureBuilder<_HomeData>(
      future: _future,
      builder: (context, snap) {
        if (snap.hasError) return ErrorView(onRetry: () => setState(() => _future = _load()));
        if (!snap.hasData) return const LoadingView();
        final data = snap.data!;
        final tracks = data.channels
            .where((c) => c.contentModel == 'track')
            .expand((c) => c.content.items.whereType<TrackItem>().map((i) => i.track))
            .toList();
        return RefreshIndicator(
          onRefresh: () async {
            final f = _load();
            setState(() => _future = f);
            await f;
          },
          child: ListView(
            children: [
              _CarnavalBanner(tracks: tracks),
              if (data.modalidades.isNotEmpty) _ModalidadChips(modalidades: data.modalidades),
              for (final ch in data.channels) _channelSection(context, ch),
              const SizedBox(height: 24),
            ],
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
          SectionHeader(title: ch.name, onSeeAll: () => openChannel(context, ch)),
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

/// Cartel con la cuenta atrás para el Carnaval y un botón para escuchar.
class _CarnavalBanner extends StatelessWidget {
  const _CarnavalBanner({required this.tracks});

  final List<Track> tracks;

  @override
  Widget build(BuildContext context) {
    final status = CarnavalStatus.at(DateTime.now());
    final text = Theme.of(context).textTheme;
    final title = status.isNow
        ? '¡Ya es Carnaval en Cádiz!'
        : status.daysLeft == 1
        ? '¡Mañana es viernes de Carnaval!'
        : 'Faltan ${status.daysLeft} días';
    final subtitle = status.isNow
        ? 'Que no pare la copla: ponte lo más escuchado.'
        : status.daysLeft == 1
        ? 'Calienta la voz con lo más escuchado.'
        : 'para el viernes de Carnaval. Mientras, a ensayar.';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: kCarnavalGradient, borderRadius: BorderRadius.circular(20)),
        child: Stack(
          children: [
            // Confeti y serpentinas de fondo.
            const Positioned.fill(child: CustomPaint(painter: ConfettiPainter())),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 16, 20),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: text.headlineSmall?.copyWith(color: kCream, height: 1.1)),
                        const SizedBox(height: 6),
                        Text(
                          subtitle,
                          style: text.bodyMedium?.copyWith(color: kCream.withValues(alpha: 0.85)),
                        ),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          onPressed: tracks.isEmpty
                              ? null
                              : () async {
                                  final ctl = PlayerController.instance;
                                  await ctl.playTracks(tracks);
                                  await ctl.setShuffle(true);
                                },
                          icon: const Icon(Icons.shuffle),
                          label: const Text('Escuchar coplas'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const LogoMark(height: 64),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Acceso rápido a las modalidades, cada una con su color.
class _ModalidadChips extends StatelessWidget {
  const _ModalidadChips({required this.modalidades});

  final List<Genre> modalidades;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 56,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      itemCount: modalidades.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (context, i) {
        final g = modalidades[i];
        final color = modalidadColor(g.name);
        return ActionChip(
          avatar: CircleAvatar(backgroundColor: color, radius: 6),
          label: Text(g.displayName),
          backgroundColor: color.withValues(alpha: 0.18),
          side: BorderSide(color: color.withValues(alpha: 0.6)),
          onPressed: () => openGenre(context, g),
        );
      },
    ),
  );
}
