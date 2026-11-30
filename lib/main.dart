import 'package:flutter/material.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'ui/shell.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.spotycai.app.audio',
    androidNotificationChannelName: 'Reproducción',
    androidNotificationOngoing: true,
  );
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
