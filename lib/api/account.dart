import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'models.dart';

/// Sesión del usuario y sus "me gusta".
///
/// La sesión es la misma cookie que usa la web (se guarda en el dispositivo
/// con "recordarme"), así que sigue abierta al cerrar la app. Aquí solo se
/// recuerda el usuario para mostrarlo sin esperar a la red.
class Account extends ChangeNotifier {
  Account._();

  static final instance = Account._();
  static const _userKey = 'auth_user';

  SpotycaiApi get _api => SpotycaiApi.instance;

  User? _user;
  Set<String> _likes = {};

  User? get user => _user;
  bool get loggedIn => _user != null;

  Future<void> init() async {
    // El servidor rechaza la sesión al guardar algo: se considera cerrada.
    _api.onUnauthorized = _clear;
    try {
      final prefs = await SharedPreferences.getInstance();
      final u = prefs.getString(_userKey);
      if (u == null) return;
      _user = User.fromJson(jsonDecode(u) as Map<String, dynamic>);
      notifyListeners();
      await refresh();
    } catch (_) {
      // Sin conexión: se mantiene la sesión recordada.
    }
  }

  /// Comprueba la sesión y actualiza el usuario y sus "me gusta".
  Future<void> refresh() async {
    if (!loggedIn) return;
    final data = await _api.account();
    if (data.user == null) {
      // La web ya no reconoce la sesión (caducada o cerrada en otro sitio).
      await _clear();
      return;
    }
    _user = data.user;
    await _saveUser();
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
    final u = await _api.login(email, password);
    await _start(u);
  }

  /// true si la cuenta queda abierta; false si hay que confirmar el correo.
  Future<bool> register(String email, String password) async {
    final u = await _api.register(email, password);
    if (u == null) return false;
    await _start(u);
    return true;
  }

  Future<void> _start(User u) async {
    _user = u;
    notifyListeners();
    await _saveUser();
    try {
      await refresh();
    } catch (_) {}
  }

  Future<void> _saveUser() async {
    final u = _user;
    if (u == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _userKey,
        jsonEncode({'id': u.id, 'name': u.name, 'email': u.email, 'image': u.image}),
      );
    } catch (_) {}
  }

  Future<void> logout() async {
    await _api.logout();
    await _clear();
  }

  Future<void> _clear() async {
    _user = null;
    _likes = {};
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_userKey);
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
