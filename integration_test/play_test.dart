import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:spotycai/api/api.dart';
import 'package:spotycai/main.dart' as app;
import 'package:spotycai/player/player.dart';

/// Prueba en un emulador Android real: arranca la app, abre un disco de la
/// web y reproduce una pista. Si el servicio de audio fallara, la app se
/// cerraría y la prueba también.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> waitFor(WidgetTester tester, bool Function() done, {int seconds = 40}) async {
    for (var i = 0; i < seconds * 4 && !done(); i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  testWidgets('arranca, muestra el inicio y reproduce una copla', (tester) async {
    await app.main();
    await waitFor(tester, () => find.text('Novedades').evaluate().isNotEmpty);
    expect(find.text('Novedades'), findsWidgets);

    final album = await SpotycaiApi.instance.album(800);
    expect(album.tracks, isNotEmpty);

    final ctl = PlayerController.instance;

    // 1) Cola recordada de la última vez: UN solo toque en play debe sonar.
    ctl.debugRestore(album.tracks, index: 2);
    expect(ctl.current?.id, album.tracks[2].id);
    await ctl.togglePlay().timeout(const Duration(seconds: 60));
    await waitFor(tester, () => ctl.player.position > const Duration(seconds: 2), seconds: 120);
    expect(ctl.player.playing, isTrue, reason: 'un solo toque en play tras abrir la app');
    expect(ctl.player.position, greaterThan(const Duration(seconds: 2)));
    expect(ctl.current?.id, album.tracks[2].id);
    await ctl.player.pause();

    // 2) Elegir un disco y pulsar una pista: un toque.
    // playTracks debe volver enseguida (no al acabar el disco), o el
    // aleatorio y Android Auto se quedarían esperando.
    await ctl.playTracks(album.tracks).timeout(const Duration(seconds: 60));
    // La cola empieza en la primera pista del disco.
    expect(ctl.current?.id, album.tracks.first.id);

    // Suena de verdad (el emulador de CI es lento: se espera hasta 2 min).
    await waitFor(tester, () => ctl.player.position > const Duration(seconds: 2), seconds: 120);
    expect(ctl.player.playing, isTrue);
    expect(ctl.player.processingState, isNot(ProcessingState.idle));
    final ids = album.tracks.map((t) => t.id).toSet();
    expect(ids, contains(ctl.current?.id));

    // Pasar a la siguiente cambia de pista.
    final before = ctl.player.currentIndex ?? 0;
    if (before < album.tracks.length - 1) {
      await ctl.next();
      await waitFor(tester, () => (ctl.player.currentIndex ?? 0) != before, seconds: 30);
      expect(ctl.player.currentIndex, isNot(before));
    }

    await ctl.setShuffle(true);
    expect(ctl.player.shuffleModeEnabled, isTrue);
    await ctl.setShuffle(false);

    await ctl.player.pause();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(Scaffold), findsWidgets);
  });
}
