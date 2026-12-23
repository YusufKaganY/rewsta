import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:rewsta/features/profile/models/profile.dart';

// Kullanıcı adı başkasında olduğunda fırlatılır. Postgres'in genel "unique
// ihlali" hatasını ekranın anlayacağı Türkçe bir duruma çevirir.
class UsernameTakenException implements Exception {
  const UsernameTakenException();
}

// Profil özelliğinin Supabase'e giden tek yeri (katman kuralı).
// Kimin profili olduğu her yöntemde parametre olarak gelir; "ben kimim"
// sorusunu repository değil provider katmanı cevaplar, böylece testte
// Supabase oturumu gerekmez.
class ProfileRepository {
  ProfileRepository(this._client);

  final SupabaseClient _client;

  Future<Profile> fetchProfile(String userId) async {
    final row = await _client
        .from('profiles')
        .select('id, username, display_name, bio, avatar_url')
        .eq('id', userId)
        .single();
    return Profile.fromMap(row);
  }

  Future<ProfileStats> fetchStats(String userId) async {
    // Parametre adı şemadaki gibi "user_id" olmalı (profile_stats).
    final result = await _client.rpc(
      'profile_stats',
      params: {'user_id': userId},
    );
    // Tablo döndüren fonksiyonlar liste verir; tek satırı alıyoruz.
    final row = result is List ? result.first : result;
    return ProfileStats.fromMap(Map<String, dynamic>.from(row as Map));
  }

  Future<bool> isFollowing({
    required String followerId,
    required String followingId,
  }) async {
    final row = await _client
        .from('follows')
        .select('follower_id')
        .eq('follower_id', followerId)
        .eq('following_id', followingId)
        .maybeSingle();
    return row != null;
  }

  // created_at gönderilmez; sunucu atar.
  Future<void> follow({
    required String followerId,
    required String followingId,
  }) async {
    await _client.from('follows').insert({
      'follower_id': followerId,
      'following_id': followingId,
    });
  }

  Future<void> unfollow({
    required String followerId,
    required String followingId,
  }) async {
    await _client
        .from('follows')
        .delete()
        .eq('follower_id', followerId)
        .eq('following_id', followingId);
  }

  // Son güncellenen puan en üstte. "contents(...)" Supabase'in join
  // yazımıdır: ratings.content_id yabancı anahtarı üzerinden içerik bilgisi
  // aynı istekte gelir.
  Future<List<ProfileRating>> fetchRatings(String userId) async {
    final rows = await _client
        .from('ratings')
        .select('score, contents(tmdb_id, media_type, title, poster_path)')
        .eq('user_id', userId)
        .order('updated_at', ascending: false)
        .limit(100);
    return rows.map(ProfileRating.fromMap).toList();
  }

  Future<List<ProfilePost>> fetchPosts(String userId) async {
    final rows = await _client
        .from('posts')
        .select('id, body, image_url, created_at')
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(100);
    return rows.map(ProfilePost.fromMap).toList();
  }

  // Beni takip edenler: following_id = ben olan satırların follower_id'leri.
  Future<List<FollowUser>> fetchFollowers(String userId) {
    return _fetchFollowUsers(
      filterColumn: 'following_id',
      userId: userId,
      otherColumn: 'follower_id',
    );
  }

  // Benim takip ettiklerim: follower_id = ben olan satırların following_id'leri.
  Future<List<FollowUser>> fetchFollowing(String userId) {
    return _fetchFollowUsers(
      filterColumn: 'follower_id',
      userId: userId,
      otherColumn: 'following_id',
    );
  }

  // follows tablosunun iki sütunu da profiles'a bağlı olduğu için tek
  // istekteki join belirsiz olur; bunun yerine iki basit sorgu atıyoruz:
  // önce id'ler, sonra o id'lerin profilleri.
  Future<List<FollowUser>> _fetchFollowUsers({
    required String filterColumn,
    required String userId,
    required String otherColumn,
  }) async {
    final follows = await _client
        .from('follows')
        .select(otherColumn)
        .eq(filterColumn, userId)
        .order('created_at', ascending: false)
        .limit(200);
    final ids = follows.map((row) => row[otherColumn] as String).toList();
    if (ids.isEmpty) return [];

    final profiles = await _client
        .from('profiles')
        .select('id, username, display_name, avatar_url')
        .inFilter('id', ids);
    final byId = {
      for (final row in profiles) row['id'] as String: FollowUser.fromMap(row),
    };
    // Takip sırasını (en yeni üstte) koruyoruz.
    return [
      for (final id in ids)
        if (byId[id] != null) byId[id]!,
    ];
  }

  // Profil formunun kaydı. Fotoğraf yoksa yalnızca metin alanları güncellenir.
  // newAvatar verilirse yüklenir; removeAvatar true ise dosya silinir ve
  // avatar_url boşaltılır.
  Future<void> saveProfile({
    required String userId,
    required String displayName,
    required String bio,
    required String username,
    Uint8List? newAvatar,
    bool removeAvatar = false,
  }) async {
    final changes = <String, dynamic>{
      'display_name': displayName,
      'bio': bio,
      'username': username,
    };

    final avatarPath = '$userId/avatar.jpg';
    final bucket = _client.storage.from('avatars');

    if (newAvatar != null) {
      // Her kullanıcının tek dosyası var; upsert ile üzerine yazılır.
      await bucket.uploadBinary(
        avatarPath,
        newAvatar,
        fileOptions: const FileOptions(upsert: true, contentType: 'image/jpeg'),
      );
      // Adres hep aynı kaldığı için cihaz eski resmi önbellekten gösterirdi;
      // sonuna zaman damgası eklenince adres değişir ve yeni resim iner.
      final version = DateTime.now().millisecondsSinceEpoch;
      changes['avatar_url'] = '${bucket.getPublicUrl(avatarPath)}?v=$version';
    } else if (removeAvatar) {
      await bucket.remove([avatarPath]);
      changes['avatar_url'] = null;
    }

    try {
      await _client.from('profiles').update(changes).eq('id', userId);
    } on PostgrestException catch (e) {
      // 23505 = unique_violation: username sütunu benzersiz.
      if (e.code == '23505') throw const UsernameTakenException();
      rethrow;
    }
  }
}
