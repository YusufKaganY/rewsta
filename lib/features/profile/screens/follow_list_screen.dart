import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/core/widgets/empty_view.dart';
import 'package:rewsta/core/widgets/error_view.dart';
import 'package:rewsta/core/widgets/loading_view.dart';
import 'package:rewsta/core/widgets/user_avatar.dart';
import 'package:rewsta/features/profile/providers.dart';

// Takipçi ya da takip edilen listesi. İki liste de aynı görünümde olduğu için
// tek ekran; showFollowers hangisinin açılacağını söyler.
// Rota tanımlı değil: profil ekranından Navigator.push ile açılır.
class FollowListScreen extends ConsumerWidget {
  const FollowListScreen({
    super.key,
    required this.userId,
    required this.showFollowers,
  });

  final String userId;
  final bool showFollowers;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = showFollowers
        ? followersProvider(userId)
        : followingProvider(userId);
    final users = ref.watch(provider);

    return Scaffold(
      appBar: AppBar(
        title: Text(showFollowers ? 'Takipçiler' : 'Takip edilenler'),
      ),
      body: users.when(
        loading: () => const LoadingView(),
        error: (_, _) => ErrorView(
          message: 'Liste yüklenemedi.',
          onRetry: () => ref.invalidate(provider),
        ),
        data: (items) {
          if (items.isEmpty) {
            return EmptyView(
              message: showFollowers
                  ? 'Henüz takipçi yok.'
                  : 'Henüz kimse takip edilmiyor.',
              icon: Icons.people_outline,
            );
          }
          return ListView.builder(
            itemCount: items.length,
            itemBuilder: (context, index) {
              final user = items[index];
              return ListTile(
                leading: UserAvatar(
                  username: user.username,
                  avatarUrl: user.avatarUrl,
                ),
                title: Text(
                  user.displayName.isEmpty ? user.username : user.displayName,
                ),
                subtitle: Text('@${user.username}'),
                onTap: () => context.push('/profile/${user.id}'),
              );
            },
          );
        },
      ),
    );
  }
}
