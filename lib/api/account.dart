import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'api.dart';
import 'models.dart';

/// Sesión del usuario y sus "me gusta". El token se guarda cifrado en el
/// dispositivo, así que la sesión se mantiene al cerrar la app.
class Account extends ChangeNotifier {
  Account._();

  static final instance = Account._();
  static const _tokenKey = 'auth_token';
  static const _userKey = 'auth_user';

  final _storage = const FlutterSecureStorage();
  final _api = SpotycaiApi.instance;

  User? _user;
  Set<String> _likes = {};

  User? get user => _user;
  bool get loggedIn => _api.token != null;

  Future<void> init() async {
    // El servidor rechaza el token (caducado o revocado): se cierra la sesión.
    _api.onUnauthorized = () => logout();
    try {
      final t = await _storage.read(key: _tokenKey);
      if (t == null) return;
      _api.token = t;
      final u = await _storage.read(key: _userKey);
      if (u != null) _user = User.fromJson(jsonDecode(u) as Map<String, dynamic>);
      notifyListeners();
      await refresh();
    } catch (_) {
      // Sin conexión: se mantiene la sesión guardada.
    }
  }

  /// Actualiza el usuario y sus "me gusta" desde el servidor.
  Future<void> refresh() async {
    if (!loggedIn) return;
    final data = await _api.account();
    if (data.user != null) {
      _user = data.user;
      await _saveUser();
    }
    _likes = data.likes;
    notifyListeners();
    if (_likes.isEmpty) await _loadLikesFromLibrary();
  }

  /// Si el arranque de la web no trae los "me gusta", se leen de la biblioteca.
  Future<void> _loadLikesFromLibrary() async {
    final likes = <String>{};
    Future<void> collect<T>(String type, Future<Paged<T>> Function(int) load, int Function(T) id) async {
      int? page = 1;
      while (page != null && page <= 10) {
        final p = await load(page);
        likes.addAll(p.items.map((e) => '$type:${id(e)}'));
        page = p.nextPage;
      }
    }

    try {
      await Future.wait([
        collect<Track>('track', (p) => _api.likedTracks(page: p), (t) => t.id),
        collect<Album>('album', (p) => _api.likedAlbums(page: p), (a) => a.id),
        collect<ArtistRef>('artist', (p) => _api.likedArtists(page: p), (a) => a.id),
      ]);
    } catch (_) {
      // Se queda con lo que se haya podido leer.
    }
    if (!loggedIn) return;
    _likes = {..._likes, ...likes};
    notifyListeners();
  }

  Future<void> login(String email, String password) async {
    final s = await _api.login(email, password);
    await _start(s);
  }

  /// true si la cuenta queda abierta; false si hay que confirmar el correo.
  Future<bool> register(String email, String password) async {
    final s = await _api.register(email, password);
    if (s == null) return false;
    await _start(s);
    return true;
  }

  Future<void> _start(Session s) async {
    _api.token = s.token;
    _user = s.user;
    notifyListeners();
    // Si el almacenamiento cifrado falla, la sesión sigue abierta en esta
    // ejecución aunque no se recuerde al cerrar la app.
    try {
      await _storage.write(key: _tokenKey, value: s.token);
      await _saveUser();
    } catch (_) {}
    try {
      await refresh();
    } catch (_) {}
  }

  Future<void> _saveUser() async {
    final u = _user;
    if (u == null) return;
    try {
      await _storage.write(
        key: _userKey,
        value: jsonEncode({'id': u.id, 'name': u.name, 'email': u.email, 'image': u.image}),
      );
    } catch (_) {}
  }

  Future<void> logout() async {
    _api.token = null;
    _user = null;
    _likes = {};
    notifyListeners();
    try {
      await _storage.delete(key: _tokenKey);
      await _storage.delete(key: _userKey);
    } catch (_) {}
  }

  bool isLiked(String type, int id) => _likes.contains('$type:$id');

  /// Cambia el "me gusta" al momento y lo deshace si el servidor falla.
  Future<void> toggleLike(String type, int id) async {
    final key = '$type:$id';
    final liked = _likes.contains(key);
    liked ? _likes.remove(key) : _likes.add(key);
    notifyListeners();
    try {
      liked ? await _api.removeFromLibrary(type, id) : await _api.addToLibrary(type, id);
    } catch (_) {
      liked ? _likes.add(key) : _likes.remove(key);
      notifyListeners();
      rethrow;
    }
  }
}
