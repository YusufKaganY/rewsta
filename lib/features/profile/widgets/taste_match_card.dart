import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/features/trending/providers.dart';

// Başkasının profilinde "seninle zevk uyumu" kartı. Hesap veritabanındaki
// taste_match fonksiyonunda yapılır; kart yalnızca sonucu gösterir.
// Kendi profilinde ProfileHeader bu kartı hiç yerleştirmez.
class TasteMatchCard extends ConsumerWidget {
  const TasteMatchCard({super.key, required this.userId});

  // Karşılaştırılacak diğer kullanıcı.
  final String userId;

  // Ortak puan sayısı bunun altındaysa yüzde anlamsız olur (SQL ile aynı).
  static const minCommon = 3;

  static String comment(int percent) {
    if (percent > 80) return 'Zevkleriniz çok benzer';
    if (percent >= 50) return 'Epey ortak noktanız var';
    return 'Zevkleriniz farklı';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final match = ref.watch(tasteMatchProvider(userId));

    // Yükleniyor ve hata durumunda kart büyümez: tek satır küçük yazı.
    final Widget body = match.when(
      loading: () => const SizedBox(
        height: 16,
        width: 16,
        child: CircularProgressIndicator(strokeWidth: 2),
      ),
      error: (_, _) => Text(
        'Zevk uyumu şu an hesaplanamadı.',
        style: TextStyle(color: colors.onSurfaceVariant, fontSize: 13),
      ),
      data: (m) {
        final percent = m.matchPercent;
        if (percent == null) {
          return Text(
            'Uyum için en az $minCommon ortak puan gerekli '
            '(şu an ${m.commonCount})',
            style: TextStyle(color: colors.onSurfaceVariant, fontSize: 13),
          );
        }
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '%$percent',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: colors.primary,
              ),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                '${comment(percent)}\n${m.commonCount} ortak içerik',
                style: const TextStyle(fontSize: 13),
              ),
            ),
          ],
        );
      },
    );

    // Profil başlığının altında az yer tutsun diye kenarlıksız tek satır;
    // satırın tamamı dokunulabilir ve skorun nasıl hesaplandığını açıklar.
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Tooltip(
        message: 'Nasıl hesaplanır?',
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => showDialog<void>(
            context: context,
            builder: (_) => AlertDialog(
              title: const Text('Zevk uyumu'),
              content: const Text(
                'İkinizin de puanladığı içeriklerde puan farkları '
                'ortalanır. Fark ne kadar küçükse uyum o kadar '
                'yüksektir. Güvenilir olması için en az 3 ortak '
                'puan gerekir.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Tamam'),
                ),
              ],
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.favorite_outline, size: 16, color: colors.primary),
              const SizedBox(width: 6),
              Flexible(child: body),
              const SizedBox(width: 6),
              Icon(
                Icons.info_outline,
                size: 16,
                color: colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
