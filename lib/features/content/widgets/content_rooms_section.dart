import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/core/widgets/error_view.dart';
import 'package:rewsta/features/auth/providers.dart';
import 'package:rewsta/features/content/providers.dart';
import 'package:rewsta/features/rooms/models/room.dart';
import 'package:rewsta/features/rooms/providers.dart';
import 'package:rewsta/features/rooms/widgets/create_room_sheet.dart';
import 'package:rewsta/features/rooms/widgets/room_tile.dart';
import 'package:rewsta/features/rooms/widgets/spoiler_warning.dart';

// İçeriğin altındaki tartışma odaları listesi ve "Oda aç" düğmesi.
// Detay ekranı widget'ı aşağıdaki parametrelerle çağırır (imza sabit).
//
// contentId: içerik contents'te yoksa null. O durumda henüz oda da yoktur;
//   oda açılırken önce upsert_content ile içerik eklenir.
// seasonEpisodeCounts: dizi için sezon no -> bölüm sayısı (spoiler seviyesi
//   seçmek için); filmde boş.
class ContentRoomsSection extends ConsumerStatefulWidget {
  const ContentRoomsSection({
    super.key,
    required this.contentId,
    required this.mediaType,
    required this.tmdbId,
    required this.title,
    required this.seasonEpisodeCounts,
  });

  final int? contentId;
  final String mediaType;
  final int tmdbId;
  final String title;
  final Map<int, int> seasonEpisodeCounts;

  @override
  ConsumerState<ContentRoomsSection> createState() =>
      _ContentRoomsSectionState();
}

class _ContentRoomsSectionState extends ConsumerState<ContentRoomsSection> {
  bool _creating = false;

  bool get _isMovie => widget.mediaType == 'movie';
  ContentKey get _key => (mediaType: widget.mediaType, tmdbId: widget.tmdbId);

  Future<void> _openRoom(Room room) async {
    final entered = await openRoomWithSpoilerCheck(
      context,
      ref,
      room: room,
      isMovie: _isMovie,
    );
    // Odadan dönünce sıra (son mesaj zamanı) değişmiş olabilir.
    if (entered && mounted) {
      ref.invalidate(contentRoomsProvider(room.contentId));
    }
  }

  Future<void> _createRoom() async {
    final input = await showCreateRoomSheet(
      context,
      isMovie: _isMovie,
      seasonEpisodeCounts: widget.seasonEpisodeCounts,
    );
    if (input == null || !mounted) return;

    final userId = ref.read(currentUserProvider)?.id;
    if (userId == null) return;
    // await'lerden sonra context kullanmamak için baştan alınır.
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context);

    setState(() => _creating = true);
    try {
      var contentId = widget.contentId;
      final wasNew = contentId == null;
      if (contentId == null) {
        // İçerik ilk kez etkileşim görüyor: önce contents'e yazılır.
        // Detay zaten yüklü olduğu için TMDB'ye yeniden gidilmez (önbellek).
        final detail = await container.read(contentDetailProvider(_key).future);
        contentId = await container
            .read(contentRepositoryProvider)
            .upsertContent(detail);
      }
      final room = await container
          .read(roomsRepositoryProvider)
          .createRoom(
            contentId: contentId,
            ownerId: userId,
            title: input.title,
            spoilerSeason: input.season,
            spoilerEpisode: input.episode,
          );

      // Liste ve (gerekirse) içerik id'si yenilenir. contentIdProvider
      // yenilenince detay ekranı yeni id ile kurulur; bu yüzden en sonda.
      container.invalidate(contentRoomsProvider(contentId));
      if (wasNew) container.invalidate(contentIdProvider(_key));
      if (mounted) setState(() => _creating = false);

      // Oda açılınca doğrudan içine girilir (kendi odası; uyarı yok).
      await router.push('/room/${room.id}');
      container.invalidate(contentRoomsProvider(contentId));
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Oda açılamadı. Tekrar dene.')),
      );
      if (mounted) setState(() => _creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final createButton = OutlinedButton.icon(
      onPressed: _creating ? null : _createRoom,
      icon: _creating
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.add_comment_outlined),
      label: const Text('Oda aç'),
    );
    final empty = Text(
      'Henüz oda yok. İlk odayı sen aç.',
      style: TextStyle(color: colors.onSurfaceVariant),
    );

    final id = widget.contentId;
    if (id == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [empty, const SizedBox(height: 8), createButton],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        createButton,
        const SizedBox(height: 8),
        ref
            .watch(contentRoomsProvider(id))
            .when(
              loading: () => const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (_, _) => ErrorView(
                message: 'Odalar yüklenemedi.',
                onRetry: () => ref.invalidate(contentRoomsProvider(id)),
              ),
              data: (rooms) => rooms.isEmpty
                  ? empty
                  : Column(
                      children: [
                        for (final room in rooms)
                          RoomTile(
                            room: room,
                            isMovie: _isMovie,
                            onTap: () => _openRoom(room),
                          ),
                      ],
                    ),
            ),
      ],
    );
  }
}
