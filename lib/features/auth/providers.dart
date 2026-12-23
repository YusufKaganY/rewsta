import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:rewsta/core/supabase.dart';
import 'package:rewsta/features/auth/data/auth_repository.dart';

// Repository tek bir yerde oluşturulur; ekranlar ref ile buradan alır.
// Testte bu provider sahte bir repository ile değiştirilebilir.
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(supabase);
});

// Oturum olayları (giriş, çıkış, yenileme). Yönlendirici ve "kim giriş
// yaptı" bilgisine ihtiyaç duyan ekranlar bunu dinler.
final authStateProvider = StreamProvider<AuthState>((ref) {
  return ref.watch(authRepositoryProvider).authStateChanges();
});

// Şu anki kullanıcı. authStateProvider'ı izlediği için giriş/çıkışta
// kendiliğinden yeniden hesaplanır ve onu kullanan ekranlar yenilenir.
final currentUserProvider = Provider<User?>((ref) {
  ref.watch(authStateProvider);
  return ref.watch(authRepositoryProvider).currentUser;
});

// Giriş yapmış kullanıcının kullanıcı adı (profiles tablosundan).
final currentUsernameProvider = FutureProvider<String?>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return null;
  return ref.watch(authRepositoryProvider).fetchUsername(user.id);
});
