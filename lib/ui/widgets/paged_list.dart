import 'package:flutter/material.dart';

import '../../api/models.dart';
import 'states.dart';

/// Lista que carga páginas de la API al llegar al final.
class PagedList<T> extends StatefulWidget {
  const PagedList({
    super.key,
    required this.load,
    required this.itemBuilder,
    this.header,
    this.empty = 'No hay nada todavía.',
  });

  final Future<Paged<T>> Function(int page) load;
  final Widget Function(BuildContext, List<T> items, int index) itemBuilder;
  final Widget Function(List<T> items)? header;
  final String empty;

  @override
  State<PagedList<T>> createState() => _PagedListState<T>();
}

class _PagedListState<T> extends State<PagedList<T>> {
  final _items = <T>[];
  int? _next = 1;
  bool _loading = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool reset = false}) async {
    if (reset) {
      _items.clear();
      _next = 1;
    }
    if (_loading || _next == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final p = await widget.load(_next!);
      if (!mounted) return;
      setState(() {
        _items.addAll(p.items);
        _next = p.nextPage;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty && _loading) return const LoadingView();
    if (_items.isEmpty && _error != null) {
      return ErrorView(onRetry: () => _load(reset: true), message: '$_error');
    }
    final header = widget.header?.call(_items);
    return RefreshIndicator(
      onRefresh: () => _load(reset: true),
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.extentAfter < 600) _load();
          return false;
        },
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: _items.length + 2,
          itemBuilder: (context, i) {
            if (i == 0) {
              return Column(
                children: [
                  ?header,
                  if (_items.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(widget.empty, textAlign: TextAlign.center),
                    ),
                ],
              );
            }
            if (i == _items.length + 1) {
              return Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: _loading
                      ? const CircularProgressIndicator()
                      : _error != null
                      ? TextButton(onPressed: _load, child: const Text('Reintentar'))
                      : const SizedBox(),
                ),
              );
            }
            return widget.itemBuilder(context, _items, i - 1);
          },
        ),
      ),
    );
  }
}
