import 'dart:convert';
import 'dart:typed_data';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotycai/api/api.dart';

/// Adaptador falso: guarda las peticiones y responde con lo indicado.
class FakeAdapter implements HttpClientAdapter {
  FakeAdapter(this.respond);

  ResponseBody Function(RequestOptions) respond;
  final requests = <RequestOptions>[];

  RequestOptions get last => requests.last;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancel,
  ) async {
    requests.add(options);
    return respond(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody json(int status, Object body, {Map<String, List<String>> headers = const {}}) =>
    ResponseBody.fromString(
      body is String ? body : jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [
          body is String && body.startsWith('<') ? 'text/html' : 'application/json',
        ],
        ...headers,
      },
    );

/// Responde a `sanctum/csrf-cookie` con una cookie XSRF y al resto con [body].
(SpotycaiApi, FakeAdapter) make(int status, Object body) {
  final adapter = FakeAdapter((o) {
    if (o.uri.path == '/sanctum/csrf-cookie') {
      return json(
        204,
        '',
        headers: {
          'set-cookie': ['XSRF-TOKEN=abc%3D%3D; path=/'],
        },
      );
    }
    return json(status, body);
  });
  final dio = Dio(BaseOptions(baseUrl: '${SpotycaiApi.baseUrl}/api/v1/'))..httpClientAdapter = adapter;
  return (SpotycaiApi(dio: dio, cookies: CookieJar()), adapter);
}

void main() {
  test('las lecturas llevan Referer de la web y no piden CSRF', () async {
    final (api, a) = make(200, {'query': 'x', 'results': {}});
    await api.search('x');
    expect(a.requests, hasLength(1));
    expect(a.last.headers['Referer'], 'https://play.spotycai.com/');
    expect(a.last.headers['X-XSRF-TOKEN'], isNull);
    expect(a.last.headers['Authorization'], isNull);
  });

  test('login: como la web (cookie CSRF, /auth/login y "recordarme")', () async {
    final (api, a) = make(200, {
      'status': 'success',
      'bootstrapData': jsonEncode({
        'user': {'id': 7, 'email': 'a@b.es', 'name': 'Ana'},
      }),
    });
    final u = await api.login(' a@b.es ', 'secreto');
    expect(a.requests.first.uri.path, '/sanctum/csrf-cookie');
    final login = a.last;
    expect(login.method, 'POST');
    expect(login.uri.toString(), 'https://play.spotycai.com/auth/login');
    expect(login.headers['X-XSRF-TOKEN'], 'abc==', reason: 'la cookie va decodificada en la cabecera');
    expect(login.headers['Referer'], 'https://play.spotycai.com/');
    expect(login.data, {'email': 'a@b.es', 'password': 'secreto', 'remember': true});
    expect(u.id, 7);
    expect(u.name, 'Ana');
  });

  test('la cookie CSRF se pide una vez y se reutiliza', () async {
    final (api, a) = make(200, {'status': 'success'});
    await api.addToLibrary('track', 1);
    await api.addToLibrary('track', 2);
    expect(a.requests.where((r) => r.uri.path == '/sanctum/csrf-cookie'), hasLength(1));
    expect(a.last.headers['Cookie'], contains('XSRF-TOKEN=abc%3D%3D'));
  });

  test('419 (CSRF caducado): renueva la cookie y repite una vez', () async {
    var posts = 0;
    final adapter = FakeAdapter((o) {
      if (o.uri.path == '/sanctum/csrf-cookie') {
        return json(
          204,
          '',
          headers: {
            'set-cookie': ['XSRF-TOKEN=nuevo; path=/'],
          },
        );
      }
      posts++;
      return posts == 1 ? json(419, {'message': 'CSRF token mismatch.'}) : json(200, {'status': 'success'});
    });
    final dio = Dio(BaseOptions(baseUrl: '${SpotycaiApi.baseUrl}/api/v1/'))..httpClientAdapter = adapter;
    final api = SpotycaiApi(dio: dio, cookies: CookieJar());
    await api.addToPlaylist(1, [2]);
    expect(posts, 2);
  });

  test('errores de validación se muestran tal cual vienen', () async {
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

  test('401 al guardar algo avisa de que la sesión ha caducado', () async {
    final (api, _) = make(401, {'message': ''});
    var avisado = false;
    api.onUnauthorized = () => avisado = true;
    await expectLater(api.addToLibrary('track', 1), throwsA(isA<ApiException>()));
    expect(avisado, isTrue);
  });

  test('un 401 en una lectura no cierra la sesión', () async {
    final (api, _) = make(401, {'message': ''});
    var cerrada = false;
    api.onUnauthorized = () => cerrada = true;
    await expectLater(api.likedTracks(), throwsA(isA<ApiException>()));
    expect(cerrada, isFalse);
  });

  test('una ruta inexistente que devuelve la web (HTML) es un error', () async {
    final (api, _) = make(200, '<!DOCTYPE html><html></html>');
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
    final d = await api.account();
    expect(d.user!.id, 7);
    expect(d.likes, {'track:15435', 'album:800'});
  });

  test('me gusta y listas envían lo mismo que la web', () async {
    final (api, a) = make(200, {'status': 'success'});
    await api.addToLibrary('track', 5);
    expect(a.last.path, 'users/me/add-to-library');
    expect(a.last.data, {
      'likeables': [
        {'likeable_id': 5, 'likeable_type': 'track'},
      ],
    });
    await api.addToPlaylist(9, [1, 2]);
    expect(a.last.path, 'playlists/9/tracks/add');
    expect(a.last.data, {
      'ids': [1, 2],
    });
  });

  test('cerrar sesión borra las cookies', () async {
    final (api, _) = make(200, {'status': 'success'});
    await api.addToLibrary('track', 1); // crea la cookie XSRF
    await api.logout();
    expect(await api.cookies.loadForRequest(Uri.parse('https://play.spotycai.com/')), isEmpty);
  });

  test('findUser encuentra el usuario en la raíz o en bootstrapData', () {
    expect(
      SpotycaiApi.findUser({
        'user': {'id': 1, 'name': 'A'},
      })?.id,
      1,
    );
    expect(
      SpotycaiApi.findUser({
        'bootstrapData': jsonEncode({
          'user': {'id': 2},
        }),
      })?.id,
      2,
    );
    expect(SpotycaiApi.findUser({'status': 'ok'}), isNull);
  });
}
