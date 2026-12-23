import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:rewsta/core/tmdb_image.dart';
import 'package:rewsta/features/content/data/tmdb_api.dart';

// Gerçek TMDB'ye gitmeden, hazır JSON yanıtlarıyla TmdbApi'yi dener.
TmdbApi apiWith(Map<String, dynamic> body, {int status = 200}) {
  final client = MockClient(
    (request) async => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    ),
  );
  return TmdbApi(client: client, apiKey: 'test-key');
}

void main() {
  group('search', () {
    test('kişi sonuçlarını atar, film ve diziyi tutar', () async {
      final api = apiWith({
        'results': [
          {'id': 1, 'media_type': 'person', 'name': 'Bir Oyuncu'},
          {
            'id': 2,
            'media_type': 'movie',
            'title': 'Şahane Film',
            'release_date': '2019-07-04',
            'poster_path': '/a.jpg',
            'genre_ids': [18],
            'original_language': 'tr',
          },
          {
            'id': 3,
            'media_type': 'tv',
            'name': 'Güzel Dizi',
            'first_air_date': '2021-01-10',
            'genre_ids': [35],
            'original_language': 'en',
          },
        ],
      });

      final results = await api.search('a');

      expect(results.map((r) => r.tmdbId), [2, 3]);
      expect(results[0].title, 'Şahane Film');
      expect(results[0].releaseYear, 2019);
      expect(results[0].typeLabel, 'Film');
      expect(results[1].title, 'Güzel Dizi');
      expect(results[1].typeLabel, 'Dizi');
    });

    test(
      'animasyon + japonca olanı anime sayar, yalnızca animasyonu saymaz',
      () async {
        final api = apiWith({
          'results': [
            {
              'id': 10,
              'media_type': 'tv',
              'name': 'Anime Dizi',
              'genre_ids': [16, 10759],
              'original_language': 'ja',
            },
            {
              'id': 11,
              'media_type': 'movie',
              'title': 'Batı Çizgi Filmi',
              'genre_ids': [16],
              'original_language': 'en',
            },
          ],
        });

        final results = await api.search('x');

        expect(results[0].isAnime, isTrue);
        expect(results[0].typeLabel, 'Anime');
        expect(results[1].isAnime, isFalse);
      },
    );

    test('istek tr-TR dili ve anahtarla atılır', () async {
      Uri? seen;
      final client = MockClient((request) async {
        seen = request.url;
        return http.Response('{"results": []}', 200);
      });
      await TmdbApi(client: client, apiKey: 'k').search('inception');

      expect(seen!.queryParameters['language'], 'tr-TR');
      expect(seen!.queryParameters['api_key'], 'k');
      expect(seen!.queryParameters['query'], 'inception');
    });
  });

  group('detay', () {
    test('film: tür, yıl, süre', () async {
      final api = apiWith({
        'id': 27205,
        'title': 'Başlangıç',
        'overview': 'Rüya içinde rüya.',
        'poster_path': '/p.jpg',
        'release_date': '2010-07-15',
        'runtime': 148,
        'genres': [
          {'id': 28, 'name': 'Aksiyon'},
          {'id': 878, 'name': 'Bilim Kurgu'},
        ],
        'original_language': 'en',
      });

      final d = await api.fetchDetail('movie', 27205);

      expect(d.title, 'Başlangıç');
      expect(d.releaseYear, 2010);
      expect(d.runtimeMinutes, 148);
      expect(d.genres, ['Aksiyon', 'Bilim Kurgu']);
      expect(d.seasons, isEmpty);
      expect(d.isAnime, isFalse);
    });

    test('dizi: sezonlar, özel bölümler (sezon 0) listeye girmez', () async {
      final api = apiWith({
        'id': 1396,
        'name': 'Dizi',
        'first_air_date': '2008-01-20',
        'episode_run_time': [47],
        'genres': [
          {'id': 18, 'name': 'Dram'},
        ],
        'original_language': 'en',
        'seasons': [
          {'season_number': 0, 'episode_count': 3},
          {'season_number': 1, 'episode_count': 7},
          {'season_number': 2, 'episode_count': 13},
        ],
      });

      final d = await api.fetchDetail('tv', 1396);

      expect(d.seasons.map((s) => s.number), [1, 2]);
      expect(d.seasons.map((s) => s.episodeCount), [7, 13]);
      expect(d.runtimeMinutes, 47);
    });

    test('anime dizi detayında is_anime true', () async {
      final api = apiWith({
        'id': 1,
        'name': 'Anime',
        'genres': [
          {'id': 16, 'name': 'Animasyon'},
        ],
        'original_language': 'ja',
        'seasons': [],
      });

      expect((await api.fetchDetail('tv', 1)).isAnime, isTrue);
    });
  });

  group('hatalar', () {
    test('401 anahtar hatası verir', () async {
      final api = apiWith({'status_message': 'Invalid API key'}, status: 401);
      expect(
        api.search('a'),
        throwsA(
          isA<TmdbException>().having(
            (e) => e.message,
            'message',
            contains('anahtarı geçersiz'),
          ),
        ),
      );
    });

    test('boş anahtarda istek atmadan "anahtar eksik" der', () async {
      var called = false;
      final client = MockClient((_) async {
        called = true;
        return http.Response('{}', 200);
      });
      final api = TmdbApi(client: client, apiKey: '');

      await expectLater(
        api.search('a'),
        throwsA(
          isA<TmdbException>().having(
            (e) => e.message,
            'message',
            contains('TMDB anahtarı eksik'),
          ),
        ),
      );
      expect(called, isFalse);
    });

    test('ağ yokken internet mesajı verir', () async {
      final client = MockClient((_) async => throw const SocketException('x'));
      final api = TmdbApi(client: client, apiKey: 'k');
      expect(
        api.search('a'),
        throwsA(
          isA<TmdbException>().having(
            (e) => e.message,
            'message',
            contains('İnternet bağlantısı yok'),
          ),
        ),
      );
    });
  });

  group('tmdbPosterUrl', () {
    test('yolu w342 adresine ekler, boşsa null döner', () {
      expect(
        tmdbPosterUrl('/abc.jpg'),
        'https://image.tmdb.org/t/p/w342/abc.jpg',
      );
      expect(tmdbPosterUrl(null), isNull);
      expect(tmdbPosterUrl(''), isNull);
    });
  });
}
