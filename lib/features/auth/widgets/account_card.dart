import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/core/widgets/user_avatar.dart';
import 'package:rewsta/features/auth/providers.dart';

// Giriş yapmış kullanıcının adı ve "Çıkış yap" düğmesi.
// auth özelliğinin widget'ı olarak yazıldı; böylece profile özelliği auth'un
// iç dosyalarına (provider, repository) dokunmadan bunu kullanabilir
// (kural: başka özelliğin yalnızca models/ ve widgets/ dosyaları
// içe aktarılır).
class AccountCard extends ConsumerWidget {
  const AccountCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final username = ref.watch(currentUsernameProvider);
    final email = ref.watch(currentUserProvider)?.email ?? '';

    // Profil satırı okunamazsa (ör. internet yok) kartı bozmak yerine
    // e-postayı gösteriyoruz; çıkış düğmesi her durumda çalışmalı.
    final name = username.when(
      data: (value) => value ?? email,
      loading: () => '...',
      error: (_, _) => email,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            UserAvatar(username: name, radius: 36),
            const SizedBox(height: 12),
            Text('@$name', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              email,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              // Çıkıştan sonra sayfa değiştirmiyoruz: oturum kapanınca
              // yönlendirici kendiliğinden /login'e gönderir.
              onPressed: () => ref.read(authRepositoryProvider).signOut(),
              icon: const Icon(Icons.logout),
              label: const Text('Çıkış yap'),
            ),
          ],
        ),
      ),
    );
  }
}
