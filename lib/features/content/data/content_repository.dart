import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:rewsta/features/content/data/tmdb_api.dart';
import 'package:rewsta/features/content/models/content_models.dart';

// İçerikle ilgili dış çağrıların tek yeri: TMDB (arama, detay) ve Supabase
// (contents tablosu). Ekranlar bu sınıf üzerinden konuşur.
class ContentRepository {
  ContentRepository({required this.tmdb, required this.db});

  final TmdbApi tmdb;
  final SupabaseClient db;

  Future<List<ContentSummary>> search(String query) => tmdb.search(query);

  Future<ContentDetail> fetchDetail(String mediaType, int tmdbId) =>
      tmdb.fetchDetail(mediaType, tmdbId);

  // İçerik daha önce contents'e yazılmışsa id'sini verir, yoksa null.
  // Yazılmamış içerikte puan/yorum/oda da yoktur.
  Future<int?> findContentId(String mediaType, int tmdbId) async {
    final row = await db
        .from('contents')
        .select('id')
        .eq('media_type', mediaType)
        .eq('tmdb_id', tmdbId)
        .maybeSingle();
    return row == null ? null : row['id'] as int;
  }

  // contents tablosuna doğrudan yazılmaz; RPC hem yarış durumunu (iki kişi
  // aynı anda ilk kez puanlarsa) hem yetkiyi sunucuda çözer.
  Future<int> upsertContent(ContentDetail detail) async {
    final id = await db.rpc(
      'upsert_content',
      params: {
        'tmdb_id': detail.tmdbId,
        'media_type': detail.mediaType,
        'is_anime': detail.isAnime,
        'title': detail.title,
        'poster_path': detail.posterPath,
        'release_year': detail.releaseYear,
      },
    );
    return (id as num).toInt();
  }
}
