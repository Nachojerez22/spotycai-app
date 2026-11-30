import 'package:dio/dio.dart';

import 'models.dart';

/// Cliente de la API pública de Spotycai.
///
/// La web usa Laravel Sanctum en modo "stateful": las peticiones se aceptan
/// como invitado cuando llevan como Referer el dominio de la web.
class SpotycaiApi {
  SpotycaiApi({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: '$baseUrl/api/v1/',
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 30),
              headers: {'Accept': 'application/json', 'Referer': '$baseUrl/', 'Origin': baseUrl},
            ),
          );

  static const baseUrl = 'https://play.spotycai.com';
  static final instance = SpotycaiApi();

  final Dio _dio;

  Future<Map<String, dynamic>> _get(String path, [Map<String, dynamic>? query]) async {
    final res = await _dio.get<Map<String, dynamic>>(path, queryParameters: query);
    return res.data ?? const {};
  }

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

  Future<Page<Album>> artistAlbums(int id, {int page = 1}) async {
    final j = await _get('artists/$id/albums', {'page': '$page'});
    return parsePage(j['pagination'], Album.fromJson);
  }

  Future<SearchResults> search(String query) async =>
      SearchResults.fromJson(await _get('search', {'query': query}));
}
