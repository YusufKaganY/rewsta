import 'package:flutter_test/flutter_test.dart';

import 'package:rewsta/features/feed/data/feed_repository.dart';
import 'package:rewsta/features/feed/models/post.dart';

void main() {
  group('Post.fromMap', () {
    test('etiketli ve fotoğraflı gönderiyi çözer', () {
      final post = Post.fromMap({
        'id': 7,
        'user_id': 'u1',
        'body': 'Harika film',
        'image_url': 'https://x.test/post-images/u1/1.jpg',
        'content_id': 12,
        'created_at': '2026-11-01T10:00:00+00:00',
        'author': {
          'username': 'ayse',
          'display_name': 'Ayşe',
          'avatar_url': 'https://x.test/a.jpg',
        },
        'content': {
          'tmdb_id': 603,
          'media_type': 'movie',
          'title': 'The Matrix',
          'poster_path': '/m.jpg',
        },
        'post_likes': [
          {'count': 3},
        ],
      }, likedByMe: true);

      expect(post.id, 7);
      expect(post.username, 'ayse');
      expect(post.displayName, 'Ayşe');
      expect(post.avatarUrl, 'https://x.test/a.jpg');
      expect(post.imageUrl, isNotNull);
      expect(post.hasContentTag, isTrue);
      expect(post.contentTitle, 'The Matrix');
      expect(post.tmdbId, 603);
      expect(post.mediaType, 'movie');
      expect(post.contentPosterPath, '/m.jpg');
      expect(post.likeCount, 3);
      expect(post.likedByMe, isTrue);
    });

    test('etiketsiz ve fotoğrafsız gönderiyi çözer', () {
      final post = Post.fromMap({
        'id': 8,
        'user_id': 'u2',
        'body': 'Sade gönderi',
        'image_url': null,
        'content_id': null,
        'created_at': '2026-11-01T10:00:00+00:00',
        'author': {'username': 'can', 'display_name': 'Can', 'avatar_url': null},
        'content': null,
        'post_likes': [
          {'count': 0},
        ],
      });

      expect(post.imageUrl, isNull);
      expect(post.hasContentTag, isFalse);
      expect(post.contentId, isNull);
      expect(post.likeCount, 0);
      expect(post.likedByMe, isFalse);
    });
  });

  // posts ile profiles arasında iki ilişki var (user_id ve post_likes ara
  // tablosu); kısıt adı yazılmazsa sunucu sorguyu reddeder.
  test('yazar join\'i kısıt adıyla belirsizlikten kurtarılır', () {
    expect(
      FeedRepository.postSelect,
      contains('author:profiles!posts_user_id_fkey('),
    );
  });

  test('açık adresten depo yolu çıkarılır', () {
    expect(
      storagePathFromUrl(
        'https://abc.supabase.co/storage/v1/object/public/post-images/u1/123.jpg',
      ),
      'u1/123.jpg',
    );
    expect(storagePathFromUrl(null), isNull);
    expect(storagePathFromUrl('https://baska.test/x.jpg'), isNull);
  });
}
