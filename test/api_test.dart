import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotycai/api/api.dart';

/// Adaptador falso: guarda la última petición y devuelve una respuesta fija.
class FakeAdapter implements HttpClientAdapter {
  FakeAdapter(this.status, this.body, {this.contentType = 'application/json'});

  int status;
  String body;
  String contentType;
  RequestOptions? last;
  Object? lastBody;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancel,
  ) async {
    last = options;
    lastBody = options.data;
    return ResponseBody.fromString(
      body,
      status,
      headers: {
        Headers.contentTypeHeader: [contentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

(SpotycaiApi, FakeAdapter) make(int status, Object body, {String type = 'application/json'}) {
  final adapter = FakeAdapter(status, body is String ? body : jsonEncode(body), contentType: type);
  final dio = Dio(BaseOptions(baseUrl: '${SpotycaiApi.baseUrl}/api/v1/'))..httpClientAdapter = adapter;
  return (SpotycaiApi(dio: dio), adapter);
}

void main() {
  test('invitado: las lecturas llevan Referer de la web', () async {
    final (api, a) = make(200, {'query': 'x', 'results': {}});
    await api.search('x');
    expect(a.last!.headers['Referer'], 'https://play.spotycai.com/');
    expect(a.last!.headers['Authorization'], isNull);
  });

  test('invitado: el login NO lleva Referer (evita el error CSRF 419)', () async {
    final (api, a) = make(200, {
      'status': 'success',
      'user': {'id': 7, 'email': 'a@b.es', 'name': 'Ana', 'access_token': '7|abc'},
    });
    final s = await api.login(' a@b.es ', 'secreto');
    expect(a.last!.method, 'POST');
    expect(a.last!.headers['Referer'], isNull);
    expect((a.lastBody as Map)['token_name'], SpotycaiApi.tokenName);
    expect((a.lastBody as Map)['email'], 'a@b.es');
    expect(s.token, '7|abc');
    expect(s.user.name, 'Ana');
  });

  test('con sesión: token Bearer y sin Referer', () async {
    final (api, a) = make(200, {
      'pagination': {'data': [], 'next_page': null},
    });
    api.token = '7|abc';
    await api.likedTracks();
    expect(a.last!.headers['Authorization'], 'Bearer 7|abc');
    expect(a.last!.headers['Referer'], isNull);
  });

  test('errores de validación se muestran en español tal cual vienen', () async {
    final (api, _) = make(422, {
      'message': 'x',
      'errors': {
        'email': ['Estas credenciales no coinciden con nuestros registros.'],
      },
    });
    await expectLater(
      api.login('a@b.es', 'mal'),
      throwsA(isA<ApiException>().having((e) => e.message, 'message', contains('credenciales'))),
    );
  });

  test('401 con sesión al guardar algo avisa para cerrar la sesión', () async {
    final (api, _) = make(401, {'message': ''});
    api.token = 'caducado';
    var avisado = false;
    api.onUnauthorized = () => avisado = true;
    await expectLater(api.addToLibrary('track', 1), throwsA(isA<ApiException>()));
    expect(avisado, isTrue);
  });

  test('una ruta inexistente que devuelve la web (HTML) es un error', () async {
    final (api, _) = make(200, '<!DOCTYPE html><html></html>', type: 'text/html');
    await expectLater(api.playlist(1), throwsA(isA<ApiException>()));
  });

  test('verificación en dos pasos: mensaje claro', () async {
    final (api, _) = make(200, {'two_factor': true});
    await expectLater(
      api.login('a@b.es', 'x'),
      throwsA(isA<ApiException>().having((e) => e.message, 'message', contains('dos pasos'))),
    );
  });

  test('registro con confirmación de correo pendiente devuelve null', () async {
    final (api, _) = make(200, {'status': 'needs_email_verification', 'message': 'Revisa tu correo'});
    expect(await api.register('a@b.es', '12345678'), isNull);
  });

  test('bootstrap-data: usuario y "me gusta"', () async {
    final (api, _) = make(200, {
      'data': jsonEncode({
        'user': {'id': 7, 'name': 'Ana'},
        'likes': {
          'track': {'15435': true},
          'album': {'800': true},
          'artist': {},
        },
      }),
    });
    api.token = 't';
    final d = await api.account();
    expect(d.user!.id, 7);
    expect(d.likes, {'track:15435', 'album:800'});
  });

  test('me gusta y listas envían lo mismo que la web', () async {
    final (api, a) = make(200, {'status': 'success'});
    api.token = 't';
    await api.addToLibrary('track', 5);
    expect(a.last!.path, 'users/me/add-to-library');
    expect(a.lastBody, {
      'likeables': [
        {'likeable_id': 5, 'likeable_type': 'track'},
      ],
    });
    await api.addToPlaylist(9, [1, 2]);
    expect(a.last!.path, 'playlists/9/tracks/add');
    expect(a.lastBody, {
      'ids': [1, 2],
    });
  });

  test('login: token dentro de bootstrapData codificado como texto', () async {
    final (api, _) = make(200, {
      'status': 'success',
      'bootstrapData': jsonEncode({
        'user': {'id': 3, 'email': 'a@b.es', 'access_token': '3|xyz'},
        'settings': {},
      }),
    });
    final s = await api.login('a@b.es', 'x');
    expect(s.token, '3|xyz');
    expect(s.user.id, 3);
  });

  test('login: token en la raíz y usuario aparte', () async {
    final (api, _) = make(200, {
      'access_token': '4|t',
      'data': {
        'user': {'id': 4, 'name': 'Luis'},
      },
    });
    final s = await api.login('a@b.es', 'x');
    expect(s.token, '4|t');
    expect(s.user.name, 'Luis');
  });

  test('un 401 en una lectura no cierra la sesión', () async {
    final (api, _) = make(401, {'message': ''});
    api.token = 't';
    var cerrada = false;
    api.onUnauthorized = () => cerrada = true;
    await expectLater(api.account(), throwsA(isA<ApiException>()));
    expect(cerrada, isFalse);
  });
}
