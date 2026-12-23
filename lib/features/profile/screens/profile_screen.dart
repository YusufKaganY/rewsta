import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/core/widgets/error_view.dart';
import 'package:rewsta/core/widgets/loading_view.dart';
import 'package:rewsta/features/auth/providers.dart';
import 'package:rewsta/features/profile/providers.dart';
import 'package:rewsta/features/profile/widgets/posts_tab.dart';
import 'package:rewsta/features/profile/widgets/profile_header.dart';
import 'package:rewsta/features/profile/widgets/ratings_tab.dart';
import 'package:rewsta/features/trending/providers.dart';

// Hem /profile/me (Profil sekmesi) hem /profile/:userId bu ekranı kullanır.
// "Kendi profilim mi?" kararı gelen userId ile giriş yapan kullanıcının
// id'sinin eşitliğine bakar; /profile/me rotası zaten kendi id'mi verir.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key, required this.userId});

  final String userId;

  // Aşağı çekince ekrandaki her şey yeniden okunur. Gösterge, sayaçlar
  // gelene kadar döner; listeler kendi durumlarını kendileri gösterir.
  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(profileRatingsProvider(userId));
    ref.invalidate(profilePostsProvider(userId));
    ref.invalidate(followersProvider(userId));
    ref.invalidate(followingProvider(userId));
    ref.invalidate(tasteMatchProvider(userId));
    ref.invalidate(profileProvider(userId));
    try {
      await ref.read(profileProvider(userId).future);
    } catch (_) {
      // Hatayı ekran zaten "Tekrar dene" ile gösterir.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final myId = ref.watch(currentUserProvider)?.id;
    final isMe = userId == myId;
    final summary = ref.watch(profileProvider(userId));

    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: summary.when(
        loading: () => const LoadingView(),
        error: (_, _) => ErrorView(
          message: 'Profil yüklenemedi.',
          onRetry: () => ref.invalidate(profileProvider(userId)),
        ),
        data: (data) => DefaultTabController(
          length: 2,
          // Üst bölüm (avatar, sayaçlar) ve sekme çubuğu birlikte kayar;
          // alttaki liste sayfanın kalan kısmını doldurur.
          child: RefreshIndicator(
            onRefresh: () => _refresh(ref),
            // Liste doluyken çekme hareketi sekmenin içindeki listeden
            // (derinlik 2), boşken dış kaydırmadan (derinlik 0) gelir.
            notificationPredicate: (n) => n.depth == 0 || n.depth == 2,
            child: NestedScrollView(
              // İçerik ekrana sığsa da aşağı çekilebilsin.
              physics: const AlwaysScrollableScrollPhysics(),
              headerSliverBuilder: (context, _) => [
                SliverToBoxAdapter(
                  child: Column(
                    children: [
                      ProfileHeader(summary: data, isMe: isMe),
                      const TabBar(
                        tabs: [
                          Tab(text: 'Puanlar'),
                          Tab(text: 'Gönderiler'),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              body: TabBarView(
                children: [
                  RatingsTab(userId: userId),
                  PostsTab(userId: userId),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
