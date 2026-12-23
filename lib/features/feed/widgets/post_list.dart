import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/core/widgets/empty_view.dart';
import 'package:rewsta/core/widgets/error_view.dart';
import 'package:rewsta/core/widgets/loading_view.dart';
import 'package:rewsta/features/auth/providers.dart';
import 'package:rewsta/features/feed/models/post.dart';
import 'package:rewsta/features/feed/providers.dart';
import 'package:rewsta/features/feed/widgets/post_card.dart';
import 'package:rewsta/features/profile/providers.dart';

// Bir sekmenin gönderi listesi: yükleniyor / hata / boş / dolu durumları,
// aşağı çekince yenileme ve liste sonunda sonraki sayfa.
class PostList extends ConsumerStatefulWidget {
  const PostList({
    super.key,
    required this.provider,
    required this.emptyMessage,
  });

  final NotifierProvider<FeedNotifier, FeedState> provider;
  final String emptyMessage;

  @override
  ConsumerState<PostList> createState() => _PostListState();
}

class _PostListState extends ConsumerState<PostList> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  // Sona 300 piksel kala sonraki sayfa istenir; kullanıcı beklemeden
  // kaydırmaya devam edebilir.
  void _onScroll() {
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 300) {
      ref.read(widget.provider.notifier).loadMore();
    }
  }

  // Gönderi silinince diğer sekme de profil de eski kalmasın.
  void _refreshAfterDelete() {
    final other = identical(widget.provider, followingFeedProvider)
        ? allFeedProvider
        : followingFeedProvider;
    ref.invalidate(other);
    refreshProfiles(ProviderScope.containerOf(context));
  }

  void _showError(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _like(Post post) async {
    try {
      await ref.read(widget.provider.notifier).toggleLike(post.id);
    } catch (_) {
      // Notifier arayüzü zaten eski haline döndürdü; yalnızca haber veriyoruz.
      if (mounted) _showError('Beğeni kaydedilemedi.');
    }
  }

  Future<void> _edit(Post post) async {
    // Kayıttan sonra iki sekmeyi de yenileme işini düzenleme ekranı yapar.
    await context.push('/post/new', extra: post);
  }

  Future<void> _delete(Post post) async {
    // Geri alınamayan işlem olduğu için önce onay.
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Gönderi silinsin mi?'),
        content: const Text('Bu işlem geri alınamaz.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await ref.read(widget.provider.notifier).deletePost(post);
      _refreshAfterDelete();
    } catch (_) {
      if (mounted) _showError('Gönderi silinemedi.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(widget.provider);
    final notifier = ref.read(widget.provider.notifier);
    final myId = ref.watch(currentUserProvider)?.id;

    if (state.loading) return const LoadingView();

    // Liste boşken hata varsa tam ekran hata; doluyken hata zaten
    // listenin üstünde sessizce bırakılır (eski gönderiler görünmeye devam eder).
    if (state.error != null && state.posts.isEmpty) {
      return ErrorView(
        message: 'Gönderiler yüklenemedi.',
        onRetry: notifier.refresh,
      );
    }

    // Boşken de kaydırılabilir olmalı ki aşağı çekip yenilenebilsin.
    if (state.posts.isEmpty) {
      return RefreshIndicator(
        onRefresh: notifier.refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(
              height: 400,
              child: EmptyView(
                message: widget.emptyMessage,
                icon: Icons.dynamic_feed_outlined,
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: notifier.refresh,
      child: ListView.builder(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: 6, bottom: 88),
        itemCount: state.posts.length + (state.loadingMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == state.posts.length) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final post = state.posts[index];
          return PostCard(
            key: ValueKey(post.id),
            post: post,
            isMine: post.userId == myId,
            onAuthorTap: () => context.push('/profile/${post.userId}'),
            onContentTap: () =>
                context.push('/content/${post.mediaType}/${post.tmdbId}'),
            onLike: () => _like(post),
            onEdit: () => _edit(post),
            onDelete: () => _delete(post),
          );
        },
      ),
    );
  }
}
