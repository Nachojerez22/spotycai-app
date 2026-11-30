import 'dart:convert';

import 'package:dio/dio.dart';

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

/// Resultado del inicio de sesión: token + usuario.
class Session {
  Session({required this.token, required this.user});

  final String token;
  final User user;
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
/// - Como invitado, la web usa Laravel Sanctum en modo "stateful": se aceptan
///   las peticiones de lectura que llevan como Referer el dominio de la web.
/// - Con sesión iniciada se usa un token personal (`Authorization: Bearer`),
///   que es lo que BeMusic ofrece a las apps móviles (`token_name`). En ese
///   caso NO se envía el Referer, o Sanctum exigiría el token CSRF de la web.
class SpotycaiApi {
  SpotycaiApi({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: '$baseUrl/api/v1/',
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 30),
              headers: {'Accept': 'application/json'},
            ),
          ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final t = token;
          if (t != null) {
            options.headers['Authorization'] = 'Bearer $t';
          } else if (options.method == 'GET') {
            // Solo en lecturas: en un POST el Referer haría que Sanctum
            // exigiera el token CSRF de la web (error 419).
            options.headers['Referer'] = '$baseUrl/';
            options.headers['Origin'] = baseUrl;
          }
          handler.next(options);
        },
      ),
    );
  }

  static const baseUrl = 'https://play.spotycai.com';
  static const tokenName = 'Spotycai Android';
  static final instance = SpotycaiApi();

  final Dio _dio;

  /// Token de la sesión actual (null = invitado).
  String? token;

  /// Se llama cuando el servidor rechaza el token (sesión caducada o revocada).
  void Function()? onUnauthorized;

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, dynamic>? query,
    Object? data,
  }) async {
    try {
      final res = await _dio.request<dynamic>(
        path,
        queryParameters: query,
        data: data,
        options: Options(method: method),
      );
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
      if (status == 401 && token != null && method != 'GET') onUnauthorized?.call();
      throw ApiException(
        msg ??
            switch (status) {
              null => 'No hay conexión. Comprueba tu Internet (${e.type.name}).',
              401 => 'Tienes que iniciar sesión.',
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

  Future<Session> login(String email, String password) async {
    final j = await _post('auth/login', {
      'email': email.trim(),
      'password': password,
      'token_name': tokenName,
    });
    if (j['two_factor'] == true) {
      throw ApiException(
        'Tu cuenta tiene verificación en dos pasos, que la app aún no admite. '
        'Desactívala en la web para entrar desde la app.',
      );
    }
    return _session(j);
  }

  /// Registra la cuenta. Devuelve la sesión si el servidor la abre ya, o null
  /// si antes hay que confirmar el correo.
  Future<Session?> register(String email, String password) async {
    final j = await _post('auth/register', {
      'email': email.trim(),
      'password': password,
      'password_confirmation': password,
      'token_name': tokenName,
    });
    try {
      return _session(j);
    } on ApiException {
      return null;
    }
  }

  /// Busca el token y el usuario en la respuesta. Según la versión de
  /// BeMusic vienen en `user.access_token`, en la raíz o dentro de
  /// `bootstrapData` (un JSON codificado como texto).
  Session _session(Map<String, dynamic> j) {
    String? token;
    Map<String, dynamic>? user;
    void visit(dynamic node, int depth) {
      if (depth > 6) return;
      if (node is String && node.length > 1 && (node.startsWith('{') || node.startsWith('['))) {
        try {
          visit(jsonDecode(node), depth + 1);
        } catch (_) {}
        return;
      }
      if (node is Map) {
        final t = node['access_token'] ?? node['plainTextToken'];
        if (token == null && t is String && t.isNotEmpty) token = t;
        final u = node['user'];
        if (user == null && u is Map<String, dynamic> && u['id'] != null) {
          user = u;
          final ut = u['access_token'];
          if (ut is String && ut.isNotEmpty) token = ut;
        }
        for (final v in node.values) {
          visit(v, depth + 1);
        }
      } else if (node is List) {
        for (final v in node) {
          visit(v, depth + 1);
        }
      }
    }

    visit(j, 0);
    final t = token;
    if (t == null) {
      throw ApiException(
        'El servidor no ha devuelto una sesión válida '
        '(respuesta: ${j.keys.take(6).join(', ')}).',
      );
    }
    return Session(
      token: t,
      user: user != null ? User.fromJson(user!) : User(id: 0, name: 'Usuario'),
    );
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
