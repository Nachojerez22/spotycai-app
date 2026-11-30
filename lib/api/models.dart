/// Modelos de datos de la API de Spotycai (BeMusic v3).
library;

String? _str(dynamic v) => v is String && v.isNotEmpty ? v : null;
int _int(dynamic v) => v is int ? v : int.tryParse('$v') ?? 0;

List<T> _list<T>(dynamic v, T Function(Map<String, dynamic>) f) =>
    v is List ? v.whereType<Map<String, dynamic>>().map(f).toList() : <T>[];

class ArtistRef {
  ArtistRef({required this.id, required this.name, this.image});

  factory ArtistRef.fromJson(Map<String, dynamic> j) => ArtistRef(
    id: _int(j['id']),
    name: j['name'] as String? ?? '',
    image: _str(j['image_small']) ?? _str(j['image']),
  );

  final int id;
  final String name;
  final String? image;
}

class Genre {
  Genre({required this.id, required this.name, required this.displayName, this.image});

  factory Genre.fromJson(Map<String, dynamic> j) => Genre(
    id: _int(j['id']),
    name: j['name'] as String? ?? '',
    displayName: _str(j['display_name']) ?? j['name'] as String? ?? '',
    image: _str(j['image']),
  );

  final int id;
  final String name;
  final String displayName;
  final String? image;
}

class Track {
  Track({
    required this.id,
    required this.name,
    required this.durationMs,
    required this.artists,
    this.src,
    this.image,
    this.album,
    this.number,
  });

  factory Track.fromJson(Map<String, dynamic> j, {Album? album}) {
    final albumJson = j['album'];
    return Track(
      id: _int(j['id']),
      name: j['name'] as String? ?? '',
      durationMs: _int(j['duration']),
      artists: _list(j['artists'], ArtistRef.fromJson),
      src: _str(j['src']),
      image: _str(j['image']),
      album: albumJson is Map<String, dynamic> ? Album.fromJson(albumJson) : album,
      number: j['number'] is int ? j['number'] as int : null,
    );
  }

  final int id;
  final String name;
  final int durationMs;
  final List<ArtistRef> artists;
  final String? src;
  final String? image;
  final Album? album;
  final int? number;

  String get artistNames => artists.map((a) => a.name).join(', ');
  String? get artwork => image ?? album?.image;
  Duration get duration => Duration(milliseconds: durationMs);
  bool get playable => src != null;
}

class Album {
  Album({
    required this.id,
    required this.name,
    required this.artists,
    this.image,
    this.releaseDate,
    this.tracks = const [],
  });

  factory Album.fromJson(Map<String, dynamic> j) {
    final album = Album(
      id: _int(j['id']),
      name: j['name'] as String? ?? '',
      artists: _list(j['artists'], ArtistRef.fromJson),
      image: _str(j['image']),
      releaseDate: DateTime.tryParse('${j['release_date']}'),
    );
    if (j['tracks'] is List) {
      return album.withTracks(_list(j['tracks'], (t) => Track.fromJson(t, album: album)));
    }
    return album;
  }

  final int id;
  final String name;
  final List<ArtistRef> artists;
  final String? image;
  final DateTime? releaseDate;
  final List<Track> tracks;

  String get artistNames => artists.map((a) => a.name).join(', ');

  Album withTracks(List<Track> t) =>
      Album(id: id, name: name, artists: artists, image: image, releaseDate: releaseDate, tracks: t);
}

class Page<T> {
  Page({required this.items, this.nextPage});

  final List<T> items;
  final int? nextPage;
}

Page<T> parsePage<T>(dynamic json, T? Function(Map<String, dynamic>) f) {
  if (json is! Map<String, dynamic>) return Page(items: []);
  final data = json['data'];
  final items = data is List ? data.whereType<Map<String, dynamic>>().map(f).whereType<T>().toList() : <T>[];
  final next = json['next_page'];
  return Page(items: items, nextPage: next is int ? next : null);
}

/// Elemento genérico del contenido de un canal.
sealed class ContentItem {
  static ContentItem? fromJson(Map<String, dynamic> j) => switch (j['model_type']) {
    'album' => AlbumItem(Album.fromJson(j)),
    'artist' => ArtistItem(ArtistRef.fromJson(j)),
    'track' => TrackItem(Track.fromJson(j)),
    'genre' => GenreItem(Genre.fromJson(j)),
    'channel' => ChannelItem(Channel.fromJson(j)),
    _ => null,
  };
}

class AlbumItem extends ContentItem {
  AlbumItem(this.album);
  final Album album;
}

class ArtistItem extends ContentItem {
  ArtistItem(this.artist);
  final ArtistRef artist;
}

class TrackItem extends ContentItem {
  TrackItem(this.track);
  final Track track;
}

class GenreItem extends ContentItem {
  GenreItem(this.genre);
  final Genre genre;
}

class ChannelItem extends ContentItem {
  ChannelItem(this.channel);
  final Channel channel;
}

class Channel {
  Channel({
    required this.id,
    required this.slug,
    required this.name,
    required this.contentModel,
    required this.layout,
    required this.content,
    this.restriction,
  });

  factory Channel.fromJson(Map<String, dynamic> j) {
    final config = j['config'] is Map<String, dynamic> ? j['config'] as Map<String, dynamic> : const {};
    final restriction = j['restriction'];
    return Channel(
      id: _int(j['id']),
      slug: j['slug'] as String? ?? '${j['id']}',
      name: j['name'] as String? ?? '',
      contentModel: config['contentModel'] as String? ?? 'album',
      layout: _str(config['layout']) ?? 'grid',
      content: parsePage(j['content'], ContentItem.fromJson),
      restriction: restriction is Map<String, dynamic> ? _str(restriction['name']) : null,
    );
  }

  final int id;
  final String slug;
  final String name;
  final String contentModel;
  final String layout;
  final Page<ContentItem> content;
  final String? restriction;
}

class ArtistDetail {
  ArtistDetail({
    required this.artist,
    required this.genres,
    required this.topTracks,
    required this.albums,
    required this.similar,
    this.description,
  });

  factory ArtistDetail.fromJson(Map<String, dynamic> j) {
    final a = j['artist'] as Map<String, dynamic>;
    final profile = a['profile'];
    return ArtistDetail(
      artist: ArtistRef.fromJson(a),
      genres: _list(a['genres'], Genre.fromJson),
      similar: _list(a['similar'], ArtistRef.fromJson),
      topTracks: _list(j['top_tracks'], Track.fromJson),
      albums: parsePage(j['albums'], Album.fromJson),
      description: profile is Map<String, dynamic> ? _str(profile['description']) : null,
    );
  }

  final ArtistRef artist;
  final List<Genre> genres;
  final List<Track> topTracks;
  final Page<Album> albums;
  final List<ArtistRef> similar;
  final String? description;
}

class SearchResults {
  SearchResults({required this.tracks, required this.albums, required this.artists});

  factory SearchResults.fromJson(Map<String, dynamic> j) {
    final r = j['results'] as Map<String, dynamic>? ?? const {};
    return SearchResults(
      tracks: parsePage(r['tracks'], Track.fromJson).items,
      albums: parsePage(r['albums'], Album.fromJson).items,
      artists: parsePage(r['artists'], ArtistRef.fromJson).items,
    );
  }

  final List<Track> tracks;
  final List<Album> albums;
  final List<ArtistRef> artists;

  bool get isEmpty => tracks.isEmpty && albums.isEmpty && artists.isEmpty;
}
