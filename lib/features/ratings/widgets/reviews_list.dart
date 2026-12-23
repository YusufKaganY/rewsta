import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/core/widgets/empty_view.dart';
import 'package:rewsta/core/widgets/error_view.dart';
import 'package:rewsta/core/widgets/user_avatar.dart';
import 'package:rewsta/features/ratings/providers.dart';

// Bu içeriğe yorum yazarak puan vermiş kişilerin listesi.
// Detay sayfası zaten kaydırılabildiği için liste kendi başına kaydırılmaz
// (Column), en çok 50 yorum gelir.
class ReviewsList extends ConsumerWidget {
  const ReviewsList({super.key, required this.contentId});

  final int? contentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = contentId;
    const empty = Padding(
      padding: EdgeInsets.symmetric(vertical: 16),
      child: EmptyView(
        message: 'Henüz yorum yok. İlk yorumu sen yaz.',
        icon: Icons.rate_review_outlined,
      ),
    );
    if (id == null) return empty;

    return ref
        .watch(reviewsProvider(id))
        .when(
          loading: () => const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (_, _) => ErrorView(
            message: 'Yorumlar yüklenemedi.',
            onRetry: () => ref.invalidate(reviewsProvider(id)),
          ),
          data: (reviews) {
            if (reviews.isEmpty) return empty;
            return Column(
              children: [
                for (final r in reviews)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    // Dokununca o kullanıcının profiline gidilir (rota ile).
                    onTap: () => context.push('/profile/${r.userId}'),
                    leading: UserAvatar(
                      username: r.username,
                      avatarUrl: r.avatarUrl,
                    ),
                    title: Text(r.username),
                    subtitle: Text(r.review),
                    trailing: Text(
                      '${r.score}/10',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
              ],
            );
          },
        );
  }
}
