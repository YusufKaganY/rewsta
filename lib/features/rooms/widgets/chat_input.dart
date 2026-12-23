import 'package:material_ui/material_ui.dart';

import 'package:rewsta/features/rooms/validators.dart';

// Sohbetin altındaki yazma kutusu ve gönder düğmesi. Gönderme işini
// dışarıdan alır: onSend true dönerse kutu temizlenir, false dönerse
// (hata) metin kullanıcı yeniden denesin diye kutuda kalır.
// Oda ve DM sohbeti aynı widget'ı kullanır.
class ChatInput extends StatefulWidget {
  const ChatInput({super.key, required this.onSend, this.hint = 'Mesaj yaz'});

  final Future<bool> Function(String text) onSend;
  final String hint;

  @override
  State<ChatInput> createState() => _ChatInputState();
}

class _ChatInputState extends State<ChatInput> {
  final _controller = TextEditingController();
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    // Gönder düğmesinin açık/kapalı hali metne göre değişsin.
    _controller.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text;
    if (_sending || !isValidMessageBody(text)) return;
    setState(() => _sending = true);
    final ok = await widget.onSend(text.trim());
    if (!mounted) return;
    setState(() => _sending = false);
    if (ok) _controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    final canSend = !_sending && isValidMessageBody(_controller.text);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 8),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                minLines: 1,
                maxLines: 4,
                maxLength: 1000,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: widget.hint,
                  // Sayaç her an görünmesin; sınır yine de uygulanır.
                  counterText: '',
                  isDense: true,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Gönder',
              onPressed: canSend ? _send : null,
              icon: _sending
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send),
            ),
          ],
        ),
      ),
    );
  }
}
