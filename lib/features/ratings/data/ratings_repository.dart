import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:rewsta/features/ratings/models/rating_models.dart';

// ratings tablosu, watch_progress tablosu ve content_stats RPC'si için tek yer.
// Giriş yapan kullanıcının id'si çağıran tarafından verilir; böylece sınıf
// oturum durumuna bağlı kalmaz ve testi kolaylaşır.
class RatingsRepository {
  RatingsRepository(this.db);

  final SupabaseClient db;

  Future<MyRating?> fetchMyRating(String userId, int contentId) async {
    final row = await db
        .from('ratings')
        .select('score, review')
        .eq('user_id', userId)
        .eq('content_id', contentId)
        .maybeSingle();
    return row == null ? null : MyRating.fromMap(row);
  }

  // Puan kaydı upsert: yoksa ekler, varsa günceller. created_at ve updated_at
  // GÖNDERİLMEZ; ikisini de sunucu atar. Gönderirsek eski bir puan "yeni"
  // görünür ve trend skorunda tekrar sayılır.
  Future<void> saveRating({
    required String userId,
    required int contentId,
    required int score,
    String? review,
  }) async {
    final text = review?.trim();
    await db.from('ratings').upsert({
      'user_id': userId,
      'content_id': contentId,
      'score': score,
      'review': (text == null || text.isEmpty) ? null : text,
    }, onConflict: 'user_id,content_id');
  }

  Future<void> deleteRating(String userId, int contentId) async {
    await db
        .from('ratings')
        .delete()
        .eq('user_id', userId)
        .eq('content_id', contentId);
  }

  Future<ContentStats> fetchStats(int contentId) async {
    final rows = await db.rpc(
      'content_stats',
      params: {'content_id': contentId},
    );
    final list = (rows as List).cast<Map<String, dynamic>>();
    if (list.isEmpty) return const ContentStats();
    return ContentStats.fromMap(list.first);
  }

  // Yalnızca yorum yazılmış puanlar; en yeniler üstte.
  Future<List<ReviewItem>> fetchReviews(int contentId) async {
    final rows = await db
        .from('ratings')
        .select('user_id, score, review, profiles(username, avatar_url)')
        .eq('content_id', contentId)
        .not('review', 'is', null)
        .neq('review', '')
        .order('updated_at', ascending: false)
        .limit(50);
    return rows.map(ReviewItem.fromMap).toList();
  }

  Future<WatchProgress?> fetchProgress(String userId, int contentId) async {
    final row = await db
        .from('watch_progress')
        .select('season, episode')
        .eq('user_id', userId)
        .eq('content_id', contentId)
        .maybeSingle();
    return row == null ? null : WatchProgress.fromMap(row);
  }

  Future<void> saveProgress({
    required String userId,
    required int contentId,
    required int season,
    required int episode,
  }) async {
    await db.from('watch_progress').upsert({
      'user_id': userId,
      'content_id': contentId,
      'season': season,
      'episode': episode,
    }, onConflict: 'user_id,content_id');
  }
}
