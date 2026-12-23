import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/core/env.dart';
import 'package:rewsta/core/router.dart';
import 'package:rewsta/core/supabase.dart';
import 'package:rewsta/core/theme.dart';
import 'package:rewsta/core/widgets/missing_env_screen.dart';
import 'package:rewsta/features/notifications/providers.dart';

Future<void> main() async {
  // Supabase oturumu telefonda saklar ve bunun için platform kanallarını
  // kullanır. runApp'ten önce bunlara erişebilmek için Flutter'ı elle
  // başlatıyoruz.
  WidgetsFlutterBinding.ensureInitialized();

  // Anahtarlar yoksa Supabase'i başlatmaya çalışmak uygulamayı çökertir;
  // onun yerine ne yapılacağını anlatan ekranı açıyoruz.
  if (!Env.isConfigured) {
    runApp(const MissingEnvApp());
    return;
  }

  await initSupabase();

  // ProviderScope bütün Riverpod provider'larının yaşadığı yerdir; en
  // dışta olmalı ki her ekran provider'lara erişebilsin.
  runApp(const ProviderScope(child: RewstaApp()));
}

class RewstaApp extends ConsumerWidget {
  const RewstaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Giriş yapılınca bildirim dinleyicisini başlatır, çıkışta durdurur.
    ref.watch(notificationCoordinatorProvider);
    return MaterialApp.router(
      title: 'Rewsta',
      theme: AppTheme.dark,
      debugShowCheckedModeBanner: false,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
