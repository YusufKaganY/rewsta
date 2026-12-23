import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:rewsta/core/env.dart';

// Uygulama açılırken bir kez çağrılır. Oturum telefonda saklandığı için
// kullanıcı uygulamayı kapatıp açtığında yeniden giriş yapmak zorunda kalmaz.
Future<void> initSupabase() async {
  await Supabase.initialize(
    url: Env.supabaseUrl,
    // Paketin yeni sürümünde parametrenin adı "publishableKey"; eski
    // "anonKey" adı kullanımdan kalkıyor. Supabase panelindeki anon key
    // buraya aynen verilir.
    publishableKey: Env.supabaseAnonKey,
  );
}

// Her yerde Supabase.instance.client yazmamak için kısayol.
// Yalnızca repository dosyaları kullanmalı (katman kuralı).
SupabaseClient get supabase => Supabase.instance.client;

// Giriş yapmış kullanıcının id'si; giriş yoksa null.
String? get currentUserId => supabase.auth.currentUser?.id;
