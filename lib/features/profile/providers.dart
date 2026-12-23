import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rewsta/core/supabase.dart';
import 'package:rewsta/features/auth/providers.dart';
import 'package:rewsta/features/profile/data/profile_repository.dart';
import 'package:rewsta/features/profile/models/profile.dart';
import 'package:rewsta/features/trending/providers.dart';

// Hata durumunda Riverpod 3 varsayılan olarak otomatik yeniden dener. Bizde
// "Tekrar dene" düğmesi var; kullanıcı hatayı görsün diye otomatik denemeyi
// kapatıyoruz.
Duration? _noRetry(int retryCount, Object error) => null;

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepository(supabase);
});

// Bir kullanıcının profil ekranı verisi. userId her kullanıcı için ayrı bir
// kopya tutulmasını sağlar (family).
final profileProvider =
    AsyncNotifierProvider.family<ProfileNotifier, ProfileSummary, String>(
      ProfileNotifier.new,
      retry: _noRetry,
    );

class ProfileNotifier extends AsyncNotifier<ProfileSummary> {
  ProfileNotifier(this.userId);

  final String userId;

  // Çift dokunuşta iki istek gitmesin diye.
  bool _busy = false;

  @override
  Future<ProfileSummary> build() async {
    final repo = ref.watch(profileRepositoryProvider);
    // Giriş yapan kullanıcıyı supabase'ten değil currentUserProvider'dan
    // alıyoruz; testte sahte kullanıcı verilebilsin.
    final myId = ref.watch(currentUserProvider)?.id;
    final isMe = myId == userId;

    final results = await Future.wait([
      repo.fetchProfile(userId),
      repo.fetchStats(userId),
      if (!isMe && myId != null)
        repo.isFollowing(followerId: myId, followingId: userId),
    ]);

    return ProfileSummary(
      profile: results[0] as Profile,
      stats: results[1] as ProfileStats,
      isFollowing: results.length > 2 ? results[2] as bool : false,
    );
  }

  // İyimser güncelleme: ekranı hemen değiştirir, sunucu isteği arkadan gider.
  // İstek başarısız olursa eski hal geri konur. Başarılıysa true döner.
  Future<bool> toggleFollow() async {
    final myId = ref.read(currentUserProvider)?.id;
    final before = state.value;
    if (_busy || before == null || myId == null || myId == userId) {
      return false;
    }

    _busy = true;
    final wantFollow = !before.isFollowing;
    state = AsyncData(before.withFollowing(wantFollow));
    try {
      final repo = ref.read(profileRepositoryProvider);
      if (wantFollow) {
        await repo.follow(followerId: myId, followingId: userId);
      } else {
        await repo.unfollow(followerId: myId, followingId: userId);
      }
      // Bu profilin sayacı yukarıda güncellendi. Takip edilen sayım kendi
      // profilimde durur; açılmış listeler de eskidi.
      ref.invalidate(profileProvider(myId));
      ref.invalidate(followingProvider(myId));
      ref.invalidate(followersProvider(userId));
      return true;
    } catch (_) {
      state = AsyncData(before);
      return false;
    } finally {
      _busy = false;
    }
  }
}

final profileRatingsProvider =
    FutureProvider.family<List<ProfileRating>, String>(
      (ref, userId) =>
          ref.watch(profileRepositoryProvider).fetchRatings(userId),
      retry: _noRetry,
    );

final profilePostsProvider = FutureProvider.family<List<ProfilePost>, String>(
  (ref, userId) => ref.watch(profileRepositoryProvider).fetchPosts(userId),
  retry: _noRetry,
);

final followersProvider = FutureProvider.family<List<FollowUser>, String>(
  (ref, userId) => ref.watch(profileRepositoryProvider).fetchFollowers(userId),
  retry: _noRetry,
);

final followingProvider = FutureProvider.family<List<FollowUser>, String>(
  (ref, userId) => ref.watch(profileRepositoryProvider).fetchFollowing(userId),
  retry: _noRetry,
);

// Kendi puanım ya da gönderim değişince puan ve gönderi kodu bunu çağırır:
// sayaçlar, puan ve gönderi listeleri ile zevk uyumu eskimiştir. Parametresiz
// family invalidate edilince açılmış bütün profiller kapsanır; ekranda
// olmayanlar ancak yeniden açılınca sunucudan okunur.
void refreshProfiles(ProviderContainer container) {
  container.invalidate(profileProvider);
  container.invalidate(profileRatingsProvider);
  container.invalidate(profilePostsProvider);
  container.invalidate(tasteMatchProvider);
}
