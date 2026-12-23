import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/features/profile/providers.dart';

// Başkasının profilindeki "Takip et / Takibi bırak" düğmesi.
// Durumu kendisi tutmaz; profileProvider'daki isFollowing değerini okur.
// Böylece düğme, sayaç ve takipçi listesi hep aynı kaynaktan beslenir.
class FollowButton extends ConsumerWidget {
  const FollowButton({super.key, required this.userId});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(profileProvider(userId)).value;
    if (summary == null) return const SizedBox.shrink();

    final following = summary.isFollowing;

    Future<void> onPressed() async {
      final ok = await ref
          .read(profileProvider(userId).notifier)
          .toggleFollow();
      // Başarısızsa notifier değişikliği zaten geri aldı; kullanıcıya haber ver.
      if (!ok && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('İşlem tamamlanamadı. İnternetini kontrol et.'),
          ),
        );
      }
    }

    // Takip ediyorsa soluk (çerçeveli), etmiyorsa vurgulu düğme: ne yapacağı
    // renkten de anlaşılsın.
    return following
        ? OutlinedButton(
            onPressed: onPressed,
            child: const Text('Takibi bırak'),
          )
        : FilledButton(onPressed: onPressed, child: const Text('Takip et'));
  }
}
