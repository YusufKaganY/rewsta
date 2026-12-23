import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/core/widgets/error_view.dart';
import 'package:rewsta/core/widgets/loading_view.dart';
import 'package:rewsta/core/widgets/user_avatar.dart';
import 'package:rewsta/features/auth/providers.dart';
import 'package:rewsta/features/profile/data/profile_repository.dart';
import 'package:rewsta/features/profile/models/profile.dart';
import 'package:rewsta/features/profile/providers.dart';
import 'package:rewsta/features/profile/validators.dart';

// Kendi profilini düzenleme: fotoğraf (kamera/galeri), ad, kullanıcı adı, bio.
// Mevcut değerler profileProvider'dan alınır; form yalnızca bir kez, veri
// geldiğinde kurulur.
class EditProfileScreen extends ConsumerWidget {
  const EditProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final myId = ref.watch(currentUserProvider)?.id;

    return Scaffold(
      appBar: AppBar(title: const Text('Profili düzenle')),
      body: myId == null
          ? const ErrorView(message: 'Giriş yapmalısın.')
          : ref
                .watch(profileProvider(myId))
                .when(
                  loading: () => const LoadingView(),
                  error: (_, _) => ErrorView(
                    message: 'Profil yüklenemedi.',
                    onRetry: () => ref.invalidate(profileProvider(myId)),
                  ),
                  data: (summary) =>
                      EditProfileForm(userId: myId, profile: summary.profile),
                ),
    );
  }
}

class EditProfileForm extends ConsumerStatefulWidget {
  const EditProfileForm({
    super.key,
    required this.userId,
    required this.profile,
  });

  final String userId;
  final Profile profile;

  @override
  ConsumerState<EditProfileForm> createState() => _EditProfileFormState();
}

class _EditProfileFormState extends ConsumerState<EditProfileForm> {
  final _formKey = GlobalKey<FormState>();
  late final _displayName = TextEditingController(
    text: widget.profile.displayName,
  );
  late final _username = TextEditingController(text: widget.profile.username);
  late final _bio = TextEditingController(text: widget.profile.bio);

  // Seçilen ama henüz yüklenmemiş fotoğraf; kaydet'e basılınca gider.
  Uint8List? _newAvatar;
  bool _removeAvatar = false;
  bool _saving = false;

  // Sunucunun "alınmış" dediği son ad. Doğrulayıcı bu adı görünce hata verir;
  // kullanıcı adı değiştirince hata kendiliğinden kalkar.
  String? _takenUsername;

  @override
  void dispose() {
    _displayName.dispose();
    _username.dispose();
    _bio.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    try {
      // Küçültme: avatar küçük görüntülendiği için 512 piksel yeter; yükleme
      // hızlı olur ve 5 MB'lık kova sınırına takılmayız.
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 80,
      );
      if (file == null) return; // Kullanıcı vazgeçti.
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _newAvatar = bytes;
        _removeAvatar = false;
      });
    } catch (_) {
      // Kamera izni reddedilmesi gibi durumlar buraya düşer.
      _showMessage('Fotoğraf seçilemedi. İzinleri kontrol et.');
    }
  }

  Future<void> _showPhotoOptions() async {
    final hasPhoto =
        _newAvatar != null ||
        (!_removeAvatar && (widget.profile.avatarUrl?.isNotEmpty ?? false));
    await showModalBottomSheet<void>(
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
                _pick(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Galeri'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _pick(ImageSource.gallery);
              },
            ),
            if (hasPhoto)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Fotoğrafı kaldır'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  setState(() {
                    _newAvatar = null;
                    _removeAvatar = true;
                  });
                },
              ),
          ],
        ),
      ),
    );
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    // Kaydettikten sonra ekran kapanacağı için ref yerine container'ı ve
    // navigator'ı şimdiden alıyoruz; ekran kapandıktan sonra da kullanılabilir.
    final container = ProviderScope.containerOf(context);
    final navigator = Navigator.of(context);
    final repo = ref.read(profileRepositoryProvider);

    setState(() => _saving = true);
    try {
      await repo.saveProfile(
        userId: widget.userId,
        displayName: _displayName.text.trim(),
        bio: _bio.text.trim(),
        username: _username.text.trim(),
        newAvatar: _newAvatar,
        removeAvatar: _removeAvatar,
      );
      navigator.pop();
      // Önce ekran kapanır, sonra veriler yenilenir; profil ekranı yeni
      // değerleri gösterir, üstteki kullanıcı adı da güncellenir.
      container.invalidate(profileProvider(widget.userId));
      container.invalidate(currentUsernameProvider);
    } on UsernameTakenException {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _takenUsername = _username.text.trim();
      });
      _formKey.currentState!.validate();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      _showMessage('Kaydedilemedi. İnternetini kontrol edip tekrar dene.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final preview = _newAvatar;
    final avatarUrl = _removeAvatar ? null : widget.profile.avatarUrl;

    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: GestureDetector(
              onTap: _saving ? null : _showPhotoOptions,
              child: Stack(
                children: [
                  preview != null
                      ? CircleAvatar(
                          radius: 48,
                          backgroundImage: MemoryImage(preview),
                        )
                      : UserAvatar(
                          username: widget.profile.username,
                          avatarUrl: avatarUrl,
                          radius: 48,
                        ),
                  const Positioned(
                    right: 0,
                    bottom: 0,
                    child: CircleAvatar(
                      radius: 16,
                      child: Icon(Icons.photo_camera, size: 16),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          TextFormField(
            controller: _displayName,
            maxLength: maxDisplayNameLength,
            decoration: const InputDecoration(labelText: 'Görünen ad'),
            validator: validateDisplayName,
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _username,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'Kullanıcı adı',
              prefixText: '@',
            ),
            validator: (value) {
              final error = validateProfileUsername(value);
              if (error != null) return error;
              if (value!.trim() == _takenUsername) {
                return 'Bu kullanıcı adı alınmış.';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _bio,
            maxLength: maxBioLength,
            maxLines: 4,
            decoration: const InputDecoration(labelText: 'Biyografi'),
            validator: validateBio,
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Kaydet'),
          ),
        ],
      ),
    );
  }
}
