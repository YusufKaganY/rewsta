import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'package:rewsta/features/content/models/content_models.dart';

// Ekranlara gösterilecek Türkçe hata. İçindeki metin doğrudan kullanıcıya
// verilebilir.
class TmdbException implements Exception {
  const TmdbException(this.message);

  final String message;

  @override
  String toString() => message;
}

// TMDB v3 ile konuşan tek sınıf. http istemcisi dışarıdan verilir ki testte
// gerçek ağa çıkmadan sahte (MockClient) kullanılabilsin.
class TmdbApi {
  TmdbApi({required this.client, required this.apiKey});

  final http.Client client;
  final String apiKey;

  static const _host = 'api.themoviedb.org';

  // Arama: yalnızca film ve dizi. TMDB kişileri de (media_type: person)
  // döndürür; onları atıyoruz.
  Future<List<ContentSummary>> search(String query) async {
    final json = await _get('/3/search/multi', {
      'query': query,
      'include_adult': 'false',
    });
    final results = (json['results'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    return [
      for (final r in results)
        if (r['media_type'] == 'movie' || r['media_type'] == 'tv')
          ContentSummary.fromSearchJson(r),
    ];
  }

  Future<ContentDetail> fetchDetail(String mediaType, int tmdbId) async {
    if (mediaType != 'movie' && mediaType != 'tv') {
      throw const TmdbException('Bu içerik türü desteklenmiyor.');
    }
    final json = await _get('/3/$mediaType/$tmdbId', const {});
    return ContentDetail.fromJson(mediaType, json);
  }

  Future<Map<String, dynamic>> _get(
    String path,
    Map<String, String> params,
  ) async {
    // Anahtar boşken istek atmanın anlamı yok; kullanıcıya nedenini söyleriz.
    if (apiKey.isEmpty) {
      throw const TmdbException(
        'TMDB anahtarı eksik. env.json dosyasına TMDB_API_KEY ekleyin.',
      );
    }
    final uri = Uri.https(_host, path, {
      ...params,
      'api_key': apiKey,
      'language': 'tr-TR',
    });

    final http.Response response;
    try {
      response = await client.get(uri).timeout(const Duration(seconds: 15));
    } on SocketException {
      throw const TmdbException(
        'İnternet bağlantısı yok. Bağlantınızı kontrol edip tekrar deneyin.',
      );
    } on TimeoutException {
      throw const TmdbException(
        'TMDB yanıt vermedi. Biraz sonra tekrar deneyin.',
      );
    } on http.ClientException {
      throw const TmdbException(
        'İnternet bağlantısı yok. Bağlantınızı kontrol edip tekrar deneyin.',
      );
    }

    if (response.statusCode == 401) {
      throw const TmdbException(
        'TMDB anahtarı geçersiz. env.json içindeki TMDB_API_KEY değerini kontrol edin.',
      );
    }
    if (response.statusCode == 404) {
      throw const TmdbException('İçerik bulunamadı.');
    }
    if (response.statusCode != 200) {
      throw TmdbException(
        'TMDB hatası (${response.statusCode}). Biraz sonra tekrar deneyin.',
      );
    }
    // utf8.decode: Türkçe karakterlerin bozulmaması için gövdeyi açıkça
    // UTF-8 çözüyoruz.
    return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  }
}
