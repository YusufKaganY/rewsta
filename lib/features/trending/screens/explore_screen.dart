import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/core/widgets/empty_view.dart';
import 'package:rewsta/core/widgets/error_view.dart';
import 'package:rewsta/core/widgets/loading_view.dart';
import 'package:rewsta/features/content/data/tmdb_api.dart';
import 'package:rewsta/features/content/providers.dart';
import 'package:rewsta/features/content/widgets/poster_image.dart';
import 'package:rewsta/features/content/widgets/trending_placeholder.dart';

// Keşfet: üstte arama kutusu, altında sonuçlar. Kutu boşken popüler
// içerikleri ve aktif odaları gösteren TrendingPlaceholder görünür.
class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;

  // Gerçekten aranan metin. Kutudaki metinden 400 ms geç güncellenir.
  String _query = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  // Her tuşta TMDB'ye istek atmamak için kullanıcı yazmayı bırakınca 400 ms
  // bekleriz; yeni harf gelirse sayaç sıfırlanır.
  void _onChanged(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) setState(() => _query = text.trim());
    });
  }

  void _clear() {
    _debounce?.cancel();
    _controller.clear();
    setState(() => _query = '');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Keşfet')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _controller,
              onChanged: _onChanged,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Film, dizi ya da anime ara',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _controller.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: _clear,
                      ),
              ),
            ),
          ),
          Expanded(child: _buildResults()),
        ],
      ),
    );
  }

  Widget _buildResults() {
    if (_query.isEmpty) return const TrendingPlaceholder();

    return ref
        .watch(searchResultsProvider(_query))
        .when(
          loading: () => const LoadingView(),
          error: (error, _) => ErrorView(
            message: error is TmdbException
                ? error.message
                : 'Arama yapılamadı. Tekrar dene.',
            onRetry: () => ref.invalidate(searchResultsProvider(_query)),
          ),
          data: (results) {
            if (results.isEmpty) {
              return const EmptyView(
                message: 'Sonuç bulunamadı.',
                icon: Icons.search_off,
              );
            }
            return ListView.builder(
              itemCount: results.length,
              itemBuilder: (context, index) {
                final item = results[index];
                final subtitle = [
                  item.typeLabel,
                  if (item.releaseYear != null) '${item.releaseYear}',
                ].join(' · ');
                return ListTile(
                  leading: PosterImage(posterPath: item.posterPath, width: 44),
                  title: Text(item.title),
                  subtitle: Text(subtitle),
                  onTap: () =>
                      context.push('/content/${item.mediaType}/${item.tmdbId}'),
                );
              },
            );
          },
        );
  }
}
