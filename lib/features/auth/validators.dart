// Form alanlarının doğrulayıcıları. TextFormField'ın "validator" parametresi
// hata yoksa null, hata varsa ekranda gösterilecek metni bekler.
// Sunucuya gitmeden önce bariz hataları yakalamak hem kullanıcıyı
// bekletmez hem de gereksiz istek atmaz.

String? validateEmail(String? value) {
  final email = (value ?? '').trim();
  if (email.isEmpty) return 'E-posta gerekli.';
  // Kaba bir kontrol: "bir şey @ bir şey . bir şey". Asıl doğrulamayı
  // Supabase yapar; burada yalnızca yazım hatalarını yakalıyoruz.
  final pattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  if (!pattern.hasMatch(email)) return 'Geçerli bir e-posta girin.';
  return null;
}

// Supabase'in varsayılan en kısa şifre uzunluğu 6'dır; aynısını burada da
// istiyoruz ki kullanıcı sunucudan İngilizce hata almadan önce uyarılsın.
const minPasswordLength = 6;

String? validatePassword(String? value) {
  final password = value ?? '';
  if (password.isEmpty) return 'Şifre gerekli.';
  if (password.length < minPasswordLength) {
    return 'Şifre en az $minPasswordLength karakter olmalı.';
  }
  return null;
}

// Kural veritabanındakiyle aynı: 3-20 karakter, küçük harf, rakam ve alt
// çizgi (profiles.username). İki yerde aynı kural olmazsa
// kullanıcı formda geçen bir adla kayıt olur ama veritabanı adı reddedip
// rastgele bir ad verir.
String? validateUsername(String? value) {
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
