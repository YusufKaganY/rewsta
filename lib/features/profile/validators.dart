// Profil düzenleme formunun doğrulayıcıları. Kurallar veritabanındaki
// check kısıtlarıyla aynıdır (profiles tablosu); formda
// yakalanmayan hata sunucudan İngilizce teknik mesajla dönerdi.

const maxDisplayNameLength = 40;
const maxBioLength = 200;

String? validateDisplayName(String? value) {
  final name = (value ?? '').trim();
  if (name.isEmpty) return 'Görünen ad gerekli.';
  if (name.length > maxDisplayNameLength) {
    return 'Görünen ad en çok $maxDisplayNameLength karakter olabilir.';
  }
  return null;
}

String? validateBio(String? value) {
  if ((value ?? '').trim().length > maxBioLength) {
    return 'Biyografi en çok $maxBioLength karakter olabilir.';
  }
  return null;
}

// features/auth/validators.dart'taki kuralın aynısı; başka özelliğin iç
// dosyasını içe aktarmamak için burada ayrıca yazıldı.
String? validateProfileUsername(String? value) {
  final username = (value ?? '').trim();
  if (username.isEmpty) return 'Kullanıcı adı gerekli.';
  if (username.length < 3 || username.length > 20) {
    return 'Kullanıcı adı 3-20 karakter olmalı.';
  }
  if (!RegExp(r'^[a-z0-9_]+$').hasMatch(username)) {
    return 'Yalnızca küçük harf, rakam ve alt çizgi (_) kullanılabilir.';
  }
  return null;
}
