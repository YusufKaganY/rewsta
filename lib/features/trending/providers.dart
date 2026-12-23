import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rewsta/core/supabase.dart';
import 'package:rewsta/features/auth/providers.dart';
import 'package:rewsta/features/trending/data/trending_repository.dart';
import 'package:rewsta/features/trending/models/trending_models.dart';

// Hata ekranında "Tekrar dene" düğmesi var; Riverpod'un otomatik yeniden
// denemesi hatayı kullanıcıdan gizlemesin diye kapatılır.
Duration? _noRetry(int retryCount, Object error) => null;

final trendingRepositoryProvider = Provider<TrendingRepository>((ref) {
  return TrendingRepository(supabase);
});

// Seçili zaman aralığı (saat): 24 ya da 168.
class TrendingRangeNotifier extends Notifier<int> {
  @override
  int build() => 24;

  void select(int hours) => state = hours;
}

final trendingRangeProvider = NotifierProvider<TrendingRangeNotifier, int>(
  TrendingRangeNotifier.new,
);

// Aralık değişince provider yeniden kurulur ve RPC yeni hours ile çağrılır.
final trendingContentsProvider = FutureProvider<List<TrendingContent>>((ref) {
  final hours = ref.watch(trendingRangeProvider);
  return ref.watch(trendingRepositoryProvider).trendingContents(hours: hours);
}, retry: _noRetry);

final activeRoomsProvider = FutureProvider<List<ActiveRoom>>(
  (ref) => ref.watch(trendingRepositoryProvider).activeRooms(),
  retry: _noRetry,
);

// Giriş yapan kullanıcı ile userId'nin zevk uyumu. RPC "ben kimim" bilgisini
// oturumdan alır; hesap değişince sonuç da değişeceği için id izlenir.
final tasteMatchProvider = FutureProvider.family<TasteMatch, String>((
  ref,
  userId,
) {
  ref.watch(currentUserProvider.select((u) => u?.id));
  return ref.watch(trendingRepositoryProvider).tasteMatch(userId);
}, retry: _noRetry);
