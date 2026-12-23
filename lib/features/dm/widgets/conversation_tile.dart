import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/core/widgets/user_avatar.dart';
import 'package:rewsta/features/dm/models/conversation.dart';

// Konuşma listesindeki zaman: bugünse saat, bu yılsa gün.ay, değilse tam
// tarih. Yalnızca sayı kullanıldığı için Türkçe ay adı verisi gerekmez.
String formatConversationTime(DateTime time, DateTime now) {
  final local = time.toLocal();
  final today = now.toLocal();
  if (local.year == today.year &&
      local.month == today.month &&
      local.day == today.day) {
    return DateFormat('HH:mm').format(local);
  }
  if (local.year == today.year) return DateFormat('dd.MM').format(local);
  return DateFormat('dd.MM.yyyy').format(local);
}

// Konuşma listesinin bir satırı: karşı tarafın avatarı ve adı, son mesaj
// önizlemesi, zaman, okunmamış varsa sayı rozeti.
class ConversationTile extends StatelessWidget {
  const ConversationTile({
    super.key,
    required this.conversation,
    required this.myId,
    required this.onTap,
  });

  final Conversation conversation;
  final String myId;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final other = conversation.otherUser(myId);
    final unread = conversation.unreadCount;
    final hasUnread = unread > 0;
    final colors = Theme.of(context).colorScheme;

    return ListTile(
      onTap: onTap,
      leading: UserAvatar(username: other.username, avatarUrl: other.avatarUrl),
      title: Text(
        '@${other.username}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        // Okunmamış konuşma kalın yazılır; rozetle birlikte göze çarpar.
        style: TextStyle(
          fontWeight: hasUnread ? FontWeight.bold : FontWeight.normal,
        ),
      ),
      subtitle: Text(
        conversation.lastMessagePreview ?? '',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: hasUnread ? colors.onSurface : null),
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            formatConversationTime(conversation.lastMessageAt, DateTime.now()),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (hasUnread) ...[
            const SizedBox(height: 4),
            Badge.count(count: unread),
          ],
        ],
      ),
    );
  }
}
