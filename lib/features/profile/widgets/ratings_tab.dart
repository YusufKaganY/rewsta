import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/core/tmdb_image.dart';
import 'package:rewsta/core/widgets/empty_view.dart';
import 'package:rewsta/core/widgets/error_view.dart';
import 'package:rewsta/core/widgets/loading_view.dart';
import 'package:rewsta/features/profile/providers.dart';

// Profilin "Puanlar" sekmesi: kullanıcının puanladığı içerikler.
class RatingsTab extends ConsumerWidget {
  const RatingsTab({super.key, required this.userId});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ratings = ref.watch(profileRatingsProvider(userId));
    final colors = Theme.of(context).colorScheme;

    return ratings.when(
      loading: () => const LoadingView(),
      error: (_, _) => ErrorView(
        message: 'Puanlar yüklenemedi.',
        onRetry: () => ref.invalidate(profileRatingsProvider(userId)),
      ),
      data: (items) {
        if (items.isEmpty) {
          return const EmptyView(
            message: 'Henüz puan verilmemiş.',
            icon: Icons.star_outline,
          );
        }
        return ListView.builder(
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];
            final posterUrl = tmdbPosterUrl(item.posterPath);
            return ListTile(
              leading: SizedBox(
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
              title: Text(
                item.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.star, size: 18, color: colors.primary),
                  const SizedBox(width: 4),
                  Text('${item.score}/10'),
                ],
              ),
              onTap: () =>
                  context.push('/content/${item.mediaType}/${item.tmdbId}'),
            );
          },
        );
      },
    );
  }
}
