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
    await ctl.playTracks(album.tracks);
    await waitFor(tester, () => ctl.player.position > const Duration(seconds: 2));

    expect(ctl.player.playing, isTrue);
    expect(ctl.player.processingState, isNot(ProcessingState.idle));
    expect(ctl.player.position, greaterThan(const Duration(seconds: 2)));
    expect(ctl.current?.id, album.tracks.first.id);

    // Mini reproductor visible y siguiente pista.
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(album.tracks.first.name), findsWidgets);
    await ctl.next();
    await waitFor(tester, () => ctl.current?.id == album.tracks[1].id, seconds: 10);
    expect(ctl.current?.id, album.tracks[1].id);

    await ctl.player.pause();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(Scaffold), findsWidgets);
  });
}
