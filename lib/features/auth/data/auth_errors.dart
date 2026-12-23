import 'package:supabase_flutter/supabase_flutter.dart';

// Supabase hata iletileri İngilizcedir ("Invalid login credentials").
// Kullanıcıya Türkçe ve ne yapması gerektiğini söyleyen bir metin göstermek
// için hata kodunu Türkçe karşılığına çeviriyoruz.
// Kod listesi: https://supabase.com/docs/guides/auth/debugging/error-codes
String authErrorMessage(Object error) {
  if (error is AuthWeakPasswordException) {
    return 'Şifre çok zayıf. Daha uzun bir şifre seçin.';
  }

  // Sunucuya hiç ulaşılamadığında (internet yok) bu tür gelir.
  if (error is AuthRetryableFetchException) {
    return 'Sunucuya ulaşılamadı. İnternet bağlantınızı kontrol edin.';
  }

  if (error is AuthException) {
    switch (error.code) {
      case 'invalid_credentials':
        return 'E-posta ya da şifre hatalı.';
      case 'email_not_confirmed':
        return 'E-posta adresiniz henüz onaylanmamış. Gelen kutunuzu kontrol edin.';
      case 'user_already_exists':
      case 'email_exists':
        return 'Bu e-posta ile zaten bir hesap var. Giriş yapmayı deneyin.';
      case 'weak_password':
        return 'Şifre çok zayıf. Daha uzun bir şifre seçin.';
      case 'email_address_invalid':
      case 'validation_failed':
        return 'E-posta adresi geçersiz.';
      case 'over_email_send_rate_limit':
      case 'over_request_rate_limit':
        return 'Çok fazla deneme yapıldı. Biraz bekleyip tekrar deneyin.';
      case 'signup_disabled':
        return 'Yeni kayıtlar şu an kapalı.';
    }
    // Eski sunucu sürümleri kod göndermeyebilir; en sık hatayı iletisinden
    // tanıyoruz.
    if (error.message.toLowerCase().contains('invalid login credentials')) {
      return 'E-posta ya da şifre hatalı.';
    }
    return 'Giriş işlemi başarısız oldu. Lütfen tekrar deneyin.';
  }

  return 'Beklenmeyen bir hata oluştu. İnternet bağlantınızı kontrol edip '
      'tekrar deneyin.';
}
