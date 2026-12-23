import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rewsta/core/supabase.dart';
import 'package:rewsta/features/auth/providers.dart';
import 'package:rewsta/features/ratings/data/ratings_repository.dart';
import 'package:rewsta/features/ratings/models/rating_models.dart';

// Testte sahte repository ile değiştirilir.
final ratingsRepositoryProvider = Provider<RatingsRepository>((ref) {
  return RatingsRepository(supabase);
});

// Aşağıdaki provider'lar contentId ile çalışır. İçerik henüz contents'te
// yoksa (id yok) bu provider'lar hiç çağrılmaz; ekran "henüz puan yok" der.
// Puan değişince ref.invalidate ile yeniden okutulurlar.

final myRatingProvider = FutureProvider.family<MyRating?, int>((
  ref,
  contentId,
) {
  final userId = ref.watch(currentUserProvider)?.id;
  if (userId == null) return null;
  return ref.watch(ratingsRepositoryProvider).fetchMyRating(userId, contentId);
});

final contentStatsProvider = FutureProvider.family<ContentStats, int>(
  (ref, contentId) =>
      ref.watch(ratingsRepositoryProvider).fetchStats(contentId),
);

final reviewsProvider = FutureProvider.family<List<ReviewItem>, int>(
  (ref, contentId) =>
      ref.watch(ratingsRepositoryProvider).fetchReviews(contentId),
);

final watchProgressProvider = FutureProvider.family<WatchProgress?, int>((
  ref,
  contentId,
) {
  final userId = ref.watch(currentUserProvider)?.id;
  if (userId == null) return null;
  return ref.watch(ratingsRepositoryProvider).fetchProgress(userId, contentId);
});
