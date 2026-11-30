import 'package:flutter/material.dart';

import '../api/api.dart';
import '../api/models.dart';
import 'widgets/cards.dart';
import 'widgets/states.dart';

/// Pantalla genérica para cualquier canal de la web (Novedades, Autores,
/// Modalidades, una modalidad concreta...). Carga más al llegar al final.
class ChannelScreen extends StatefulWidget {
  const ChannelScreen({super.key, required this.slug, this.restriction, this.title, this.showAppBar = true});

  final String slug;
  final String? restriction;
  final String? title;
  final bool showAppBar;

  @override
  State<ChannelScreen> createState() => _ChannelScreenState();
}

class _ChannelScreenState extends State<ChannelScreen> {
  Channel? _channel;
  final _items = <ContentItem>[];
  int? _nextPage = 1;
  bool _loading = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading || (_nextPage == null && !reset)) return;
    setState(() {
      _loading = true;
      _error = null;
      if (reset) {
        _items.clear();
        _nextPage = 1;
      }
    });
    try {
      final ch = await SpotycaiApi.instance.channel(
        widget.slug,
        restriction: widget.restriction,
        page: _nextPage!,
      );
      if (!mounted) return;
      setState(() {
        _channel = ch;
        _items.addAll(ch.content.items);
        _nextPage = ch.content.nextPage;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.title ?? _channel?.name ?? '';
    return Scaffold(
      appBar: widget.showAppBar ? AppBar(title: Text(title)) : null,
      body: _body(),
    );
  }

  Widget _body() {
    if (_items.isEmpty && _loading) return const LoadingView();
    if (_items.isEmpty && _error != null) {
      return ErrorView(onRetry: () => _load(reset: true), message: '$_error');
    }
    final ch = _channel;
    if (ch == null) return const SizedBox();

    return RefreshIndicator(
      onRefresh: () => _load(reset: true),
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.extentAfter < 600) _load();
          return false;
        },
        child: CustomScrollView(slivers: [..._content(ch), _footer()]),
      ),
    );
  }

  List<Widget> _content(Channel ch) {
    // Canal de canales (p. ej. una modalidad): una sección por subcanal.
    if (ch.contentModel == 'channel') {
      return [
        for (final item in _items.whereType<ChannelItem>())
          if (item.channel.content.items.isNotEmpty) SliverToBoxAdapter(child: _subChannel(item.channel)),
      ];
    }
    if (ch.contentModel == 'track') {
      final tracks = _items.whereType<TrackItem>().map((i) => i.track).toList();
      return [
        SliverList.builder(
          itemCount: tracks.length,
          itemBuilder: (_, i) => TrackTile(tracks: tracks, index: i),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.all(12),
        sliver: SliverGrid.builder(
          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 200,
            childAspectRatio: ch.contentModel == 'genre' ? 1 : 0.72,
          ),
          itemCount: _items.length,
          itemBuilder: (_, i) => contentCard(_items[i], _items),
        ),
      ),
    ];
  }

  Widget _subChannel(Channel sub) {
    if (sub.contentModel == 'track') {
      final tracks = sub.content.items.whereType<TrackItem>().map((i) => i.track).toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text(sub.name, style: Theme.of(context).textTheme.titleLarge),
          ),
          for (var i = 0; i < tracks.length && i < 10; i++) TrackTile(tracks: tracks, index: i),
        ],
      );
    }
    return Section(
      title: sub.name,
      onSeeAll: () => openChannel(context, sub),
      children: [for (final item in sub.content.items) contentCard(item, sub.content.items)],
    );
  }

  Widget _footer() => SliverToBoxAdapter(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: _loading
            ? const CircularProgressIndicator()
            : _error != null
            ? TextButton(onPressed: _load, child: const Text('Reintentar'))
            : const SizedBox(),
      ),
    ),
  );
}
