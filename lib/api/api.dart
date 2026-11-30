import 'dart:convert';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:path_provider/path_provider.dart';

import 'models.dart';

/// Error legible para mostrar al usuario.
class ApiException implements Exception {
  ApiException(this.message, {this.status});

  final String message;
  final int? status;

  bool get unauthorized => status == 401;

  @override
  String toString() => message;
}

/// Datos de la cuenta que devuelve `bootstrap-data`.
class AccountData {
  AccountData({this.user, this.likes = const {}});

  final User? user;

  /// Claves `tipo:id` de lo que el usuario ha marcado con "me gusta".
  final Set<String> likes;
}

/// Cliente de la API de Spotycai (BeMusic).
///
/// Funciona exactamente igual que la web (Laravel Sanctum en modo "stateful"):
/// - Todas las peticiones llevan como Referer el dominio de la web y las
///   cookies de la sesión, que se guardan en el dispositivo.
/// - Las que modifican algo (POST/DELETE) llevan además el token CSRF que la
///   web deja en la cookie `XSRF-TOKEN`.
/// - Se inicia sesión con el mismo formulario que la web (`/auth/login`).
///
/// No se usan tokens `Authorization: Bearer`: el servidor los rechazaba
/// (probablemente Apache/Plesk elimina esa cabecera) y todo daba 401.
class SpotycaiApi {
  SpotycaiApi({Dio? dio, CookieJar? cookies})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: '$baseUrl/api/v1/',
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 30),
            ),
          ),
      cookies = cookies ?? CookieJar() {
    _dio.options.headers.addAll({'Accept': 'application/json', 'X-Requested-With': 'XMLHttpRequest'});
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          options.headers['Referer'] = '$baseUrl/';
          options.headers['Origin'] = baseUrl;
          if (options.method != 'GET' && options.extra['skipCsrf'] != true) {
            final xsrf = await _xsrfToken() ?? await _refreshCsrf();
            if (xsrf != null) options.headers['X-XSRF-TOKEN'] = xsrf;
          }
          handler.next(options);
        },
      ),
    );
    _dio.interceptors.add(CookieManager(this.cookies));
  }

  static const baseUrl = 'https://play.spotycai.com';

  /// Instancia global. `main` la sustituye por una con cookies persistentes.
  static SpotycaiApi instance = SpotycaiApi();

  /// Crea la instancia global guardando las cookies en el dispositivo, para
  /// que la sesión siga abierta al cerrar la app.
  static Future<void> initPersistent() async {
    final dir = await getApplicationSupportDirectory();
    instance = SpotycaiApi(cookies: PersistCookieJar(storage: FileStorage('${dir.path}/cookies/')));
  }

  final Dio _dio;
  final CookieJar cookies;

  /// Se llama cuando el servidor rechaza la sesión al intentar guardar algo.
  void Function()? onUnauthorized;

  Future<String?> _xsrfToken() async {
    final list = await cookies.loadForRequest(Uri.parse('$baseUrl/'));
    for (final c in list) {
      if (c.name == 'XSRF-TOKEN') return Uri.decodeComponent(c.value);
    }
    return null;
  }

  /// Pide a la web una cookie CSRF nueva.
  Future<String?> _refreshCsrf() async {
    try {
      await _dio.get<dynamic>(
        '$baseUrl/sanctum/csrf-cookie',
        options: Options(extra: {'skipCsrf': true}, responseType: ResponseType.plain),
      );
    } catch (_) {}
    return _xsrfToken();
  }

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, dynamic>? query,
    Object? data,
  }) async {
    try {
      Response<dynamic> res;
      try {
        res = await _dio.request<dynamic>(
          path,
          queryParameters: query,
          data: data,
          options: Options(method: method),
        );
      } on DioException catch (e) {
        // 419 = token CSRF caducado: se renueva y se repite una vez.
        if (e.response?.statusCode != 419) rethrow;
        await _refreshCsrf();
        res = await _dio.request<dynamic>(
          path,
          queryParameters: query,
          data: data,
          options: Options(method: method),
        );
      }
      final body = res.data;
      if (body is Map<String, dynamic>) return body;
      // Rutas inexistentes devuelven la web (HTML) con 200.
      if (body is String && body.trimLeft().startsWith('<')) {
        throw ApiException('Respuesta inesperada del servidor.');
      }
      return const {};
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      final body = e.response?.data;
      String? msg;
      if (body is Map) {
        final errors = body['errors'];
        if (errors is Map && errors.isNotEmpty) {
          final first = errors.values.first;
          msg = first is List && first.isNotEmpty ? '${first.first}' : '$first';
        }
        msg ??= body['message'] is String && (body['message'] as String).isNotEmpty
            ? body['message'] as String
            : null;
      }
      if (status == 401 && method != 'GET') onUnauthorized?.call();
      throw ApiException(
        msg ??
            switch (status) {
              null => 'No hay conexión. Comprueba tu Internet (${e.type.name}).',
              401 => 'Tienes que iniciar sesión.',
              419 => 'La sesión ha caducado. Vuelve a intentarlo.',
              403 => 'No tienes permiso para hacer esto.',
              404 => 'No se ha encontrado.',
              _ => 'Error del servidor ($status).',
            },
        status: status,
      );
    }
  }

  Future<Map<String, dynamic>> _get(String path, [Map<String, dynamic>? query]) =>
      _send('GET', path, query: query);

  Future<Map<String, dynamic>> _post(String path, [Object? data]) => _send('POST', path, data: data);

  // ---------------------------------------------------------------- Catálogo

  Future<Channel> channel(String slug, {String? restriction, int page = 1}) async {
    final j = await _get('channel/$slug', {
      'returnContentOnly': 'true',
      'page': '$page',
      'restriction': ?restriction,
    });
    return Channel.fromJson(j['channel'] as Map<String, dynamic>);
  }

  Future<Album> album(int id) async {
    final j = await _get('albums/$id');
    return Album.fromJson(j['album'] as Map<String, dynamic>);
  }

  Future<ArtistDetail> artist(int id) async => ArtistDetail.fromJson(await _get('artists/$id'));

  Future<Paged<Album>> artistAlbums(int id, {int page = 1}) async {
    final j = await _get('artists/$id/albums', {'page': '$page'});
    return parsePage(j['pagination'], Album.fromJson);
  }

  Future<SearchResults> search(String query) async =>
      SearchResults.fromJson(await _get('search', {'query': query}));

  Future<Playlist> playlist(int id) async {
    final j = await _get('playlists/$id');
    return Playlist.fromJson(j['playlist'] as Map<String, dynamic>);
  }

  Future<Paged<Track>> playlistTracks(int id, {int page = 1}) async =>
      parsePage(await _get('playlists/$id/tracks', {'page': '$page', 'perPage': '50'}), Track.fromJson);

  // ------------------------------------------------------------------ Cuenta

  /// Inicia sesión con el formulario de la web. Devuelve el usuario.
  Future<User> login(String email, String password) async {
    final j = await _post('$baseUrl/auth/login', {
      'email': email.trim(),
      'password': password,
      'remember': true,
    });
    if (j['two_factor'] == true) {
      throw ApiException(
        'Tu cuenta tiene verificación en dos pasos, que la app aún no admite. '
        'Desactívala en la web para entrar desde la app.',
      );
    }
    return findUser(j) ?? (await account()).user ?? (throw ApiException('No se ha podido iniciar sesión.'));
  }

  /// Registra la cuenta. Devuelve el usuario si queda la sesión abierta, o
  /// null si antes hay que confirmar el correo.
  Future<User?> register(String email, String password) async {
    final j = await _post('$baseUrl/auth/register', {
      'email': email.trim(),
      'password': password,
      'password_confirmation': password,
    });
    final user = findUser(j);
    if (user == null || j['status'] == 'needs_email_verification') return null;
    return user;
  }

  Future<void> logout() async {
    try {
      await _post('$baseUrl/auth/logout');
    } catch (_) {}
    await cookies.deleteAll();
  }

  /// Busca el usuario en una respuesta de la web. Puede venir en `user` o
  /// dentro de `bootstrapData` (un JSON codificado como texto).
  static User? findUser(Map<String, dynamic> j) {
    Map<String, dynamic>? user;
    void visit(dynamic node, int depth) {
      if (user != null || depth > 6) return;
      if (node is String && node.length > 1 && node.startsWith('{')) {
        try {
          visit(jsonDecode(node), depth + 1);
        } catch (_) {}
        return;
      }
      if (node is Map) {
        final u = node['user'];
        if (u is Map<String, dynamic> && u['id'] != null) {
          user = u;
          return;
        }
        for (final v in node.values) {
          visit(v, depth + 1);
        }
      }
    }

    visit(j, 0);
    return user == null ? null : User.fromJson(user!);
  }

  /// Usuario actual y sus "me gusta" (los mismos datos con los que arranca la web).
  Future<AccountData> account() async {
    final j = await _get('bootstrap-data');
    var data = j['data'];
    if (data is String) data = jsonDecode(data);
    if (data is! Map<String, dynamic>) return AccountData();
    final user = data['user'];
    final likes = <String>{};
    final l = data['likes'];
    if (l is Map) {
      l.forEach((type, ids) {
        if (ids is Map) {
          for (final id in ids.keys) {
            likes.add('$type:$id');
          }
        } else if (ids is List) {
          for (final id in ids) {
            likes.add('$type:$id');
          }
        }
      });
    }
    return AccountData(user: user is Map<String, dynamic> ? User.fromJson(user) : null, likes: likes);
  }

  // -------------------------------------------------------------- Biblioteca

  Future<void> addToLibrary(String type, int id) => _post('users/me/add-to-library', {
    'likeables': [
      {'likeable_id': id, 'likeable_type': type},
    ],
  });

  Future<void> removeFromLibrary(String type, int id) => _post('users/me/remove-from-library', {
    'likeables': [
      {'likeable_id': id, 'likeable_type': type},
    ],
  });

  Future<Paged<Track>> likedTracks({int page = 1}) async =>
      parsePage(await _get('users/me/liked-tracks', {'page': '$page', 'perPage': '50'}), Track.fromJson);

  Future<Paged<Album>> likedAlbums({int page = 1}) async =>
      parsePage(await _get('users/me/liked-albums', {'page': '$page', 'perPage': '50'}), Album.fromJson);

  Future<Paged<ArtistRef>> likedArtists({int page = 1}) async =>
      parsePage(await _get('users/me/liked-artists', {'page': '$page', 'perPage': '50'}), ArtistRef.fromJson);

  Future<Paged<Playlist>> myPlaylists({int page = 1}) async => parsePage(
    await _get('users/me/playlists', {
      'page': '$page',
      'perPage': '50',
      'orderBy': 'updated_at',
      'orderDir': 'desc',
    }),
    Playlist.fromJson,
  );

  Future<Playlist> createPlaylist(String name, {bool isPublic = false}) async {
    final j = await _post('playlists', {'name': name, 'public': isPublic});
    return Playlist.fromJson(j['playlist'] as Map<String, dynamic>);
  }

  Future<void> deletePlaylist(int id) => _send('DELETE', 'playlists/$id');

  Future<void> addToPlaylist(int playlistId, List<int> trackIds) =>
      _post('playlists/$playlistId/tracks/add', {'ids': trackIds});

  Future<void> removeFromPlaylist(int playlistId, List<int> trackIds) =>
      _post('playlists/$playlistId/tracks/remove', {'ids': trackIds});
}
