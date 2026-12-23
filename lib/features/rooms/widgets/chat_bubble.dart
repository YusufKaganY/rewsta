import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/core/widgets/user_avatar.dart';

// Tek bir sohbet mesajı. Kendi mesajın sağda ve renkli, başkasınınki solda
// avatar ve kullanıcı adıyla. Veri ve tıklamalar dışarıdan gelir; widget
// provider bilmez. Bu yüzden DM sohbeti de aynı widget'ı kullanır
// (orada showAuthor: false verilir).
class ChatBubble extends StatelessWidget {
  const ChatBubble({
    super.key,
    required this.body,
    required this.createdAt,
    required this.isMine,
    required this.username,
    this.avatarUrl,
    this.showAuthor = true,
    this.onAuthorTap,
    this.onLongPress,
  });

  final String body;
  final DateTime createdAt;
  final bool isMine;
  final String username;
  final String? avatarUrl;
  final bool showAuthor;
  final VoidCallback? onAuthorTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // Sunucu saati UTC verir; kullanıcıya kendi saat diliminde gösterilir.
    final time = DateFormat('HH:mm').format(createdAt.toLocal());
    final withAuthor = showAuthor && !isMine;

    final bubble = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: isMine ? colors.primaryContainer : colors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (withAuthor)
            GestureDetector(
              onTap: onAuthorTap,
              child: Text(
                '@$username',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: colors.primary,
                ),
              ),
            ),
          Text(
            body,
            style: isMine ? TextStyle(color: colors.onPrimaryContainer) : null,
          ),
          const SizedBox(height: 2),
          Text(
            time,
            style: TextStyle(fontSize: 11, color: colors.onSurfaceVariant),
          ),
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: Row(
        mainAxisAlignment: isMine
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (withAuthor) ...[
            GestureDetector(
              onTap: onAuthorTap,
              child: UserAvatar(
                username: username,
                avatarUrl: avatarUrl,
                radius: 16,
              ),
            ),
            const SizedBox(width: 8),
          ],
          // Uzun mesaj ekranın en çok %75'ini kaplasın.
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * 0.75,
            ),
            child: GestureDetector(onLongPress: onLongPress, child: bubble),
          ),
        ],
      ),
    );
  }
}
