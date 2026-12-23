import 'dart:async';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:rewsta/features/auth/data/auth_repository.dart';
import 'package:rewsta/features/feed/data/feed_repository.dart';
import 'package:rewsta/features/feed/models/post.dart';

// Testlerde Supabase'e bağlanmamak için sahte repository'ler.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository(this.currentUser);

  @override
  final User? currentUser;

  @override
  Stream<AuthState> authStateChanges() => const Stream.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

User testUser(String id) => User(
  id: id,
  appMetadata: const {},
  userMetadata: const {},
  aud: 'authenticated',
  createdAt: DateTime(2026).toIso8601String(),
);

Post testPost({
  int id = 1,
  String userId = 'u1',
  String body = 'merhaba',
  int likeCount = 0,
  bool likedByMe = false,
  String? contentTitle,
}) {
  return Post(
    id: id,
    userId: userId,
    body: body,
    createdAt: DateTime.now().subtract(const Duration(minutes: 5)),
    username: 'ayse',
    likeCount: likeCount,
    likedByMe: likedByMe,
    contentTitle: contentTitle,
    tmdbId: contentTitle == null ? null : 603,
    mediaType: contentTitle == null ? null : 'movie',
  );
}

class FakeFeedRepository implements FeedRepository {
  // Doluysa fetchPosts bunun tamamlanmasını bekler (yükleniyor durumu).
  Completer<List<Post>>? pending;
  List<Post> posts = [];
  Object? fetchError;
  Object? likeError;

  final likeCalls = <int>[];
  final unlikeCalls = <int>[];
  final created = <({String body, Uint8List? image, int? contentId})>[];
  final updated = <({int id, String body})>[];

  @override
  Future<List<Post>> fetchPosts({
    required bool onlyFollowing,
    required int offset,
  }) async {
    if (pending != null) return pending!.future;
    if (fetchError != null) throw fetchError!;
    return posts.skip(offset).take(FeedRepository.pageSize).toList();
  }

  @override
  Future<void> likePost(int postId) async {
    likeCalls.add(postId);
    if (likeError != null) throw likeError!;
  }

  @override
  Future<void> unlikePost(int postId) async {
    unlikeCalls.add(postId);
    if (likeError != null) throw likeError!;
  }

  @override
  Future<void> createPost({
    required String body,
    Uint8List? imageBytes,
    int? contentId,
  }) async {
    created.add((body: body, image: imageBytes, contentId: contentId));
  }

  @override
  Future<void> updatePostBody(int postId, String body) async {
    updated.add((id: postId, body: body));
  }

  @override
  Future<void> deletePost(Post post) async {}
}
