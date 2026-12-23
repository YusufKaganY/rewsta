import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/features/feed/models/post.dart';
import 'package:rewsta/features/feed/providers.dart';
import 'package:rewsta/features/profile/providers.dart';

const postMaxLength = 500;

// Yeni gönderi ekranı; [editingPost] verilirse aynı ekran düzenleme olur.
// Düzenlemede yalnızca metin değişir (fotoğraf ve etiket sabit kalır).
class NewPostScreen extends ConsumerStatefulWidget {
  const NewPostScreen({
    super.key,
    this.contentId,
    this.contentTitle,
    this.editingPost,
  });

  // İçerik sayfasından gelirse etiketlenecek içerik (contents.id ve başlık).
  final int? contentId;
  final String? contentTitle;
  final Post? editingPost;

  @override
  ConsumerState<NewPostScreen> createState() => _NewPostScreenState();
}

class _NewPostScreenState extends ConsumerState<NewPostScreen> {
  late final TextEditingController _text;
  Uint8List? _imageBytes;
  int? _contentId;
  String? _contentTitle;
  bool _saving = false;

  bool get _editing => widget.editingPost != null;

  // Sunucudaki kural: 1-500 karakter, yalnızca boşluktan oluşamaz.
  bool get _canSubmit {
    final length = _text.text.trim().length;
    return !_saving && length >= 1 && _text.text.length <= postMaxLength;
  }

  @override
  void initState() {
    super.initState();
    final post = widget.editingPost;
    _text = TextEditingController(text: post?.body ?? '');
    _contentId = post?.contentId ?? widget.contentId;
    _contentTitle = post?.contentTitle ?? widget.contentTitle;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      // Yükleme süresi ve depolama kotası için fotoğraf küçültülür.
      final file = await ImagePicker().pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 1280,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (mounted) setState(() => _imageBytes = bytes);
    } catch (_) {
      // Kullanıcı izni reddetmiş ya da kamera yok olabilir.
      if (mounted) _showMessage('Fotoğraf alınamadı.');
    }
  }

  void _chooseImageSource() {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Kamera'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _pickImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Galeri'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _pickImage(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (!_canSubmit) return;
    setState(() => _saving = true);

    final body = _text.text.trim();
    final repo = ref.read(feedRepositoryProvider);
    final container = ProviderScope.containerOf(context);
    try {
      final post = widget.editingPost;
      if (post != null) {
        await repo.updatePostBody(post.id, body);
      } else {
        await repo.createPost(
          body: body,
          imageBytes: _imageBytes,
          contentId: _contentId,
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        _showMessage('Gönderi kaydedilemedi. Tekrar dene.');
      }
      return;
    }

    // İki sekmedeki liste de eskidi; invalidate onları baştan yükletir.
    ref.invalidate(followingFeedProvider);
    ref.invalidate(allFeedProvider);
    // Profildeki gönderi sayısı ve listesi de değişti.
    refreshProfiles(container);
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final existingImage = widget.editingPost?.imageUrl;

    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Gönderiyi düzenle' : 'Yeni gönderi'),
        actions: [
          TextButton(
            onPressed: _canSubmit ? _submit : null,
            child: Text(_editing ? 'Kaydet' : 'Paylaş'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _text,
            maxLength: postMaxLength,
            maxLines: 6,
            minLines: 3,
            autofocus: true,
            // Düğmenin açık/kapalı durumu metne göre değişsin.
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: 'Ne düşünüyorsun?',
              border: OutlineInputBorder(),
            ),
          ),
          if (_contentTitle != null) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: InputChip(
                avatar: const Icon(Icons.movie_outlined, size: 18),
                label: Text(_contentTitle!),
                // Düzenlemede etiket değişmez; yalnızca yeni gönderide
                // kaldırılabilir.
                onDeleted: _editing
                    ? null
                    : () => setState(() {
                        _contentId = null;
                        _contentTitle = null;
                      }),
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (_imageBytes != null)
            Stack(
              alignment: Alignment.topRight,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.memory(
                    _imageBytes!,
                    width: double.infinity,
                    height: 220,
                    fit: BoxFit.cover,
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: 'Fotoğrafı kaldır',
                  onPressed: () => setState(() => _imageBytes = null),
                  icon: const Icon(Icons.close),
                ),
              ],
            )
          else if (_editing && existingImage != null)
            Text(
              'Gönderideki fotoğraf düzenlemede değişmez.',
              style: TextStyle(color: colors.onSurfaceVariant),
            )
          else if (!_editing)
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _saving ? null : _chooseImageSource,
                icon: const Icon(Icons.add_a_photo_outlined),
                label: const Text('Fotoğraf ekle'),
              ),
            ),
          if (_saving) ...[
            const SizedBox(height: 16),
            const LinearProgressIndicator(),
          ],
        ],
      ),
    );
  }
}
