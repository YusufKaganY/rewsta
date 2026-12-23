import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:rewsta/features/trending/models/trending_models.dart';

// Trend ve zevk uyumu özelliğinin Supabase'e giden tek yeri. Üçü de
// veritabanı fonksiyonudur (RPC): hesap istemcide değil sunucuda yapılır,
// telefon yalnızca hazır sonucu çizer.
class TrendingRepository {
  TrendingRepository(this._client);

  final SupabaseClient _client;

  // hours: 24 (son gün) ya da 168 (son hafta).
  Future<List<TrendingContent>> trendingContents({required int hours}) async {
    final rows = await _client.rpc(
      'trending_contents',
      params: {'hours': hours, 'max_rows': 20},
    );
    return (rows as List)
        .map((r) => TrendingContent.fromMap(Map<String, dynamic>.from(r)))
        .toList();
  }

  Future<List<ActiveRoom>> activeRooms() async {
    final rows = await _client.rpc('active_rooms', params: {'max_rows': 10});
    return (rows as List)
        .map((r) => ActiveRoom.fromMap(Map<String, dynamic>.from(r)))
        .toList();
  }

  Future<TasteMatch> tasteMatch(String otherUserId) async {
    final result = await _client.rpc(
      'taste_match',
      params: {'other_user': otherUserId},
    );
    // Toplama fonksiyonu her zaman tek satır döner.
    final row = result is List ? result.first : result;
    return TasteMatch.fromMap(Map<String, dynamic>.from(row as Map));
  }
}
