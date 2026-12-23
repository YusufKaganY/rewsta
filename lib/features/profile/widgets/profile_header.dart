import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/core/widgets/user_avatar.dart';
import 'package:rewsta/features/auth/providers.dart';
import 'package:rewsta/features/profile/models/profile.dart';
import 'package:rewsta/features/profile/screens/follow_list_screen.dart';
import 'package:rewsta/features/profile/widgets/follow_button.dart';
import 'package:rewsta/features/profile/widgets/message_button.dart';
import 'package:rewsta/features/profile/widgets/taste_match_card.dart';

// Profil ekranının üst kısmı: avatar, adlar, biyografi, sayaçlar, düğmeler.
class ProfileHeader extends ConsumerWidget {
  const ProfileHeader({super.key, required this.summary, required this.isMe});

  final ProfileSummary summary;
  final bool isMe;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = summary.profile;
    final stats = summary.stats;
    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          UserAvatar(
            username: profile.username,
            avatarUrl: profile.avatarUrl,
            radius: 44,
          ),
          const SizedBox(height: 12),
          Text(
            profile.displayName.isEmpty
                ? profile.username
                : profile.displayName,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text(
            '@${profile.username}',
            style: TextStyle(color: colors.onSurfaceVariant),
          ),
          if (profile.bio.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(profile.bio, textAlign: TextAlign.center),
          ],
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _StatItem(
                label: 'Takipçi',
                value: stats.followers,
                // Sayaca dokununca kullanıcı listesi ayrı ekranda açılır.
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => FollowListScreen(
                      userId: profile.id,
                      showFollowers: true,
                    ),
                  ),
                ),
              ),
              _StatItem(
                label: 'Takip',
                value: stats.following,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => FollowListScreen(
                      userId: profile.id,
                      showFollowers: false,
                    ),
                  ),
                ),
              ),
              _StatItem(label: 'Puan', value: stats.ratings),
              _StatItem(label: 'Gönderi', value: stats.posts),
            ],
          ),
          const SizedBox(height: 16),
          if (isMe)
            Wrap(
              spacing: 12,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: () => context.push('/profile/edit'),
                  icon: const Icon(Icons.edit),
                  label: const Text('Profili düzenle'),
                ),
                OutlinedButton.icon(
                  // AccountCard ile aynı yol: çıkıştan sonra yönlendirici
                  // kendiliğinden /login'e gönderir.
                  onPressed: () => ref.read(authRepositoryProvider).signOut(),
                  icon: const Icon(Icons.logout),
                  label: const Text('Çıkış yap'),
                ),
              ],
            )
          else ...[
            // Kendini takip etme düğmesi yalnızca başkasının profilinde var.
            Wrap(
              spacing: 12,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                FollowButton(userId: profile.id),
                MessageButton(userId: profile.id),
              ],
            ),
            TasteMatchCard(userId: profile.id),
          ],
        ],
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  const _StatItem({required this.label, required this.value, this.onTap});

  final String label;
  final int value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          children: [
            Text('$value', style: Theme.of(context).textTheme.titleMedium),
            Text(
              label,
              style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
