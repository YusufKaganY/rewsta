import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/core/tmdb_image.dart';
import 'package:rewsta/core/widgets/empty_view.dart';
import 'package:rewsta/core/widgets/error_view.dart';
import 'package:rewsta/core/widgets/loading_view.dart';
import 'package:rewsta/features/rooms/widgets/room_tile.dart';
import 'package:rewsta/features/rooms/widgets/spoiler_warning.dart';
import 'package:rewsta/features/trending/models/trending_models.dart';
import 'package:rewsta/features/trending/providers.dart';

// Arama kutusu boşken Keşfet'te görünen alan: "şu an popüler" içerikler ve
// "en aktif odalar". Sınıf adı ExploreScreen ve testler tarafından
// kullanıldığı için eski yer tutucu adıyla kaldı.
class TrendingPlaceholder extends ConsumerWidget {
  const TrendingPlaceholder({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trending = ref.watch(trendingContentsProvider);
    final rooms = ref.watch(activeRoomsProvider);

    // İkisi de başarıyla yüklendi ve boş: yeni uygulama durumu.
    final bothEmpty =
        (trending.value?.isEmpty ?? false) && (rooms.value?.isEmpty ?? false);

    // Aşağı çekince iki liste de yeniden istenir. Future'ların bitmesi
    // beklenir ki yenileme göstergesi doğru anda kapansın.
    Future<void> refresh() async {
      ref.invalidate(trendingContentsProvider);
      ref.invalidate(activeRoomsProvider);
      // Hata ekranda zaten gösterilir; yenileme göstergesi hatayla takılmasın.
      try {
        await Future.wait([
          ref.read(trendingContentsProvider.future),
          ref.read(activeRoomsProvider.future),
        ]);
      } catch (_) {}
    }

    return RefreshIndicator(
      onRefresh: refresh,
      // Liste ekrandan kısa olsa bile çekilebilsin (boş durumda da).
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          const _PopularHeader(),
          if (bothEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 32),
              child: EmptyView(
                message:
                    'Henüz hareket yok. Bir içerik ara, puan ver ya da oda aç.',
                icon: Icons.local_fire_department_outlined,
              ),
            )
          else ...[
            _PopularList(trending: trending),
            const SizedBox(height: 24),
            Text(
              'En aktif odalar',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            _ActiveRoomsList(rooms: rooms),
          ],
        ],
      ),
    );
  }
}

// Başlık, bilgi düğmesi ve 24 saat / 7 gün seçici.
class _PopularHeader extends ConsumerWidget {
  const _PopularHeader();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hours = ref.watch(trendingRangeProvider);
    return Row(
      children: [
        Text('Şu an popüler', style: Theme.of(context).textTheme.titleMedium),
        IconButton(
          tooltip: 'Skor nasıl hesaplanır?',
          icon: const Icon(Icons.info_outline, size: 18),
          visualDensity: VisualDensity.compact,
          onPressed: () => showDialog<void>(
            context: context,
            builder: (_) => AlertDialog(
              title: const Text('Etkinlik skoru'),
              content: const Text(
                'Seçilen sürede uygulamada olan hareketlerin toplamıdır: '
                'oda mesajı 1, puan 3, etiketli gönderi 2 puan.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Tamam'),
                ),
              ],
            ),
          ),
        ),
        const Spacer(),
        SegmentedButton<int>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: 24, label: Text('24 saat')),
            ButtonSegment(value: 168, label: Text('7 gün')),
          ],
          selected: {hours},
          onSelectionChanged: (s) =>
              ref.read(trendingRangeProvider.notifier).select(s.first),
        ),
      ],
    );
  }
}

class _PopularList extends ConsumerWidget {
  const _PopularList({required this.trending});

  final AsyncValue<List<TrendingContent>> trending;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    return trending.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 32),
        child: LoadingView(),
      ),
      error: (_, _) => ErrorView(
        message: 'Popüler içerikler yüklenemedi.',
        onRetry: () => ref.invalidate(trendingContentsProvider),
      ),
      data: (items) {
        if (items.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'Bu aralıkta hareket yok.',
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
          );
        }
        return Column(
          children: [
            for (var i = 0; i < items.length; i++)
              _TrendingTile(rank: i + 1, item: items[i]),
          ],
        );
      },
    );
  }
}

class _TrendingTile extends StatelessWidget {
  const _TrendingTile({required this.rank, required this.item});

  final int rank;
  final TrendingContent item;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final posterUrl = tmdbPosterUrl(item.posterPath);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: () => context.push('/content/${item.mediaType}/${item.tmdbId}'),
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 24,
            child: Text(
              '$rank',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 40,
            height: 60,
            child: posterUrl == null
                ? Icon(Icons.movie_outlined, color: colors.onSurfaceVariant)
                : CachedNetworkImage(
                    imageUrl: posterUrl,
                    fit: BoxFit.cover,
                    errorWidget: (_, _, _) => Icon(
                      Icons.movie_outlined,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
          ),
        ],
      ),
      title: Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        item.typeLabel,
        style: TextStyle(color: colors.onSurfaceVariant),
      ),
      trailing: Text(
        '${item.score} puan',
        style: TextStyle(color: colors.primary),
      ),
    );
  }
}

class _ActiveRoomsList extends ConsumerWidget {
  const _ActiveRoomsList({required this.rooms});

  final AsyncValue<List<ActiveRoom>> rooms;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    return rooms.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 32),
        child: LoadingView(),
      ),
      error: (_, _) => ErrorView(
        message: 'Aktif odalar yüklenemedi.',
        onRetry: () => ref.invalidate(activeRoomsProvider),
      ),
      data: (items) {
        if (items.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'Son 24 saatte mesaj yazılan oda yok.',
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
          );
        }
        return Column(
          children: [
            for (final room in items)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.forum_outlined),
                title: Text(
                  room.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  '${room.contentTitle} · ${room.messageCount} mesaj (24 sa)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: colors.onSurfaceVariant),
                ),
                trailing: SpoilerChip(
                  label: room.toRoom().spoilerLabel(isMovie: room.isMovie),
                  spoilerFree: room.toRoom().isSpoilerFree,
                ),
                // context.push değil: spoiler uyarısı atlanmasın.
                onTap: () => openRoomWithSpoilerCheck(
                  context,
                  ref,
                  room: room.toRoom(),
                  isMovie: room.isMovie,
                ),
              ),
          ],
        );
      },
    );
  }
}
