import 'package:material_ui/material_ui.dart';

// Kullanıcı yukarıdaki eski mesajları okurken yeni mesaj gelirse liste
// zorla aşağı kaydırılmaz; bunun yerine bu düğme çıkar. Dokununca en alta
// iner. Oda ve DM sohbeti ortak kullanır.
class NewMessagesButton extends StatelessWidget {
  const NewMessagesButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton.tonalIcon(
      onPressed: onPressed,
      icon: const Icon(Icons.arrow_downward, size: 18),
      label: const Text('Yeni mesaj'),
    );
  }
}
