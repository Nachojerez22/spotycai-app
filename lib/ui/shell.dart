import 'package:flutter/material.dart';

import 'channel_screen.dart';
import 'home_screen.dart';
import 'mini_player.dart';
import 'search_screen.dart';

/// Barra inferior con una pila de navegación por pestaña y el mini
/// reproductor siempre visible encima.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _index = 0;
  final _keys = List.generate(4, (_) => GlobalKey<NavigatorState>());

  static final _roots = <Widget Function()>[
    () => const HomeScreen(),
    () => const ChannelScreen(slug: 'modalidades', title: 'Modalidades'),
    () => const ChannelScreen(slug: 'autores', title: 'Autores'),
    () => const SearchScreen(),
  ];

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop) return;
      final nav = _keys[_index].currentState!;
      if (nav.canPop()) {
        nav.pop();
      } else if (_index != 0) {
        setState(() => _index = 0);
      } else {
        Navigator.of(context).maybePop();
      }
    },
    child: Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          for (var i = 0; i < 4; i++)
            Navigator(
              key: _keys[i],
              onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => _roots[i]()),
            ),
        ],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MiniPlayer(),
          NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (i) {
              if (i == _index) {
                _keys[i].currentState?.popUntil((r) => r.isFirst);
              } else {
                setState(() => _index = i);
              }
            },
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home),
                label: 'Inicio',
              ),
              NavigationDestination(
                icon: Icon(Icons.sell_outlined),
                selectedIcon: Icon(Icons.sell),
                label: 'Modalidades',
              ),
              NavigationDestination(
                icon: Icon(Icons.people_outline),
                selectedIcon: Icon(Icons.people),
                label: 'Autores',
              ),
              NavigationDestination(icon: Icon(Icons.search), label: 'Buscar'),
            ],
          ),
        ],
      ),
    ),
  );
}
