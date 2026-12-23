import 'package:material_ui/material_ui.dart';

// İçeriği hazır olmayan bir ekran için ortak yer tutucu: başlık ve kısa bir
// açıklama gösterir, böylece boş ekran yerine ne olduğu anlaşılır.
class ComingSoonView extends StatelessWidget {
  const ComingSoonView({super.key, required this.title, this.detail});

  final String title;
  // Rota parametresini (ör. içerik id'si) ekranda göstermek için; gezinmenin
  // doğru parametreyle çalıştığını elle denerken işe yarar.
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, style: textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text('Yakında', style: TextStyle(color: colors.onSurfaceVariant)),
          if (detail != null) ...[
            const SizedBox(height: 8),
            Text(
              detail!,
              style: textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
