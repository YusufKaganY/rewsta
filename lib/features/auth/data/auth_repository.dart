import 'package:supabase_flutter/supabase_flutter.dart';

// Giriş/kayıt/çıkış için Supabase'e giden tek yer. Ekranlar Supabase'i
// doğrudan çağırmaz (katman kuralı); "giriş nasıl yapılıyor"
// sorusunun cevabı bu dosyadır.
class AuthRepository {
  AuthRepository(this._client);

  final SupabaseClient _client;

  User? get currentUser => _client.auth.currentUser;

  // Giriş, çıkış ve oturum yenilemede olay yayar. Yönlendirici bunu dinleyip
  // kullanıcıyı giriş ekranına ya da akışa gönderir.
  Stream<AuthState> authStateChanges() => _client.auth.onAuthStateChange;

  Future<void> signIn({required String email, required String password}) {
    return _client.auth.signInWithPassword(email: email, password: password);
  }

  // Kullanıcı adı "data" ile gönderilir; Supabase bunu raw_user_meta_data
  // alanına yazar. Veritabanındaki handle_new_user tetikleyicisi oradan okuyup
  // profiles satırını açar. Bu sayede uygulama profiles tablosuna ayrıca
  // yazmak zorunda kalmaz.
  //
  // Dönen değer: oturum hemen açıldıysa true. Supabase'de e-posta onayı
  // açıksa oturum açılmaz (false) ve kullanıcının e-postasını onaylaması
  // gerekir.
  Future<bool> signUp({
    required String email,
    required String password,
    required String username,
  }) async {
    final response = await _client.auth.signUp(
      email: email,
      password: password,
      data: {'username': username},
    );
    return response.session != null;
  }

  Future<void> signOut() => _client.auth.signOut();

  // Kullanıcı adı profiles tablosundan okunur, kayıt formundan değil:
  // seçilen ad alınmışsa veritabanı tetikleyicisi başka bir
  // ad verir. Doğru ad her zaman tablodadır.
  Future<String?> fetchUsername(String userId) async {
    final row = await _client
        .from('profiles')
        .select('username')
        .eq('id', userId)
        .maybeSingle();
    return row?['username'] as String?;
  }
}
