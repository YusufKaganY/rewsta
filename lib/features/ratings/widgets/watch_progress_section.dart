import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/core/widgets/error_view.dart';
import 'package:rewsta/features/auth/providers.dart';
import 'package:rewsta/features/ratings/models/rating_models.dart';
import 'package:rewsta/features/ratings/providers.dart';

// "Nereye kadar izledin" bölümü. İlerleme, odalardaki spoiler
// korumasında kullanılır; bu yüzden yalnızca kullanıcının kendisi görür.
//
// Film: "İzledim" anahtarı (season 0, episode 0/1).
// Dizi: sezon ve bölüm seçilir. seasonEpisodeCounts: sezon no -> bölüm sayısı.
class WatchProgressSection extends ConsumerWidget {
  const WatchProgressSection({
    super.key,
    required this.contentId,
    required this.isMovie,
    required this.seasonEpisodeCounts,
    required this.ensureContentId,
    required this.onContentCreated,
  });

  final int? contentId;
  final bool isMovie;
  final Map<int, int> seasonEpisodeCounts;
  final Future<int> Function() ensureContentId;
  final VoidCallback onContentCreated;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = contentId;
    final title = Text(
      'İzleme ilerlemesi',
      style: Theme.of(context).textTheme.titleMedium,
    );

    Widget form(WatchProgress? saved) => _ProgressForm(
      key: ValueKey('${saved?.season}-${saved?.episode}'),
      contentId: id,
      saved: saved,
      isMovie: isMovie,
      seasonEpisodeCounts: seasonEpisodeCounts,
      ensureContentId: ensureContentId,
      onContentCreated: onContentCreated,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        title,
        const SizedBox(height: 8),
        if (id == null)
          form(null)
        else
          ref
              .watch(watchProgressProvider(id))
              .when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (_, _) => ErrorView(
                  message: 'İlerleme yüklenemedi.',
                  onRetry: () => ref.invalidate(watchProgressProvider(id)),
                ),
                data: form,
              ),
      ],
    );
  }
}

class _ProgressForm extends ConsumerStatefulWidget {
  const _ProgressForm({
    super.key,
    required this.contentId,
    required this.saved,
    required this.isMovie,
    required this.seasonEpisodeCounts,
    required this.ensureContentId,
    required this.onContentCreated,
  });

  final int? contentId;
  final WatchProgress? saved;
  final bool isMovie;
  final Map<int, int> seasonEpisodeCounts;
  final Future<int> Function() ensureContentId;
  final VoidCallback onContentCreated;

  @override
  ConsumerState<_ProgressForm> createState() => _ProgressFormState();
}

class _ProgressFormState extends ConsumerState<_ProgressForm> {
  late int? _season = widget.saved != null && widget.saved!.season > 0
      ? widget.saved!.season
      : null;
  late int? _episode = widget.saved != null && widget.saved!.episode > 0
      ? widget.saved!.episode
      : null;
  late bool _watched = widget.isMovie && (widget.saved?.episode ?? 0) == 1;
  bool _busy = false;

  Future<void> _save({required int season, required int episode}) async {
    final user = ref.read(currentUserProvider);
    if (user == null) return;
    final repo = ref.read(ratingsRepositoryProvider);
    final container = ProviderScope.containerOf(context);
    final messenger = ScaffoldMessenger.of(context);
    final wasNew = widget.contentId == null;

    setState(() => _busy = true);
    try {
      final id = widget.contentId ?? await widget.ensureContentId();
      await repo.saveProgress(
        userId: user.id,
        contentId: id,
        season: season,
        episode: episode,
      );
      container.invalidate(watchProgressProvider(id));
      messenger.showSnackBar(
        const SnackBar(content: Text('İlerleme kaydedildi.')),
      );
      if (wasNew && mounted) widget.onContentCreated();
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('İlerleme kaydedilemedi. Tekrar dene.')),
      );
      // Anahtar geri alınır; ekran sunucudaki gerçek durumu göstersin.
      if (mounted && widget.isMovie) setState(() => _watched = !_watched);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isMovie) {
      return SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('İzledim'),
        value: _watched,
        onChanged: _busy
            ? null
            : (value) {
                setState(() => _watched = value);
                _save(season: 0, episode: value ? 1 : 0);
              },
      );
    }

    if (widget.seasonEpisodeCounts.isEmpty) {
      return const Text('Bu dizi için sezon bilgisi yok.');
    }

    final seasons = widget.seasonEpisodeCounts.keys.toList()..sort();
    final episodeCount = _season == null
        ? 0
        : (widget.seasonEpisodeCounts[_season] ?? 0);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        DropdownButton<int>(
          key: const ValueKey('season-picker'),
          hint: const Text('Sezon'),
          value: _season,
          items: [
            for (final s in seasons)
              DropdownMenuItem(value: s, child: Text('Sezon $s')),
          ],
          onChanged: _busy
              ? null
              : (value) => setState(() {
                  _season = value;
                  // Sezon değişince eski bölüm numarası geçersiz olabilir.
                  _episode = null;
                }),
        ),
        const SizedBox(width: 16),
        DropdownButton<int>(
          key: const ValueKey('episode-picker'),
          hint: const Text('Bölüm'),
          value: _episode,
          items: [
            for (var e = 1; e <= episodeCount; e++)
              DropdownMenuItem(value: e, child: Text('Bölüm $e')),
          ],
          onChanged: (_busy || _season == null)
              ? null
              : (value) => setState(() => _episode = value),
        ),
        const Spacer(),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
          onPressed: (_busy || _season == null || _episode == null)
              ? null
              : () => _save(season: _season!, episode: _episode!),
          child: const Text('Kaydet'),
        ),
      ],
    );
  }
}
