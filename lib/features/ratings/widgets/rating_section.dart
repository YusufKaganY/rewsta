import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/core/widgets/error_view.dart';
import 'package:rewsta/features/auth/providers.dart';
import 'package:rewsta/features/profile/providers.dart';
import 'package:rewsta/features/ratings/models/rating_models.dart';
import 'package:rewsta/features/ratings/providers.dart';

// İçerik detayındaki "Rewsta puanı" özeti + "senin puanın" formu.
//
// contentId null ise içerik henüz contents tablosunda yoktur (kimse puan
// vermemiştir). İlk kaydetmede ensureContentId çağrılır; o da içeriği
// upsert_content ile yazıp id'sini döndürür. Bu sınıf content özelliğini
// tanımaz, yalnızca bu iki fonksiyonu kullanır.
class RatingSection extends ConsumerWidget {
  const RatingSection({
    super.key,
    required this.contentId,
    required this.ensureContentId,
    required this.onContentCreated,
  });

  final int? contentId;
  final Future<int> Function() ensureContentId;

  // İçerik ilk kez contents'e yazıldıktan SONRA çağrılır; üst ekran id'yi
  // yeniden okur. Kaydetme bitmeden çağrılsaydı form ortada yok olurdu.
  final VoidCallback onContentCreated;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = contentId;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _StatsLine(contentId: id),
        const SizedBox(height: 16),
        Text('Senin puanın', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        if (id == null)
          _RatingForm(
            contentId: null,
            saved: null,
            ensureContentId: ensureContentId,
            onContentCreated: onContentCreated,
          )
        else
          ref
              .watch(myRatingProvider(id))
              .when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (_, _) => ErrorView(
                  message: 'Puanın yüklenemedi.',
                  onRetry: () => ref.invalidate(myRatingProvider(id)),
                ),
                // key: kayıtlı puan değişince (kaydet/sil) form baştan kurulur
                // ve alanlar sunucudaki değerle uyuşur.
                data: (saved) => _RatingForm(
                  key: ValueKey('${saved?.score}-${saved?.review}'),
                  contentId: id,
                  saved: saved,
                  ensureContentId: ensureContentId,
                  onContentCreated: onContentCreated,
                ),
              ),
      ],
    );
  }
}

class _StatsLine extends ConsumerWidget {
  const _StatsLine({required this.contentId});

  final int? contentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final id = contentId;

    Widget line(String text, {bool star = false}) => Row(
      children: [
        if (star) Icon(Icons.star, color: colors.primary, size: 22),
        if (star) const SizedBox(width: 6),
        Flexible(
          child: Text(text, style: Theme.of(context).textTheme.titleMedium),
        ),
      ],
    );

    // İçerik contents'te yoksa puan da yoktur; sunucuya sormaya gerek yok.
    if (id == null) return line('Henüz puan yok');

    return ref
        .watch(contentStatsProvider(id))
        .when(
          loading: () => line('Rewsta puanı yükleniyor...'),
          error: (_, _) => line('Rewsta puanı yüklenemedi'),
          data: (stats) {
            if (!stats.hasRatings) return line('Henüz puan yok');
            return line(
              '${stats.average!.toStringAsFixed(1)} / 10  (${stats.count} puan)',
              star: true,
            );
          },
        );
  }
}

class _RatingForm extends ConsumerStatefulWidget {
  const _RatingForm({
    super.key,
    required this.contentId,
    required this.saved,
    required this.ensureContentId,
    required this.onContentCreated,
  });

  final int? contentId;
  final MyRating? saved;
  final Future<int> Function() ensureContentId;
  final VoidCallback onContentCreated;

  @override
  ConsumerState<_RatingForm> createState() => _RatingFormState();
}

class _RatingFormState extends ConsumerState<_RatingForm> {
  late int? _score = widget.saved?.score;
  late final _reviewController = TextEditingController(
    text: widget.saved?.review ?? '',
  );
  bool _busy = false;

  @override
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _save() async {
    final score = _score;
    final user = ref.read(currentUserProvider);
    if (score == null || user == null) return;
    // ref'i await'ten önce okuyoruz: bekleme sırasında widget yeniden
    // kurulabilir ve o zaman ref kullanılamaz.
    final repo = ref.read(ratingsRepositoryProvider);
    final container = ProviderScope.containerOf(context);
    final wasNew = widget.contentId == null;

    setState(() => _busy = true);
    try {
      final id = widget.contentId ?? await widget.ensureContentId();
      await repo.saveRating(
        userId: user.id,
        contentId: id,
        score: score,
        review: _reviewController.text,
      );
      _refresh(container, id);
      if (!mounted) return;
      _showMessage(
        widget.saved == null ? 'Puanın kaydedildi.' : 'Puanın güncellendi.',
      );
      if (wasNew) widget.onContentCreated();
    } catch (_) {
      if (mounted) _showMessage('Puan kaydedilemedi. Tekrar dene.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final id = widget.contentId;
    final user = ref.read(currentUserProvider);
    if (id == null || user == null) return;
    final repo = ref.read(ratingsRepositoryProvider);
    final container = ProviderScope.containerOf(context);

    setState(() => _busy = true);
    try {
      await repo.deleteRating(user.id, id);
      _refresh(container, id);
      if (mounted) _showMessage('Puanın silindi.');
    } catch (_) {
      if (mounted) _showMessage('Puan silinemedi. Tekrar dene.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // Puan değişince ortalama, kendi puanım ve yorum listesi yeniden okunur;
  // profildeki puan sayısı, puan listesi ve zevk uyumu da değişmiştir.
  void _refresh(ProviderContainer container, int id) {
    container.invalidate(myRatingProvider(id));
    container.invalidate(contentStatsProvider(id));
    container.invalidate(reviewsProvider(id));
    refreshProfiles(container);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (var i = 1; i <= 10; i++)
              ChoiceChip(
                key: ValueKey('score-$i'),
                label: Text('$i'),
                selected: _score == i,
                onSelected: _busy ? null : (_) => setState(() => _score = i),
              ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _reviewController,
          enabled: !_busy,
          maxLines: 3,
          maxLength: 1000,
          decoration: const InputDecoration(
            hintText: 'Yorum yaz (isteğe bağlı)',
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: FilledButton(
                onPressed: (_score == null || _busy) ? null : _save,
                child: Text(widget.saved == null ? 'Kaydet' : 'Güncelle'),
              ),
            ),
            if (widget.saved != null) ...[
              const SizedBox(width: 12),
              TextButton(
                onPressed: _busy ? null : _delete,
                child: const Text('Puanı sil'),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
