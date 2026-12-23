import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

// Profil fotoğrafı. Fotoğraf yoksa kullanıcı adının ilk harfi gösterilir.
// CachedNetworkImageProvider kullanılır çünkü aynı avatar sohbet listelerinde
// onlarca kez görünür; her seferinde yeniden indirmek hem yavaş hem de
// mobil veriyi boşa harcar.
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.username,
    this.avatarUrl,
    this.radius = 20,
  });

  final String username;
  final String? avatarUrl;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final url = avatarUrl;
    final hasPhoto = url != null && url.isNotEmpty;
    final initial = username.isEmpty ? '?' : username[0].toUpperCase();

    return CircleAvatar(
      radius: radius,
      backgroundColor: colors.surfaceContainerHighest,
      foregroundImage: hasPhoto ? CachedNetworkImageProvider(url) : null,
      child: Text(
        initial,
        style: TextStyle(
          fontSize: radius * 0.8,
          fontWeight: FontWeight.bold,
          color: colors.primary,
        ),
      ),
    );
  }
}
