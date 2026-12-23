import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/core/widgets/error_view.dart';
import 'package:rewsta/core/widgets/loading_view.dart';
import 'package:rewsta/features/content/data/tmdb_api.dart';
import 'package:rewsta/features/content/models/content_models.dart';
import 'package:rewsta/features/content/providers.dart';
import 'package:rewsta/features/content/widgets/content_rooms_section.dart';
import 'package:rewsta/features/content/widgets/poster_image.dart';
import 'package:rewsta/features/ratings/widgets/rating_section.dart';
import 'package:rewsta/features/ratings/widgets/reviews_list.dart';
import 'package:rewsta/features/ratings/widgets/watch_progress_section.dart';

// İçerik detay sayfası. mediaType: 'movie' ya da 'tv' (TMDB'deki adlarıyla).
//
// Veri iki yerden gelir: TMDB'den içeriğin kendisi (başlık, özet...), Supabase'den
// içeriğin contents id'si. İçerik contents'te yalnızca biri ilk kez puan
// verince/ilerleme işaretleyince ya da paylaşım başlatınca oluşur.
class ContentDetailScreen extends ConsumerStatefulWidget {
  const ContentDetailScreen({
    super.key,
    required this.mediaType,
    required this.tmdbId,
  });

  final String mediaType;
  final int tmdbId;

  @override
  ConsumerState<ContentDetailScreen> createState() =>
      _ContentDetailScreenState();
}

class _ContentDetailScreenState extends ConsumerState<ContentDetailScreen> {
  bool _sharing = false;

  ContentKey get _key => (mediaType: widget.mediaType, tmdbId: widget.tmdbId);

  // İçeriği contents tablosuna yazar (varsa yenisini eklemez) ve id'sini verir.
  // Burada contentIdProvider'ı yenilemiyoruz: puan formu kaydı bitirmeden
  // ekran yeniden kurulursa form ortadan kalkar. Yenileme, işlem bitince
  // onContentCreated ile yapılır.
  Future<int> _ensureContentId(ContentDetail detail) {
    return ref.read(contentRepositoryProvider).upsertContent(detail);
  }

  void _refreshContentId() => ref.invalidate(contentIdProvider(_key));

  Future<void> _share(ContentDetail detail) async {
    setState(() => _sharing = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final id = await _ensureContentId(detail);
      if (!mounted) return;
      _refreshContentId();
      // Başlıktaki &, ? gibi karakterler adresi bozmasın diye kodlanır.
      final title = Uri.encodeQueryComponent(detail.title);
      context.push('/post/new?contentId=$id&title=$title');
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Paylaşım açılamadı. Tekrar dene.')),
      );
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  String _errorMessage(Object error) =>
      error is TmdbException ? error.message : 'İçerik yüklenemedi.';

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(contentDetailProvider(_key));
    final idAsync = ref.watch(contentIdProvider(_key));

    return Scaffold(
      appBar: AppBar(title: const Text('İçerik')),
      body: detailAsync.when(
        loading: () => const LoadingView(),
        error: (error, _) => ErrorView(
          message: _errorMessage(error),
          onRetry: () => ref.invalidate(contentDetailProvider(_key)),
        ),
        data: (detail) => idAsync.when(
          loading: () => const LoadingView(),
          error: (_, _) => ErrorView(
            message: 'İçerik bilgisi alınamadı.',
            onRetry: () => ref.invalidate(contentIdProvider(_key)),
          ),
          data: (contentId) => _buildBody(context, detail, contentId),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    ContentDetail detail,
    int? contentId,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final seasonCounts = {
      for (final s in detail.seasons) s.number: s.episodeCount,
    };
    final meta = [
      detail.typeLabel,
      if (detail.releaseYear != null) '${detail.releaseYear}',
      if (detail.runtimeMinutes != null) '${detail.runtimeMinutes} dk',
    ].join(' · ');

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PosterImage(posterPath: detail.posterPath, width: 110),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(detail.title, style: theme.textTheme.titleLarge),
                  const SizedBox(height: 4),
                  Text(meta, style: TextStyle(color: colors.onSurfaceVariant)),
                  if (detail.genres.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final g in detail.genres)
                          Chip(
                            label: Text(g),
                            visualDensity: VisualDensity.compact,
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          detail.overview.isEmpty ? 'Özet bulunamadı.' : detail.overview,
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 24),
        RatingSection(
          contentId: contentId,
          ensureContentId: () => _ensureContentId(detail),
          onContentCreated: _refreshContentId,
        ),
        const SizedBox(height: 24),
        WatchProgressSection(
          contentId: contentId,
          isMovie: detail.mediaType == 'movie',
          seasonEpisodeCounts: seasonCounts,
          ensureContentId: () => _ensureContentId(detail),
          onContentCreated: _refreshContentId,
        ),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          onPressed: _sharing ? null : () => _share(detail),
          icon: const Icon(Icons.share_outlined),
          label: const Text('Bu içerik hakkında paylaş'),
        ),
        const SizedBox(height: 24),
        Text('Yorumlar', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        ReviewsList(contentId: contentId),
        const SizedBox(height: 24),
        Text('Tartışma odaları', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        ContentRoomsSection(
          contentId: contentId,
          mediaType: detail.mediaType,
          tmdbId: detail.tmdbId,
          title: detail.title,
          seasonEpisodeCounts: seasonCounts,
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}
