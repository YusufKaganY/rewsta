import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/core/widgets/user_avatar.dart';
import 'package:rewsta/features/profile/widgets/message_button.dart';

// Sohbette bir kullanıcıya dokununca açılan kart. "Mesaj at" düğmesi profil
// özelliğinin MessageButton'ıdır; düğme DM ekranını açtığı için odadan özel
// mesaja geçiş burada ek kod olmadan çalışır.
Future<void> showUserCard(
  BuildContext context, {
  required String userId,
  required String username,
  String? avatarUrl,
  required bool isMe,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            UserAvatar(username: username, avatarUrl: avatarUrl, radius: 36),
            const SizedBox(height: 12),
            Text(
              '@$username',
              style: Theme.of(sheetContext).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: () {
                    // Önce kart kapanır, sonra profil açılır; geri tuşu
                    // kullanıcıyı karta değil sohbete döndürsün.
                    Navigator.of(sheetContext).pop();
                    context.push('/profile/$userId');
                  },
                  icon: const Icon(Icons.person_outline),
                  label: const Text('Profile git'),
                ),
                // Kendine mesaj atılmaz.
                if (!isMe) MessageButton(userId: userId),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
