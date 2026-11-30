import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:spotycai/api/models.dart';

Map<String, dynamic> fixture(String name) =>
    jsonDecode(File('test/fixtures/$name.json').readAsStringSync()) as Map<String, dynamic>;

void main() {
  test('álbum con pistas reproducibles', () {
    final a = Album.fromJson(fixture('album')['album'] as Map<String, dynamic>);
    expect(a.name, isNotEmpty);
    expect(a.artists, isNotEmpty);
    expect(a.tracks, hasLength(3));
    final t = a.tracks.first;
    expect(t.playable, isTrue);
    expect(t.album?.id, a.id, reason: 'las pistas heredan el álbum para la carátula');
    expect(t.artwork, isNotNull);
    expect(t.duration.inSeconds, greaterThan(0));
  });

  test('canal de modalidad con subcanales', () {
    final ch = Channel.fromJson(fixture('channel_genre')['channel'] as Map<String, dynamic>);
    expect(ch.contentModel, 'channel');
    expect(ch.restriction, isNotNull);
    final subs = ch.content.items.whereType<ChannelItem>().toList();
    expect(subs, isNotEmpty);
    expect(subs.first.channel.content.items, isNotEmpty);
  });

  test('autor con pistas populares y discos', () {
    final d = ArtistDetail.fromJson(fixture('artist'));
    expect(d.artist.name, isNotEmpty);
    expect(d.topTracks, isNotEmpty);
    expect(d.albums.items, isNotEmpty);
    expect(d.genres, isNotEmpty);
  });

  test('búsqueda', () {
    final r = SearchResults.fromJson(fixture('search'));
    expect(r.isEmpty, isFalse);
    expect(r.tracks.first.album, isNotNull);
  });

  test('elementos desconocidos se ignoran', () {
    final p = parsePage({
      'data': [
        {'model_type': 'playlist', 'id': 1},
        {'model_type': 'genre', 'id': 2, 'name': 'coro'},
      ],
      'next_page': 2,
    }, ContentItem.fromJson);
    expect(p.items, hasLength(1));
    expect((p.items.single as GenreItem).genre.displayName, 'coro');
    expect(p.nextPage, 2);
  });

  test('una pista guardada se recupera igual (cola recordada)', () {
    final a = Album.fromJson(fixture('album')['album'] as Map<String, dynamic>);
    final t = a.tracks.first;
    final back = Track.fromJson(jsonDecode(jsonEncode(t.toJson())) as Map<String, dynamic>);
    expect(back.id, t.id);
    expect(back.src, t.src);
    expect(back.artwork, t.artwork);
    expect(back.album?.name, a.name);
    expect(back.artistNames, t.artistNames);
  });

  test('listas en la búsqueda', () {
    final r = SearchResults.fromJson(fixture('search'));
    expect(r.playlists, isNotEmpty);
    expect(r.playlists.first.ownerName, isNotNull);
  });

  test('respuestas paginadas con y sin envoltorio "pagination"', () {
    final a = parsePage({
      'pagination': {
        'data': [
          {'id': 1, 'name': 'x'},
        ],
        'next_page': 3,
      },
    }, Album.fromJson);
    expect(a.items.single.id, 1);
    expect(a.nextPage, 3);
  });
}
