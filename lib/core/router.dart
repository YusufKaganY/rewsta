import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/core/supabase.dart';
import 'package:rewsta/core/widgets/app_shell.dart';
import 'package:rewsta/features/auth/providers.dart';
import 'package:rewsta/features/auth/screens/login_screen.dart';
import 'package:rewsta/features/auth/screens/register_screen.dart';
import 'package:rewsta/features/content/screens/content_detail_screen.dart';
import 'package:rewsta/features/dm/screens/conversations_screen.dart';
import 'package:rewsta/features/dm/screens/dm_chat_screen.dart';
import 'package:rewsta/features/feed/models/post.dart';
import 'package:rewsta/features/feed/screens/feed_screen.dart';
import 'package:rewsta/features/feed/screens/new_post_screen.dart';
import 'package:rewsta/features/profile/screens/edit_profile_screen.dart';
import 'package:rewsta/features/profile/screens/profile_screen.dart';
import 'package:rewsta/features/rooms/screens/room_screen.dart';
import 'package:rewsta/features/trending/screens/explore_screen.dart';

// Uygulamanın bütün rotaları bu dosyada .
// Başka bir özelliğin ekranına gitmek için o ekranın sınıfı değil, rota adı
// kullanılır: context.push('/content/movie/123').
//
// Yeni rota eklerken: var olan satırları değiştirmeden listeye yeni bir
// GoRoute ekleyin. Sabit parçalı rotalar (/profile/edit) parametreli
// rotalardan (/profile/:userId) ÖNCE yazılmalı; go_router listeyi yukarıdan
// aşağı dener ve ilk uyan rotayı açar.

// Giriş gerektirmeyen rotalar.
const _authRoutes = ['/login', '/register'];

final routerProvider = Provider<GoRouter>((ref) {
  // go_router Riverpod'u tanımaz; yönlendirme kararını yeniden vermesi için
  // bir Listenable ister. Oturum her değiştiğinde bu sayacı artırıyoruz,
  // go_router da değişikliği duyup redirect'i yeniden çalıştırıyor.
  final authChanged = ValueNotifier<int>(0);
  ref.listen(authStateProvider, (_, _) => authChanged.value++);

  final router = GoRouter(
    initialLocation: '/feed',
    refreshListenable: authChanged,
    // Her sayfa açılışında çalışır. null dönerse istenen sayfa açılır,
    // bir yol dönerse oraya gidilir.
    redirect: (context, state) {
      final loggedIn = ref.read(authRepositoryProvider).currentUser != null;
      final goingToAuth = _authRoutes.contains(state.matchedLocation);

      if (!loggedIn && !goingToAuth) return '/login';
      if (loggedIn && goingToAuth) return '/feed';
      return null;
    },
    errorBuilder: (context, state) => const _NotFoundScreen(),
    routes: [
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),

      // Alt gezinme çubuklu dört sekme. Her sekme (branch) kendi gezinme
      // geçmişini ayrı tutar.
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/feed',
                builder: (context, state) => const FeedScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/explore',
                builder: (context, state) => const ExploreScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/messages',
                builder: (context, state) => const ConversationsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              // Profil sekmesi giriş yapan kullanıcının kendi profilidir.
              // Sekmenin sabit bir adresi olmalı (kullanıcı id'si girişten
              // önce bilinmez), bu yüzden "/profile/me" kullanılır.
              // Başkasının profili aşağıdaki /profile/:userId ile tam ekran
              // açılır.
              GoRoute(
                path: '/profile/me',
                builder: (context, state) =>
                    ProfileScreen(userId: currentUserId ?? ''),
              ),
            ],
          ),
        ],
      ),

      // Sekmelerin dışındaki tam ekran sayfalar (alt çubuk görünmez,
      // geri tuşu önceki sayfaya döner).
      GoRoute(
        path: '/content/:mediaType/:tmdbId',
        builder: (context, state) {
          final tmdbId = int.tryParse(state.pathParameters['tmdbId']!);
          if (tmdbId == null) return const _NotFoundScreen();
          return ContentDetailScreen(
            mediaType: state.pathParameters['mediaType']!,
            tmdbId: tmdbId,
          );
        },
      ),
      GoRoute(
        path: '/room/:roomId',
        builder: (context, state) =>
            RoomScreen(roomId: state.pathParameters['roomId']!),
      ),
      GoRoute(
        path: '/messages/:conversationId',
        builder: (context, state) => DmChatScreen(
          conversationId: state.pathParameters['conversationId']!,
        ),
      ),
      // Yeni gönderi; içerik sayfasından ?contentId=&title= ile etiketli
      // açılır. Gönderi düzenlemede düzenlenecek Post "extra" olarak gelir.
      GoRoute(
        path: '/post/new',
        builder: (context, state) => NewPostScreen(
          contentId: int.tryParse(state.uri.queryParameters['contentId'] ?? ''),
          contentTitle: state.uri.queryParameters['title'],
          editingPost: state.extra is Post ? state.extra as Post : null,
        ),
      ),
      GoRoute(
        path: '/profile/edit',
        builder: (context, state) => const EditProfileScreen(),
      ),
      GoRoute(
        path: '/profile/:userId',
        builder: (context, state) =>
            ProfileScreen(userId: state.pathParameters['userId']!),
      ),
    ],
  );

  ref.onDispose(() {
    router.dispose();
    authChanged.dispose();
  });
  return router;
});

// Yanlış bir adrese gidilirse (ör. sayıyla değil harfle yazılmış içerik id'si)
// uygulama çökmek yerine bu sayfayı gösterir.
class _NotFoundScreen extends StatelessWidget {
  const _NotFoundScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Sayfa bulunamadı.'),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => context.go('/feed'),
              child: const Text('Akışa dön'),
            ),
          ],
        ),
      ),
    );
  }
}
