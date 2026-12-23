import 'package:material_ui/material_ui.dart';

import 'package:rewsta/features/feed/widgets/post_card.dart' show timeAgoTr;
import 'package:rewsta/features/rooms/models/room.dart';

// Oda listesindeki bir satır: başlık, spoiler etiketi, sahibi ve son
// etkinlik zamanı.
class RoomTile extends StatelessWidget {
  const RoomTile({
    super.key,
    required this.room,
    required this.isMovie,
    required this.onTap,
  });

  final Room room;
  final bool isMovie;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: onTap,
      leading: const Icon(Icons.forum_outlined),
      title: Text(room.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '@${room.ownerUsername} · ${timeAgoTr(room.lastMessageAt)}',
        style: TextStyle(color: colors.onSurfaceVariant),
      ),
      trailing: SpoilerChip(
        label: room.spoilerLabel(isMovie: isMovie),
        spoilerFree: room.isSpoilerFree,
      ),
    );
  }
}

// Spoiler etiketi. Spoilersız oda sakin renkte, spoilerli oda dikkat
// çekici renkte; kullanıcı listeye bakar bakmaz ayırt etsin.
class SpoilerChip extends StatelessWidget {
  const SpoilerChip({
    super.key,
    required this.label,
    required this.spoilerFree,
  });

  final String label;
  final bool spoilerFree;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: spoilerFree ? colors.secondaryContainer : colors.errorContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          color: spoilerFree
              ? colors.onSecondaryContainer
              : colors.onErrorContainer,
        ),
      ),
    );
  }
}
