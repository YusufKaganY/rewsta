import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:rewsta/features/feed/models/post.dart';

const _bucket = 'post-images';

// Gönderi, beğeni ve fotoğraf yükleme çağrılarının tek yeri.
// Ekranlar Supabase'e doğrudan dokunmaz (katman kuralı).
class FeedRepository {
  FeedRepository(this._client);

  final SupabaseClient _client;

  static const pageSize = 20;

  // Yazar ve içerik etiketi tek sorguda gelsin diye join'li select.
  // post_likes(count) her gönderinin beğeni sayısını verir.
  //
  // "!posts_user_id_fkey" neden: posts ile profiles arasında iki yol var.
  // Biri posts.user_id (yazar), diğeri post_likes tablosu üzerinden
  // (gönderiyi beğenenler; post_likes'ın birincil anahtarı iki tarafa da
  // bağlı olduğu için PostgREST onu ara tablo sayar). Hangisi kastedildiği
  // söylenmezse PostgREST "birden çok ilişki bulundu" (PGRST201) hatası
  // verir; kısıt adıyla yazar yolunu seçiyoruz.
  static const postSelect =
      '*, author:profiles!posts_user_id_fkey(username, display_name, avatar_url), '
      'content:contents(tmdb_id, media_type, title, poster_path), '
      'post_likes(count)';

  // [offset]'ten başlayarak bir sayfa gönderi. [onlyFollowing] doğruysa
  // yalnızca takip edilenlerin ve kendi gönderilerim gelir.
  Future<List<Post>> fetchPosts({
    required bool onlyFollowing,
    required int offset,
  }) async {
    final me = _client.auth.currentUser!.id;

    var query = _client.from('posts').select(postSelect);

    if (onlyFollowing) {
      final follows = await _client
          .from('follows')
          .select('following_id')
          .eq('follower_id', me);
      final ids = [me, for (final row in follows) row['following_id'] as String];
      query = query.inFilter('user_id', ids);
    }

    // id ikinci sıralama anahtarı: aynı anda atılan iki gönderi sayfa
    // sınırında kaybolmasın ya da tekrar etmesin.
    final rows = await query
        .order('created_at', ascending: false)
        .order('id', ascending: false)
        .range(offset, offset + pageSize - 1);

    // "Ben beğendim mi" bilgisi için bu sayfadaki gönderilerden hangilerini
    // beğendiğime ayrıca bakılır.
    final postIds = [for (final row in rows) row['id'] as int];
    final liked = <int>{};
    if (postIds.isNotEmpty) {
      final mine = await _client
          .from('post_likes')
          .select('post_id')
          .eq('user_id', me)
          .inFilter('post_id', postIds);
      for (final row in mine) {
        liked.add(row['post_id'] as int);
      }
    }

    return [
      for (final row in rows)
        Post.fromMap(row, likedByMe: liked.contains(row['id'] as int)),
    ];
  }

  Future<void> likePost(int postId) async {
    await _client.from('post_likes').insert({
      'post_id': postId,
      'user_id': _client.auth.currentUser!.id,
    });
  }

  Future<void> unlikePost(int postId) async {
    await _client
        .from('post_likes')
        .delete()
        .eq('post_id', postId)
        .eq('user_id', _client.auth.currentUser!.id);
  }

  // Yeni gönderi. created_at gönderilmez, sunucu atar.
  Future<void> createPost({
    required String body,
    Uint8List? imageBytes,
    int? contentId,
  }) async {
    final me = _client.auth.currentUser!.id;

    String? imageUrl;
    String? uploadedPath;
    if (imageBytes != null) {
      // Kovanın kuralı: yalnızca kendi <user_id>/ klasörüne yazılabilir.
      uploadedPath = '$me/${DateTime.now().millisecondsSinceEpoch}.jpg';
      await _client.storage
          .from(_bucket)
          .uploadBinary(
            uploadedPath,
            imageBytes,
            fileOptions: const FileOptions(contentType: 'image/jpeg'),
          );
      imageUrl = _client.storage.from(_bucket).getPublicUrl(uploadedPath);
    }

    try {
      await _client.from('posts').insert({
        'user_id': me,
        'body': body,
        'image_url': ?imageUrl,
        'content_id': ?contentId,
      });
    } catch (_) {
      // Satır yazılamadıysa yüklenen fotoğraf sahipsiz kalmasın.
      if (uploadedPath != null) {
        try {
          await _client.storage.from(_bucket).remove([uploadedPath]);
        } catch (_) {}
      }
      rethrow;
    }
  }

  Future<void> updatePostBody(int postId, String body) async {
    await _client.from('posts').update({'body': body}).eq('id', postId);
  }

  // Önce satır silinir; fotoğraf ancak bundan sonra depodan kaldırılır.
  // Böylece satır silinemezse fotoğraf yerinde kalır, gönderi bozulmaz.
  Future<void> deletePost(Post post) async {
    await _client.from('posts').delete().eq('id', post.id);

    final path = storagePathFromUrl(post.imageUrl);
    if (path != null) {
      try {
        await _client.storage.from(_bucket).remove([path]);
      } catch (_) {
        // Gönderi zaten silindi; dosyanın silinememesi kullanıcıya hata
        // olarak gösterilmez.
      }
    }
  }
}

// Açık adres ".../post-images/<user_id>/<zaman>.jpg" biçimindedir; depodan
// silmek için kovadan sonraki kısım gerekir.
String? storagePathFromUrl(String? url) {
  if (url == null) return null;
  const marker = '/$_bucket/';
  final index = url.indexOf(marker);
  if (index == -1) return null;
  return url.substring(index + marker.length);
}
