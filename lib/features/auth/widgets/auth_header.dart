import 'package:material_ui/material_ui.dart';

// Giriş ve kayıt ekranlarının üstündeki logo + alt başlık. İki ekranda aynı
// göründüğü için tek yerde yazıldı.
class AuthHeader extends StatelessWidget {
  const AuthHeader({super.key, required this.subtitle});

  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      children: [
        Icon(Icons.movie_filter_outlined, size: 56, color: colors.primary),
        const SizedBox(height: 12),
        Text(
          'Rewsta',
          style: textTheme.displaySmall?.copyWith(
            fontWeight: FontWeight.bold,
            color: colors.primary,
          ),
        ),
        const SizedBox(height: 8),
        Text(subtitle, style: TextStyle(color: colors.onSurfaceVariant)),
      ],
    );
  }
}
