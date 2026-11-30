import 'package:flutter/material.dart';

import 'api/account.dart';
import 'player/player.dart';
import 'ui/shell.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await PlayerController.instance.init();
  // La sesión se comprueba en segundo plano para no retrasar el arranque.
  Account.instance.init();
  runApp(const SpotycaiApp());
}

class SpotycaiApp extends StatelessWidget {
  const SpotycaiApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Spotycai',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    home: const Shell(),
  );
}
