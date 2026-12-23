import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:rewsta/features/auth/data/auth_repository.dart';
import 'package:rewsta/features/auth/providers.dart';
import 'package:rewsta/features/profile/data/profile_repository.dart';
import 'package:rewsta/features/profile/models/profile.dart';
import 'package:rewsta/features/profile/providers.dart';

// Profil testlerinin ortak sahteleri. Hiçbiri Supabase'e bağlanmaz.

const myId = 'me-id';
const otherId = 'other-id';

User fakeUser(String id) => User(
  id: id,
  appMetadata: const {},
  userMetadata: const {},
  aud: 'authenticated',
  createdAt: DateTime(2026).toIso8601String(),
);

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

class FakeProfileRepository implements ProfileRepository {
  FakeProfileRepository({this.following = false, this.followError = false});

  bool following;
  // true ise follow/unfollow hata fırlatır (geri alma testi için).
  bool followError;
  // Doluysa follow/unfollow bu tamamlanana kadar bekler; iyimser durumu
  // sunucu cevabından önce görebilmek için.
  Completer<void>? followGate;
  bool usernameTaken = false;
  int saveCalls = 0;
  int followCalls = 0;
  int unfollowCalls = 0;

  @override
  Future<Profile> fetchProfile(String userId) async => Profile(
    id: userId,
    username: userId == myId ? 'ben' : 'baskasi',
    displayName: userId == myId ? 'Ben Ben' : 'Başka Biri',
    bio: 'Merhaba',
  );

  @override
  Future<ProfileStats> fetchStats(String userId) async =>
      const ProfileStats(followers: 10, following: 5, ratings: 3, posts: 2);

  @override
  Future<bool> isFollowing({
    required String followerId,
    required String followingId,
  }) async => following;

  @override
  Future<void> follow({
    required String followerId,
    required String followingId,
  }) async {
    followCalls++;
    await followGate?.future;
    if (followError) throw Exception('ağ hatası');
  }

  @override
  Future<void> unfollow({
    required String followerId,
    required String followingId,
  }) async {
    unfollowCalls++;
    await followGate?.future;
    if (followError) throw Exception('ağ hatası');
  }

  @override
  Future<List<ProfileRating>> fetchRatings(String userId) async => [];

  @override
  Future<List<ProfilePost>> fetchPosts(String userId) async => [];

  @override
  Future<List<FollowUser>> fetchFollowers(String userId) async => [];

  @override
  Future<List<FollowUser>> fetchFollowing(String userId) async => [];

  @override
  Future<void> saveProfile({
    required String userId,
    required String displayName,
    required String bio,
    required String username,
    Uint8List? newAvatar,
    bool removeAvatar = false,
  }) async {
    saveCalls++;
    if (usernameTaken) throw const UsernameTakenException();
  }
}

// Ekranı sahte repository ve sahte oturumla kurar.
Widget wrap(Widget child, FakeProfileRepository repo, {String? loggedInAs}) {
  return ProviderScope(
    overrides: [
      profileRepositoryProvider.overrideWithValue(repo),
      authRepositoryProvider.overrideWithValue(
        FakeAuthRepository(loggedInAs == null ? null : fakeUser(loggedInAs)),
      ),
    ],
    child: MaterialApp(home: child),
  );
}
