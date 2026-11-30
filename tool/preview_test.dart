// Capturas de las pantallas con datos reales guardados (no se ejecuta en CI).
//   flutter test tool/preview_test.dart --update-goldens
import 'dart:io';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotycai/api/api.dart';
import 'package:spotycai/api/models.dart';
import 'package:spotycai/ui/album_screen.dart';
import 'package:spotycai/ui/login_screen.dart';
import 'package:spotycai/ui/shell.dart';
import 'package:spotycai/ui/theme.dart';

class _Fixtures implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    final path = o.uri.path;
    String file;
    if (path.contains('/channel/')) {
      file = 'ch_${path.split('/').last}.json';
    } else if (path.contains('/albums/')) {
      file = 'album.json';
    } else {
      return ResponseBody.fromString(
        '{}',
        200,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      );
    }
    final f = File('tool/preview_data/$file');
    if (!f.existsSync()) return ResponseBody.fromString('{"message":"x"}', 404);
    return ResponseBody.fromString(
      f.readAsStringSync(),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Future<void> _font(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    loader.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
  }
  await loader.load();
}

void main() {
  const fonts = '/root/sdk/flutter/bin/cache/artifacts/material_fonts';
  setUpAll(() async {
    await _font('Roboto', [
      '$fonts/Roboto-Regular.ttf',
      '$fonts/Roboto-Medium.ttf',
      '$fonts/Roboto-Bold.ttf',
    ]);
    await _font('MaterialIcons', ['$fonts/MaterialIcons-Regular.otf']);
    await _font('LilitaOne', ['assets/fonts/LilitaOne-Regular.ttf']);
    final dio = Dio(BaseOptions(baseUrl: '${SpotycaiApi.baseUrl}/api/v1/'))..httpClientAdapter = _Fixtures();
    SpotycaiApi.instance = SpotycaiApi(dio: dio, cookies: CookieJar());
  });

  Future<void> shot(WidgetTester tester, Widget home, String name, {Future<void> Function()? then}) async {
    tester.view.physicalSize = const Size(1080, 2280);
    tester.view.devicePixelRatio = 2.7;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: home),
      );
      for (var i = 0; i < 30; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump(const Duration(milliseconds: 50));
      }
      if (then != null) await then();
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump(const Duration(milliseconds: 50));
      }
    });
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('previews/$name.png'));
  }

  testWidgets('inicio', (t) => shot(t, const Shell(), 'inicio'));
  testWidgets('modalidades', (t) async {
    await shot(
      t,
      const Shell(),
      'modalidades',
      then: () async {
        await t.tap(find.text('Modalidades').last);
      },
    );
  });
  testWidgets(
    'disco',
    (t) => shot(
      t,
      AlbumScreen(
        album: Album(id: 800, name: '', artists: []),
      ),
      'disco',
    ),
  );
  testWidgets('login', (t) => shot(t, const LoginScreen(), 'login'));
}
