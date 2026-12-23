import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rewsta/core/supabase.dart';
import 'package:rewsta/features/auth/providers.dart';
import 'package:rewsta/features/feed/data/feed_repository.dart';
import 'package:rewsta/features/feed/models/post.dart';

// Testte sahte repository ile değiştirilebilsin diye provider olarak durur.
final feedRepositoryProvider = Provider<FeedRepository>((ref) {
  return FeedRepository(supabase);
});

// Bir akış sekmesinin ekranda görünen durumu.
class FeedState {
  const FeedState({
    this.posts = const [],
    this.loading = true,
    this.loadingMore = false,
    this.hasMore = true,
    this.error,
  });

  final List<Post> posts;
  final bool loading; // ilk yükleme (liste boşken tam ekran gösterge)
  final bool loadingMore; // liste sonunda sonraki sayfa
  final bool hasMore;
  final Object? error;

  FeedState copyWith({
    List<Post>? posts,
    bool? loading,
    bool? loadingMore,
    bool? hasMore,
    Object? error,
    bool clearError = false,
  }) {
    return FeedState(
      posts: posts ?? this.posts,
      loading: loading ?? this.loading,
      loadingMore: loadingMore ?? this.loadingMore,
      hasMore: hasMore ?? this.hasMore,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

// İki sekme aynı sınıfı kullanır; tek fark "yalnızca takip edilenler"
// bayrağıdır. Bu yüzden iki ayrı provider var, kod tek.
class FeedNotifier extends Notifier<FeedState> {
  FeedNotifier({required this.onlyFollowing});

  final bool onlyFollowing;

  // Beğeni isteği sürerken aynı gönderiye art arda basılırsa iki istek
  // birbirini bozmasın diye uçuştaki gönderilerin id'si tutulur.
  final _likesInFlight = <int>{};

  FeedRepository get _repo => ref.read(feedRepositoryProvider);

  @override
  FeedState build() {
    // Hesap değişince akış baştan kurulur; önceki kullanıcının gönderileri
    // ekranda kalmaz. Yalnızca id izlenir: oturum anahtarı yenilenince
    // kullanıcı aynı kaldığı için liste boşuna yeniden yüklenmez.
    final userId = ref.watch(currentUserProvider.select((u) => u?.id));
    // build içinde state değiştirilemez; yükleme bir sonraki turda başlar.
    if (userId != null) Future.microtask(refresh);
    return const FeedState();
  }

  // Baştan yükler (ilk açılış, aşağı çekme, "tekrar dene").
  Future<void> refresh() async {
    // Provider yeniden kurulunca bu ref geçersiz olur. Beklerken hesap
    // değiştiyse geç gelen cevap yeni kullanıcının listesine yazılmaz.
    final startedRef = ref;
    // Listeyi hemen boşaltmıyoruz: aşağı çekince eski gönderiler
    // yenisi gelene kadar ekranda kalır.
    state = state.copyWith(clearError: true, loading: state.posts.isEmpty);
    try {
      final posts = await _repo.fetchPosts(
        onlyFollowing: onlyFollowing,
        offset: 0,
      );
      if (!startedRef.mounted) return;
      state = FeedState(
        posts: posts,
        loading: false,
        hasMore: posts.length >= FeedRepository.pageSize,
      );
    } catch (e) {
      if (!startedRef.mounted) return;
      state = state.copyWith(loading: false, error: e);
    }
  }

  // Liste sonuna gelince çağrılır.
  Future<void> loadMore() async {
    if (state.loading || state.loadingMore || !state.hasMore) return;
    if (state.error != null) return;
    final startedRef = ref;
    state = state.copyWith(loadingMore: true);
    try {
      final more = await _repo.fetchPosts(
        onlyFollowing: onlyFollowing,
        offset: state.posts.length,
      );
      if (!startedRef.mounted) return;
      // Sayfalar arasında yeni gönderi gelmişse aynı gönderi iki kez
      // görünmesin diye zaten listede olanlar atlanır.
      final known = state.posts.map((p) => p.id).toSet();
      state = state.copyWith(
        posts: [...state.posts, ...more.where((p) => !known.contains(p.id))],
        loadingMore: false,
        hasMore: more.length >= FeedRepository.pageSize,
      );
    } catch (e) {
      if (!startedRef.mounted) return;
      // Sonraki sayfa hatası listeyi silmesin; kullanıcı aşağı çekip
      // yeniden deneyebilir.
      state = state.copyWith(loadingMore: false, hasMore: false);
    }
  }

  // İyimser güncelleme: arayüz hemen değişir, istek arkadan gider.
  // İstek başarısız olursa eski hale dönülür ve hata yeniden fırlatılır
  // (ekran kullanıcıya mesaj gösterir).
  Future<void> toggleLike(int postId) async {
    if (_likesInFlight.contains(postId)) return;
    final index = state.posts.indexWhere((p) => p.id == postId);
    if (index == -1) return;

    final before = state.posts[index];
    final nowLiked = !before.likedByMe;
    _replace(
      postId,
      (p) => p.copyWith(
        likedByMe: nowLiked,
        likeCount: before.likeCount + (nowLiked ? 1 : -1),
      ),
    );

    _likesInFlight.add(postId);
    try {
      if (nowLiked) {
        await _repo.likePost(postId);
      } else {
        await _repo.unlikePost(postId);
      }
    } catch (_) {
      _replace(
        postId,
        (p) => p.copyWith(
          likedByMe: before.likedByMe,
          likeCount: before.likeCount,
        ),
      );
      rethrow;
    } finally {
      _likesInFlight.remove(postId);
    }
  }

  Future<void> updateBody(int postId, String body) async {
    await _repo.updatePostBody(postId, body);
    _replace(postId, (p) => p.copyWith(body: body));
  }

  Future<void> deletePost(Post post) async {
    await _repo.deletePost(post);
    state = state.copyWith(
      posts: state.posts.where((p) => p.id != post.id).toList(),
    );
  }

  void _replace(int postId, Post Function(Post) change) {
    state = state.copyWith(
      posts: [for (final p in state.posts) p.id == postId ? change(p) : p],
    );
  }
}

// Takip: takip ettiklerim + kendi gönderilerim.
final followingFeedProvider = NotifierProvider<FeedNotifier, FeedState>(
  () => FeedNotifier(onlyFollowing: true),
);

// Herkes: tüm gönderiler (yeni kullanıcının akışı boş kalmasın diye).
final allFeedProvider = NotifierProvider<FeedNotifier, FeedState>(
  () => FeedNotifier(onlyFollowing: false),
);
