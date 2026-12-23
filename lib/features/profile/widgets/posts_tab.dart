import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timeago/timeago.dart' as timeago;

import 'package:rewsta/core/widgets/empty_view.dart';
import 'package:rewsta/core/widgets/error_view.dart';
import 'package:rewsta/core/widgets/loading_view.dart';
import 'package:rewsta/features/profile/providers.dart';

// Profilin "Gönderiler" sekmesi. Akıştakinden sadedir: beğeni düğmesi yok.
class PostsTab extends ConsumerWidget {
  const PostsTab({super.key, required this.userId});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final posts = ref.watch(profilePostsProvider(userId));
    final colors = Theme.of(context).colorScheme;
    // timeago varsayılan olarak İngilizce yazar; Türkçe kuralı bir kez kaydedilir.
    timeago.setLocaleMessages('tr', timeago.TrMessages());

    return posts.when(
      loading: () => const LoadingView(),
      error: (_, _) => ErrorView(
        message: 'Gönderiler yüklenemedi.',
        onRetry: () => ref.invalidate(profilePostsProvider(userId)),
      ),
      data: (items) {
        if (items.isEmpty) {
          return const EmptyView(
            message: 'Henüz gönderi yok.',
            icon: Icons.article_outlined,
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final post = items[index];
            final imageUrl = post.imageUrl;
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(post.body),
                    if (imageUrl != null && imageUrl.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: CachedNetworkImage(
                          imageUrl: imageUrl,
                          fit: BoxFit.cover,
                          width: double.infinity,
                          errorWidget: (_, _, _) =>
                              const Icon(Icons.broken_image_outlined),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      timeago.format(post.createdAt, locale: 'tr'),
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
