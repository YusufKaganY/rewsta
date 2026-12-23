import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/features/dm/providers.dart';

// "Mesaj at" düğmesi: profilde ve oda sohbetindeki kullanıcı kartında
// görünür. Konuşmayı DM özelliğinin repository'si açar
// (get_or_create_conversation RPC'si; konuşma varsa aynı id döner), sonra
// /messages/:id rotasına gidilir. İstek sürerken düğme bekleme gösterir ve
// ikinci kez basılamaz.
class MessageButton extends ConsumerStatefulWidget {
  const MessageButton({super.key, required this.userId});

  final String userId;

  @override
  ConsumerState<MessageButton> createState() => _MessageButtonState();
}

class _MessageButtonState extends ConsumerState<MessageButton> {
  bool _busy = false;

  Future<void> _open() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final id = await ref
          .read(dmRepositoryProvider)
          .getOrCreateConversation(widget.userId);
      // Beklerken sayfadan çıkıldıysa kullanıcıyı habersiz başka sayfaya
      // götürmeyiz.
      if (!mounted) return;
      final router = GoRouter.of(context);
      // Düğme oda sohbetindeki kullanıcı kartındaysa önce kart kapanır;
      // sohbetten geri dönünce kart değil oda görünsün.
      if (ModalRoute.of(context) is ModalBottomSheetRoute) {
        Navigator.of(context).pop();
      }
      router.push('/messages/$id');
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Konuşma açılamadı. Tekrar dene.')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: _busy ? null : _open,
      icon: _busy
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.chat_bubble_outline),
      label: const Text('Mesaj at'),
    );
  }
}
